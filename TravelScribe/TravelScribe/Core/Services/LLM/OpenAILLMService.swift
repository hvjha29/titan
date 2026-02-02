import Foundation

/// OpenAI implementation of the LLM service.
/// Uses GPT-4o with audio capabilities for transcription and processing.
final class OpenAILLMService: LLMServiceProtocol, @unchecked Sendable {
    
    // MARK: - Properties
    
    let provider: LLMProvider = .openAI
    
    private let apiKey: String
    private let baseURL: URL
    private let session: URLSession
    private var currentTask: Task<LLMResponse, Error>?
    
    // Configuration
    private let model: String
    private let maxAudioSizeMB: Int = 25
    private let maxAudioDurationSeconds: Int = 600 // 10 minutes
    
    // MARK: - Initialization
    
    init(
        apiKey: String,
        model: String = "gpt-4o-audio-preview",
        baseURL: URL = URL(string: "https://api.openai.com/v1")!,
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.model = model
        self.baseURL = baseURL
        self.session = session
    }
    
    /// Creates a service using the API key from configuration
    static func fromConfiguration() -> OpenAILLMService? {
        guard let apiKey = AppConfiguration.openAIAPIKey, !apiKey.isEmpty else {
            return nil
        }
        return OpenAILLMService(apiKey: apiKey)
    }
    
    // MARK: - Protocol Implementation
    
    var isConfigured: Bool {
        !apiKey.isEmpty
    }
    
    func validateConfiguration() throws {
        guard isConfigured else {
            throw LLMServiceError.apiKeyMissing
        }
    }
    
    func processAudio(_ audioURL: URL, options: LLMProcessingOptions) async throws -> LLMResponse {
        try validateConfiguration()
        
        // Read audio data
        let audioData = try Data(contentsOf: audioURL)
        let format = audioURL.pathExtension == "m4a" ? "audio/m4a" : "audio/\(audioURL.pathExtension)"
        
        return try await processAudioData(audioData, format: format, options: options)
    }
    
    func processAudioData(
        _ audioData: Data,
        format: String,
        options: LLMProcessingOptions
    ) async throws -> LLMResponse {
        try validateConfiguration()
        
        // Validate audio size
        let audioSizeMB = audioData.count / (1024 * 1024)
        guard audioSizeMB <= maxAudioSizeMB else {
            throw LLMServiceError.audioTooLarge(maxSizeMB: maxAudioSizeMB)
        }
        
        let startTime = Date()
        
        // Create the processing task
        let task = Task<LLMResponse, Error> {
            let response = try await sendAudioRequest(
                audioData: audioData,
                format: format,
                options: options
            )
            
            let processingTime = Date().timeIntervalSince(startTime)
            return response.withMetadata(processingTimeSeconds: processingTime)
        }
        
        currentTask = task
        
        do {
            return try await task.value
        } catch {
            if Task.isCancelled {
                throw LLMServiceError.cancelled
            }
            throw error
        }
    }
    
    func cancelCurrentRequest() {
        currentTask?.cancel()
        currentTask = nil
    }
    
    // MARK: - Private Methods
    
    private func sendAudioRequest(
        audioData: Data,
        format: String,
        options: LLMProcessingOptions
    ) async throws -> LLMResponse {
        
        // For GPT-4o audio, we use the chat completions endpoint with audio input
        let url = baseURL.appendingPathComponent("chat/completions")
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = options.timeoutSeconds
        
        // Encode audio to base64
        let audioBase64 = audioData.base64EncodedString()
        
        // Build the request body
        let requestBody = OpenAIAudioRequest(
            model: model,
            messages: [
                OpenAIMessage(
                    role: "system",
                    content: .text(LLMSystemPrompts.travelJournalProcessor)
                ),
                OpenAIMessage(
                    role: "user",
                    content: .multimodal([
                        .init(type: "text", text: options.contextHint ?? "Process this audio recording and extract travel journal content."),
                        .init(type: "input_audio", inputAudio: .init(data: audioBase64, format: "m4a"))
                    ])
                )
            ],
            modalities: ["text"],
            responseFormat: .init(type: "json_object")
        )
        
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(requestBody)
        
        // Send request
        let (data, response) = try await session.data(for: request)
        
        // Handle response
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMServiceError.invalidResponse
        }
        
        try handleResponseStatus(httpResponse, data: data)
        
        // Parse response
        return try parseOpenAIResponse(data)
    }
    
    private func handleResponseStatus(_ response: HTTPURLResponse, data: Data) throws {
        switch response.statusCode {
        case 200...299:
            return
        case 401:
            throw LLMServiceError.apiKeyMissing
        case 429:
            let retryAfter = response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw LLMServiceError.rateLimited(retryAfterSeconds: retryAfter)
        case 400...499:
            let message = String(data: data, encoding: .utf8) ?? "Client error"
            throw LLMServiceError.serverError(statusCode: response.statusCode, message: message)
        case 500...599:
            let message = String(data: data, encoding: .utf8) ?? "Server error"
            throw LLMServiceError.serverError(statusCode: response.statusCode, message: message)
        default:
            throw LLMServiceError.invalidResponse
        }
    }
    
    private func parseOpenAIResponse(_ data: Data) throws -> LLMResponse {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        let openAIResponse = try decoder.decode(OpenAICompletionResponse.self, from: data)
        
        guard let content = openAIResponse.choices.first?.message.content else {
            throw LLMServiceError.invalidResponse
        }
        
        // Parse the JSON content from the response
        guard let contentData = content.data(using: .utf8) else {
            throw LLMServiceError.parsingFailed("Invalid content encoding")
        }
        
        do {
            return try LLMResponse.parse(from: contentData)
        } catch {
            throw LLMServiceError.parsingFailed(error.localizedDescription)
        }
    }
}

// MARK: - OpenAI Request/Response Models

private struct OpenAIAudioRequest: Encodable {
    let model: String
    let messages: [OpenAIMessage]
    let modalities: [String]
    let responseFormat: ResponseFormat
    
    struct ResponseFormat: Encodable {
        let type: String
    }
}

private struct OpenAIMessage: Encodable {
    let role: String
    let content: MessageContent
    
    enum MessageContent: Encodable {
        case text(String)
        case multimodal([ContentPart])
        
        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .text(let string):
                try container.encode(string)
            case .multimodal(let parts):
                try container.encode(parts)
            }
        }
    }
    
    struct ContentPart: Encodable {
        let type: String
        var text: String?
        var inputAudio: AudioInput?
        
        struct AudioInput: Encodable {
            let data: String
            let format: String
        }
    }
}

private struct OpenAICompletionResponse: Decodable {
    let id: String
    let choices: [Choice]
    let usage: Usage?
    
    struct Choice: Decodable {
        let message: Message
        let finishReason: String?
    }
    
    struct Message: Decodable {
        let role: String
        let content: String?
    }
    
    struct Usage: Decodable {
        let promptTokens: Int
        let completionTokens: Int
        let totalTokens: Int
    }
}

// MARK: - LLMResponse Extension

private extension LLMResponse {
    func withMetadata(processingTimeSeconds: Double) -> LLMResponse {
        LLMResponse(
            prose: self.prose,
            rawTranscription: self.rawTranscription,
            expenses: self.expenses,
            metadata: ProcessingMetadata(
                processingTimeSeconds: processingTimeSeconds,
                audioDurationSeconds: self.metadata?.audioDurationSeconds ?? 0,
                detectedLanguages: self.metadata?.detectedLanguages ?? [],
                modelUsed: "gpt-4o-audio-preview",
                tokenUsage: self.metadata?.tokenUsage
            )
        )
    }
}
