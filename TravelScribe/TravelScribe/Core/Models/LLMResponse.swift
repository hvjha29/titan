import Foundation

/// Response from the LLM service after processing audio.
/// Contains transcribed/translated prose and extracted expenses.
struct LLMResponse: Codable, Sendable, Equatable {
    
    /// The transcribed and translated English prose text
    let prose: String
    
    /// The raw transcription (before translation), if available
    let rawTranscription: String?
    
    /// Extracted expense items from the audio
    let expenses: [ExtractedExpense]
    
    /// Processing metadata
    let metadata: ProcessingMetadata?
    
    init(
        prose: String,
        rawTranscription: String? = nil,
        expenses: [ExtractedExpense] = [],
        metadata: ProcessingMetadata? = nil
    ) {
        self.prose = prose
        self.rawTranscription = rawTranscription
        self.expenses = expenses
        self.metadata = metadata
    }
}

/// An expense extracted by the LLM from audio transcription
struct ExtractedExpense: Codable, Sendable, Equatable, Identifiable {
    
    /// Unique identifier
    let id: UUID
    
    /// Description of the expense
    let label: String
    
    /// Amount value
    let amount: Decimal
    
    /// Currency code (e.g., "INR", "USD")
    let currency: String
    
    /// Inferred category
    let category: ExpenseCategory
    
    /// Confidence score (0.0 - 1.0)
    let confidence: Double
    
    /// Original text snippet that led to this extraction
    let sourceText: String?
    
    init(
        id: UUID = UUID(),
        label: String,
        amount: Decimal,
        currency: String = "INR",
        category: ExpenseCategory = .miscellaneous,
        confidence: Double = 1.0,
        sourceText: String? = nil
    ) {
        self.id = id
        self.label = label
        self.amount = amount
        self.currency = currency
        self.category = category
        self.confidence = confidence
        self.sourceText = sourceText
    }
}

/// Metadata about the LLM processing
struct ProcessingMetadata: Codable, Sendable, Equatable {
    
    /// Time taken to process the audio (in seconds)
    let processingTimeSeconds: Double
    
    /// Duration of the original audio (in seconds)
    let audioDurationSeconds: Double
    
    /// Languages detected in the audio
    let detectedLanguages: [String]
    
    /// Model used for processing
    let modelUsed: String
    
    /// Token usage information
    let tokenUsage: TokenUsage?
    
    init(
        processingTimeSeconds: Double,
        audioDurationSeconds: Double,
        detectedLanguages: [String] = [],
        modelUsed: String,
        tokenUsage: TokenUsage? = nil
    ) {
        self.processingTimeSeconds = processingTimeSeconds
        self.audioDurationSeconds = audioDurationSeconds
        self.detectedLanguages = detectedLanguages
        self.modelUsed = modelUsed
        self.tokenUsage = tokenUsage
    }
}

/// Token usage statistics from the LLM
struct TokenUsage: Codable, Sendable, Equatable {
    let promptTokens: Int
    let completionTokens: Int
    let totalTokens: Int
    
    var estimatedCost: Double {
        // Rough estimate based on typical pricing
        Double(promptTokens) * 0.00001 + Double(completionTokens) * 0.00003
    }
}

// MARK: - JSON Parsing Helpers

extension LLMResponse {
    
    /// Parses the LLM response from a JSON string
    static func parse(from jsonString: String) throws -> LLMResponse {
        guard let data = jsonString.data(using: .utf8) else {
            throw LLMResponseError.invalidJSON
        }
        
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        return try decoder.decode(LLMResponse.self, from: data)
    }
    
    /// Creates a response from the structured JSON output of the LLM
    static func parse(from data: Data) throws -> LLMResponse {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(LLMResponse.self, from: data)
    }
}

/// Errors that can occur during LLM response parsing
enum LLMResponseError: Error, LocalizedError {
    case invalidJSON
    case missingRequiredFields
    case invalidExpenseFormat
    case parsingFailed(underlying: Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "The response was not valid JSON"
        case .missingRequiredFields:
            return "The response was missing required fields"
        case .invalidExpenseFormat:
            return "One or more expenses had an invalid format"
        case .parsingFailed(let underlying):
            return "Failed to parse response: \(underlying.localizedDescription)"
        }
    }
}

// MARK: - Mock Data for Development

#if DEBUG
extension LLMResponse {
    
    /// Sample response for previews and testing
    static let sample = LLMResponse(
        prose: """
        Started the day with a flight from Delhi to Rome. The flight cost was quite reasonable \
        for a direct route. After landing, took a taxi to the hotel in the city center. \
        Had a wonderful dinner at a local trattoria near the Pantheon.
        """,
        rawTranscription: """
        Delhi se flight li INR 32000 ki, direct Rome ke liye. Landing ke baad taxi li hotel tak, \
        EUR 45 laga. Raat ko Pantheon ke paas ek Italian restaurant mein dinner kiya, EUR 65 ka bill aaya.
        """,
        expenses: [
            ExtractedExpense(
                label: "Flight from Delhi to Rome",
                amount: 32000,
                currency: "INR",
                category: .transportation,
                confidence: 0.95,
                sourceText: "Delhi se flight li INR 32000 ki"
            ),
            ExtractedExpense(
                label: "Taxi to hotel",
                amount: 45,
                currency: "EUR",
                category: .transportation,
                confidence: 0.90,
                sourceText: "taxi li hotel tak, EUR 45 laga"
            ),
            ExtractedExpense(
                label: "Dinner at trattoria near Pantheon",
                amount: 65,
                currency: "EUR",
                category: .food,
                confidence: 0.88,
                sourceText: "dinner kiya, EUR 65 ka bill"
            )
        ],
        metadata: ProcessingMetadata(
            processingTimeSeconds: 3.5,
            audioDurationSeconds: 45.0,
            detectedLanguages: ["hi", "en"],
            modelUsed: "gpt-4o-audio-preview",
            tokenUsage: TokenUsage(promptTokens: 1200, completionTokens: 450, totalTokens: 1650)
        )
    )
}
#endif
