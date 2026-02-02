import Foundation

/// Anthropic Claude implementation of the LLM service.
/// Uses Claude with audio processing capabilities.
final class AnthropicLLMService: LLMServiceProtocol, @unchecked Sendable {
    
    // MARK: - Properties
    
    let provider: LLMProvider = .anthropic
    
    private let apiKey: String
    private let baseURL: URL
    private let session: URLSession
    private var currentTask: Task<LLMResponse, Error>?
    
    // Configuration
    private let model: String
    private let maxAudioSizeMB: Int = 25
    private let maxAudioDurationSeconds: Int = 600 // 10 minutes
    private let apiVersion: String = "2024-01-01"
    
    // MARK: - Initialization
    
    init(
        apiKey: String,
        model: String = "claude-sonnet-4-20250514",
        baseURL: URL = URL(string: "https://api.anthropic.com/v1")!,
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.model = model
        self.baseURL = baseURL
        self.session = session
    }
    
    /// Creates a service using the API key from configuration
    static func fromConfiguration() -> AnthropicLLMService? {
        guard let apiKey = AppConfiguration.anthropicAPIKey, !apiKey.isEmpty else {
            return nil
        }
        return AnthropicLLMService(apiKey: apiKey)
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
        let format = mimeType(for: audioURL.pathExtension)
        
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
            return response.withMetadata(processingTimeSeconds: processingTime, model: model)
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
    
    private func mimeType(for fileExtension: String) -> String {
        switch fileExtension.lowercased() {
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "webm": return "audio/webm"
        case "ogg": return "audio/ogg"
        default: return "audio/mp4"
        }
    }
    
    private func sendAudioRequest(
        audioData: Data,
        format: String,
        options: LLMProcessingOptions
    ) async throws -> LLMResponse {
        
        let url = baseURL.appendingPathComponent("messages")
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = options.timeoutSeconds
        
        // Encode audio to base64
        let audioBase64 = audioData.base64EncodedString()
        
        // Build the request body
        let requestBody = AnthropicRequest(
            model: model,
            maxTokens: 4096,
            system: LLMSystemPrompts.travelJournalProcessor,
            messages: [
                AnthropicMessage(
                    role: "user",
                    content: [
                        .init(
                            type: "audio",
                            source: .init(
                                type: "base64",
                                mediaType: format,
                                data: audioBase64
                            )
                        ),
                        .init(
                            type: "text",
                            text: options.contextHint ?? "Process this audio recording and extract travel journal content. Respond with JSON only."
                        )
                    ]
                )
            ]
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
        return try parseAnthropicResponse(data)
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
    
    private func parseAnthropicResponse(_ data: Data) throws -> LLMResponse {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        let anthropicResponse = try decoder.decode(AnthropicResponse.self, from: data)
        
        // Find the text content in the response
        guard let textContent = anthropicResponse.content.first(where: { $0.type == "text" }),
              let text = textContent.text else {
            throw LLMServiceError.invalidResponse
        }
        
        // Extract JSON from the response (it might be wrapped in markdown code blocks)
        let jsonString = extractJSON(from: text)
        
        guard let contentData = jsonString.data(using: .utf8) else {
            throw LLMServiceError.parsingFailed("Invalid content encoding")
        }
        
        do {
            return try LLMResponse.parse(from: contentData)
        } catch {
            throw LLMServiceError.parsingFailed(error.localizedDescription)
        }
    }
    
    private func extractJSON(from text: String) -> String {
        // Try to extract JSON from markdown code blocks
        let patterns = [
            #"```json\s*([\s\S]*?)\s*```"#,
            #"```\s*([\s\S]*?)\s*```"#,
            #"\{[\s\S]*\}"#
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                if match.numberOfRanges > 1,
                   let range = Range(match.range(at: 1), in: text) {
                    return String(text[range])
                } else if let range = Range(match.range, in: text) {
                    return String(text[range])
                }
            }
        }
        
        return text
    }
}

// MARK: - Anthropic Request/Response Models

private struct AnthropicRequest: Encodable {
    let model: String
    let maxTokens: Int
    let system: String
    let messages: [AnthropicMessage]
}

private struct AnthropicMessage: Encodable {
    let role: String
    let content: [ContentBlock]
    
    struct ContentBlock: Encodable {
        let type: String
        var source: AudioSource?
        var text: String?
        
        struct AudioSource: Encodable {
            let type: String
            let mediaType: String
            let data: String
        }
    }
}

private struct AnthropicResponse: Decodable {
    let id: String
    let type: String
    let role: String
    let content: [ContentBlock]
    let model: String
    let stopReason: String?
    let usage: Usage
    
    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }
    
    struct Usage: Decodable {
        let inputTokens: Int
        let outputTokens: Int
    }
}

// MARK: - LLMResponse Extension

private extension LLMResponse {
    func withMetadata(processingTimeSeconds: Double, model: String) -> LLMResponse {
        LLMResponse(
            prose: self.prose,
            rawTranscription: self.rawTranscription,
            expenses: self.expenses,
            metadata: ProcessingMetadata(
                processingTimeSeconds: processingTimeSeconds,
                audioDurationSeconds: self.metadata?.audioDurationSeconds ?? 0,
                detectedLanguages: self.metadata?.detectedLanguages ?? [],
                modelUsed: model,
                tokenUsage: self.metadata?.tokenUsage
            )
        )
    }
}
