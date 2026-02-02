import Foundation

// MARK: - LLM Provider

/// Supported LLM providers
enum LLMProvider: String, Sendable, CaseIterable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
}

// MARK: - LLM Service Errors

/// Errors that can occur during LLM processing
enum LLMServiceError: Error, LocalizedError, Sendable {
    case apiKeyMissing
    case invalidAudioFormat
    case audioTooLarge(maxSizeMB: Int)
    case audioDurationExceeded(maxSeconds: Int)
    case networkError(String)
    case rateLimited(retryAfterSeconds: Int?)
    case serverError(statusCode: Int, message: String)
    case invalidResponse
    case parsingFailed(String)
    case quotaExceeded
    case unsupportedLanguage
    case timeout
    case cancelled
    
    var errorDescription: String? {
        switch self {
        case .apiKeyMissing:
            return "API key is not configured. Please add your API key in Settings."
        case .invalidAudioFormat:
            return "The audio format is not supported."
        case .audioTooLarge(let maxSizeMB):
            return "Audio file is too large. Maximum size is \(maxSizeMB) MB."
        case .audioDurationExceeded(let maxSeconds):
            return "Audio is too long. Maximum duration is \(maxSeconds) seconds."
        case .networkError(let message):
            return "Network error: \(message)"
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "Rate limited. Please try again in \(seconds) seconds."
            }
            return "Rate limited. Please try again later."
        case .serverError(let statusCode, let message):
            return "Server error (\(statusCode)): \(message)"
        case .invalidResponse:
            return "Received an invalid response from the server."
        case .parsingFailed(let details):
            return "Failed to parse response: \(details)"
        case .quotaExceeded:
            return "API quota exceeded. Please check your plan."
        case .unsupportedLanguage:
            return "The detected language is not supported."
        case .timeout:
            return "Request timed out. Please try again."
        case .cancelled:
            return "Request was cancelled."
        }
    }
    
    var isRetryable: Bool {
        switch self {
        case .rateLimited, .timeout, .networkError:
            return true
        case .serverError(let statusCode, _):
            return statusCode >= 500
        default:
            return false
        }
    }
}

// MARK: - Processing Options

/// Options for LLM audio processing
struct LLMProcessingOptions: Sendable {
    
    /// Source languages to expect in the audio
    let sourceLanguages: [String]
    
    /// Target language for translation
    let targetLanguage: String
    
    /// Whether to extract expenses from the transcription
    let extractExpenses: Bool
    
    /// Default currency for extracted expenses
    let defaultCurrency: String
    
    /// Additional context to help with transcription
    let contextHint: String?
    
    /// Whether to include raw transcription in response
    let includeRawTranscription: Bool
    
    /// Maximum processing timeout in seconds
    let timeoutSeconds: TimeInterval
    
    /// Default options for Hindi/English to English processing
    static let `default` = LLMProcessingOptions(
        sourceLanguages: ["hi", "en"],
        targetLanguage: "en",
        extractExpenses: true,
        defaultCurrency: "INR",
        contextHint: nil,
        includeRawTranscription: true,
        timeoutSeconds: 60
    )
    
    /// Options optimized for travel journal entries
    static let travelJournal = LLMProcessingOptions(
        sourceLanguages: ["hi", "en"],
        targetLanguage: "en",
        extractExpenses: true,
        defaultCurrency: "INR",
        contextHint: "This is a travel journal entry. Extract mentions of expenses, locations, transportation, food, and accommodations.",
        includeRawTranscription: true,
        timeoutSeconds: 90
    )
}

// MARK: - LLM Service Protocol

/// Protocol defining the interface for LLM services.
/// Handles the Audio → Transcription → Translation → Expense Extraction pipeline.
protocol LLMServiceProtocol: Sendable {
    
    /// The provider this service uses
    var provider: LLMProvider { get }
    
    /// Whether the service is properly configured (has API key, etc.)
    var isConfigured: Bool { get }
    
    /// Processes audio file and returns structured response.
    /// - Parameters:
    ///   - audioURL: URL to the audio file
    ///   - options: Processing options
    /// - Returns: Structured response with prose and extracted expenses
    /// - Throws: `LLMServiceError` on failure
    func processAudio(
        _ audioURL: URL,
        options: LLMProcessingOptions
    ) async throws -> LLMResponse
    
    /// Processes audio data directly (without file).
    /// - Parameters:
    ///   - audioData: Raw audio data
    ///   - format: Audio format/MIME type
    ///   - options: Processing options
    /// - Returns: Structured response with prose and extracted expenses
    /// - Throws: `LLMServiceError` on failure
    func processAudioData(
        _ audioData: Data,
        format: String,
        options: LLMProcessingOptions
    ) async throws -> LLMResponse
    
    /// Validates that the service is ready to process requests.
    /// - Throws: `LLMServiceError` if service is not properly configured
    func validateConfiguration() throws
    
    /// Cancels any ongoing processing request
    func cancelCurrentRequest()
}

// MARK: - Default Implementations

extension LLMServiceProtocol {
    
    /// Convenience method with default options
    func processAudio(_ audioURL: URL) async throws -> LLMResponse {
        try await processAudio(audioURL, options: .travelJournal)
    }
    
    /// Convenience method with default options
    func processAudioData(_ data: Data, format: String) async throws -> LLMResponse {
        try await processAudioData(data, format: format, options: .travelJournal)
    }
}

// MARK: - System Prompt

/// System prompts for LLM processing
enum LLMSystemPrompts {
    
    /// System prompt for audio transcription and expense extraction
    static let travelJournalProcessor = """
    You are a travel journal assistant that processes audio recordings.
    
    Your task:
    1. Transcribe the audio accurately, handling mixed Hindi and English (Hinglish).
    2. Translate everything into clear, natural English prose.
    3. Extract any mentioned expenses with their amounts and currencies.
    
    For expenses, extract:
    - Label: What the expense was for
    - Amount: The numeric value
    - Currency: The currency code (INR, USD, EUR, etc.)
    - Category: One of [Transportation, Accommodation, Food & Dining, Activities & Tours, Shopping, Communication, Health & Medical, Miscellaneous]
    
    Respond in JSON format:
    {
      "prose": "The translated English text as a narrative...",
      "raw_transcription": "Original transcription before translation...",
      "expenses": [
        {
          "label": "Description of expense",
          "amount": 1000,
          "currency": "INR",
          "category": "Transportation",
          "confidence": 0.95,
          "source_text": "Original text snippet"
        }
      ]
    }
    
    Be accurate with numbers and currencies. If unsure about a currency, default to INR.
    Maintain the narrative flow while being informative.
    """
}
