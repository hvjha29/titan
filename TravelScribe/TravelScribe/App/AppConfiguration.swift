import Foundation

/// Central configuration for the TravelScribe app.
/// Manages API keys, environment settings, and feature flags.
enum AppConfiguration {
    
    // MARK: - Environment
    
    /// Current environment
    enum Environment: String {
        case development
        case staging
        case production
    }
    
    /// Active environment (change for different builds)
    static let environment: Environment = {
        #if DEBUG
        return .development
        #else
        return .production
        #endif
    }()
    
    // MARK: - API Keys
    
    /// OpenAI API Key
    /// Priority: 1) Secrets.swift, 2) Environment variable, 3) nil
    static var openAIAPIKey: String? {
        // Try Secrets first (if file exists)
        if let secretsKey = Secrets.openAIAPIKey, !secretsKey.isEmpty {
            return secretsKey
        }
        
        // Fall back to environment variable
        return ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
    }
    
    /// Anthropic API Key
    /// Priority: 1) Secrets.swift, 2) Environment variable, 3) nil
    static var anthropicAPIKey: String? {
        // Try Secrets first (if file exists)
        if let secretsKey = Secrets.anthropicAPIKey, !secretsKey.isEmpty {
            return secretsKey
        }
        
        // Fall back to environment variable
        return ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]
    }
    
    /// Preferred LLM provider
    static var preferredLLMProvider: LLMProvider {
        // Prefer OpenAI if configured, otherwise Anthropic
        if openAIAPIKey != nil {
            return .openAI
        } else if anthropicAPIKey != nil {
            return .anthropic
        }
        return .openAI // Default
    }
    
    // MARK: - Feature Flags
    
    enum FeatureFlags {
        /// Enable expense extraction from transcriptions
        static let expenseExtractionEnabled = true
        
        /// Enable raw transcription storage
        static let storeRawTranscription = true
        
        /// Enable audio file retention after processing
        static let retainAudioFiles = true
        
        /// Enable offline mode (future feature)
        static let offlineModeEnabled = false
        
        /// Maximum recording duration in seconds
        static let maxRecordingDuration: TimeInterval = 600 // 10 minutes
        
        /// Default currency for expense extraction
        static let defaultCurrency = "INR"
    }
    
    // MARK: - API Configuration
    
    enum API {
        /// OpenAI API base URL
        static let openAIBaseURL = URL(string: "https://api.openai.com/v1")!
        
        /// Anthropic API base URL
        static let anthropicBaseURL = URL(string: "https://api.anthropic.com/v1")!
        
        /// Request timeout in seconds
        static let requestTimeout: TimeInterval = 90
        
        /// Maximum retry attempts for failed requests
        static let maxRetryAttempts = 3
    }
    
    // MARK: - Storage
    
    enum Storage {
        /// Directory for audio recordings
        static var recordingsDirectory: URL {
            FileManager.default
                .urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Recordings", isDirectory: true)
        }
        
        /// Directory for exported data
        static var exportsDirectory: URL {
            FileManager.default
                .urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Exports", isDirectory: true)
        }
        
        /// Maximum audio file size in MB
        static let maxAudioFileSizeMB = 25
    }
    
    // MARK: - Debug
    
    enum Debug {
        /// Enable verbose logging
        static var verboseLogging: Bool {
            #if DEBUG
            return true
            #else
            return false
            #endif
        }
        
        /// Use mock LLM service for testing
        static var useMockLLMService: Bool {
            #if DEBUG
            // Set to true to use mock data during development
            return false
            #else
            return false
            #endif
        }
    }
}

// MARK: - Secrets Placeholder

/// Placeholder for API secrets.
/// Create a real Secrets.swift file with your actual keys.
/// The real file should be added to .gitignore.
enum Secrets {
    /// Your OpenAI API key
    /// Replace with: static let openAIAPIKey: String? = "sk-your-key-here"
    static let openAIAPIKey: String? = nil
    
    /// Your Anthropic API key
    /// Replace with: static let anthropicAPIKey: String? = "sk-ant-your-key-here"
    static let anthropicAPIKey: String? = nil
}

// MARK: - Configuration Validation

extension AppConfiguration {
    
    /// Validates that the app is properly configured
    static func validate() -> [ConfigurationError] {
        var errors: [ConfigurationError] = []
        
        if openAIAPIKey == nil && anthropicAPIKey == nil {
            errors.append(.noAPIKeyConfigured)
        }
        
        return errors
    }
    
    /// Configuration validation errors
    enum ConfigurationError: Error, LocalizedError {
        case noAPIKeyConfigured
        case invalidAPIKey(provider: LLMProvider)
        case missingPermissions
        
        var errorDescription: String? {
            switch self {
            case .noAPIKeyConfigured:
                return "No API key configured. Please add your OpenAI or Anthropic API key."
            case .invalidAPIKey(let provider):
                return "Invalid \(provider.rawValue) API key."
            case .missingPermissions:
                return "Required permissions are not granted."
            }
        }
    }
}
