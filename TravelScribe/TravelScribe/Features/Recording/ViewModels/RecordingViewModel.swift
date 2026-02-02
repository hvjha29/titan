import Foundation
import SwiftUI
import Combine

/// Main ViewModel for the Recording feature.
/// Handles the complete flow: Recording → LLM Processing → Review State.
@MainActor
@Observable
final class RecordingViewModel {
    
    // MARK: - State
    
    /// Current state of the recording flow
    enum FlowState: Equatable {
        case idle
        case recording
        case processing
        case reviewing(LLMResponse)
        case saving
        case completed
        case error(String)
    }
    
    /// Observable properties
    private(set) var flowState: FlowState = .idle
    private(set) var recordingDuration: TimeInterval = 0
    private(set) var audioLevel: Float = 0
    private(set) var processingProgress: Double = 0
    
    /// Editable content for review
    var editableProse: String = ""
    var editableExpenses: [EditableExpense] = []
    
    // MARK: - Dependencies
    
    private let audioRecorder: any AudioRecorderServiceProtocol
    private let llmService: any LLMServiceProtocol
    private let dayLog: DayLog
    private let repository: TripRepository
    
    private var currentAudioURL: URL?
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Computed Properties
    
    var isRecording: Bool {
        if case .recording = flowState { return true }
        return false
    }
    
    var isProcessing: Bool {
        if case .processing = flowState { return true }
        return false
    }
    
    var isReviewing: Bool {
        if case .reviewing = flowState { return true }
        return false
    }
    
    var canStartRecording: Bool {
        flowState == .idle
    }
    
    var canStopRecording: Bool {
        flowState == .recording
    }
    
    var canSave: Bool {
        if case .reviewing = flowState { return true }
        return false
    }
    
    var formattedDuration: String {
        let minutes = Int(recordingDuration) / 60
        let seconds = Int(recordingDuration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var totalExpenseAmount: Decimal {
        editableExpenses.reduce(Decimal.zero) { $0 + $1.amount }
    }
    
    // MARK: - Initialization
    
    init(
        dayLog: DayLog,
        repository: TripRepository,
        audioRecorder: any AudioRecorderServiceProtocol = AVAudioRecorderService.shared,
        llmService: any LLMServiceProtocol
    ) {
        self.dayLog = dayLog
        self.repository = repository
        self.audioRecorder = audioRecorder
        self.llmService = llmService
        
        setupObservers()
    }
    
    /// Convenience initializer using default services
    convenience init(
        dayLog: DayLog,
        repository: TripRepository
    ) {
        // Prefer OpenAI, fall back to Anthropic
        let llmService: any LLMServiceProtocol = OpenAILLMService.fromConfiguration()
            ?? AnthropicLLMService.fromConfiguration()
            ?? MockLLMService()
        
        self.init(
            dayLog: dayLog,
            repository: repository,
            llmService: llmService
        )
    }
    
    // MARK: - Setup
    
    private func setupObservers() {
        audioRecorder.durationPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] duration in
                self?.recordingDuration = duration
            }
            .store(in: &cancellables)
        
        audioRecorder.audioLevelPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] level in
                self?.audioLevel = level
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Recording Actions
    
    /// Requests microphone permission
    func requestPermission() async -> Bool {
        await audioRecorder.requestPermission()
    }
    
    /// Starts audio recording
    func startRecording() async {
        guard canStartRecording else { return }
        
        // Check permission first
        let hasPermission = await requestPermission()
        guard hasPermission else {
            flowState = .error("Microphone permission is required to record audio.")
            return
        }
        
        do {
            currentAudioURL = try await audioRecorder.startRecording(format: .m4a)
            flowState = .recording
        } catch let error as AudioRecorderError {
            flowState = .error(error.localizedDescription)
        } catch {
            flowState = .error("Failed to start recording: \(error.localizedDescription)")
        }
    }
    
    /// Stops recording and begins LLM processing
    func stopRecordingAndProcess() async {
        guard canStopRecording else { return }
        
        do {
            let result = try await audioRecorder.stopRecording()
            currentAudioURL = result.fileURL
            
            // Begin processing
            await processAudio(at: result.fileURL)
            
        } catch let error as AudioRecorderError {
            flowState = .error(error.localizedDescription)
        } catch {
            flowState = .error("Failed to stop recording: \(error.localizedDescription)")
        }
    }
    
    /// Cancels the current recording
    func cancelRecording() async {
        await audioRecorder.cancelRecording()
        currentAudioURL = nil
        recordingDuration = 0
        audioLevel = 0
        flowState = .idle
    }
    
    // MARK: - LLM Processing
    
    /// Processes the recorded audio through the LLM pipeline
    private func processAudio(at url: URL) async {
        flowState = .processing
        processingProgress = 0.1
        
        do {
            // Process with LLM
            processingProgress = 0.3
            
            let response = try await llmService.processAudio(
                url,
                options: .travelJournal
            )
            
            processingProgress = 0.9
            
            // Prepare for review
            prepareForReview(with: response)
            
            processingProgress = 1.0
            flowState = .reviewing(response)
            
        } catch let error as LLMServiceError {
            flowState = .error(error.localizedDescription)
        } catch {
            flowState = .error("Processing failed: \(error.localizedDescription)")
        }
    }
    
    /// Prepares the editable content for review
    private func prepareForReview(with response: LLMResponse) {
        editableProse = response.prose
        editableExpenses = response.expenses.map { expense in
            EditableExpense(
                id: expense.id,
                label: expense.label,
                amount: expense.amount,
                currency: expense.currency,
                category: expense.category,
                confidence: expense.confidence
            )
        }
    }
    
    // MARK: - Review Actions
    
    /// Adds a new expense manually
    func addExpense() {
        let newExpense = EditableExpense(
            id: UUID(),
            label: "",
            amount: 0,
            currency: "INR",
            category: .miscellaneous,
            confidence: 1.0,
            isManuallyAdded: true
        )
        editableExpenses.append(newExpense)
    }
    
    /// Removes an expense at the specified index
    func removeExpense(at index: Int) {
        guard editableExpenses.indices.contains(index) else { return }
        editableExpenses.remove(at: index)
    }
    
    /// Removes expenses at the specified offsets
    func removeExpenses(at offsets: IndexSet) {
        editableExpenses.remove(atOffsets: offsets)
    }
    
    // MARK: - Save Action
    
    /// Saves the reviewed content to SwiftData
    func save() async throws {
        guard canSave else { return }
        
        flowState = .saving
        
        // Update day log with edited prose
        dayLog.prose = editableProse
        
        // Clear existing expenses and add new ones
        dayLog.expenses.removeAll()
        
        for editableExpense in editableExpenses {
            // Skip expenses without labels
            guard !editableExpense.label.trimmingCharacters(in: .whitespaces).isEmpty else {
                continue
            }
            
            dayLog.addExpense(
                label: editableExpense.label,
                amount: editableExpense.amount,
                currency: editableExpense.currency,
                category: editableExpense.category
            )
        }
        
        // Save audio file path if we want to keep the recording
        if let audioURL = currentAudioURL {
            dayLog.audioFilePath = audioURL.path
        }
        
        // Persist to SwiftData
        try repository.updateDayLog(dayLog)
        
        // Cleanup
        flowState = .completed
    }
    
    /// Discards all changes and returns to idle
    func discard() async {
        // Delete the audio file
        if let audioURL = currentAudioURL {
            try? FileManager.default.removeItem(at: audioURL)
        }
        
        // Reset state
        editableProse = ""
        editableExpenses = []
        currentAudioURL = nil
        recordingDuration = 0
        audioLevel = 0
        processingProgress = 0
        flowState = .idle
    }
    
    // MARK: - Retry
    
    /// Retries processing the last recorded audio
    func retryProcessing() async {
        guard let audioURL = currentAudioURL else {
            flowState = .error("No audio file available for retry.")
            return
        }
        
        await processAudio(at: audioURL)
    }
    
    /// Clears the error and returns to idle
    func clearError() {
        flowState = .idle
    }
}

// MARK: - Editable Expense Model

/// A mutable expense model for the review screen
struct EditableExpense: Identifiable {
    let id: UUID
    var label: String
    var amount: Decimal
    var currency: String
    var category: ExpenseCategory
    var confidence: Double
    var isManuallyAdded: Bool
    
    init(
        id: UUID = UUID(),
        label: String,
        amount: Decimal,
        currency: String = "INR",
        category: ExpenseCategory = .miscellaneous,
        confidence: Double = 1.0,
        isManuallyAdded: Bool = false
    ) {
        self.id = id
        self.label = label
        self.amount = amount
        self.currency = currency
        self.category = category
        self.confidence = confidence
        self.isManuallyAdded = isManuallyAdded
    }
    
    /// Whether the confidence is below a threshold (requiring review)
    var needsReview: Bool {
        confidence < 0.8 && !isManuallyAdded
    }
}

// MARK: - Mock LLM Service for Development

/// A mock LLM service that returns sample data for development/testing
private final class MockLLMService: LLMServiceProtocol, @unchecked Sendable {
    
    let provider: LLMProvider = .openAI
    var isConfigured: Bool { true }
    
    func validateConfiguration() throws {}
    
    func processAudio(_ audioURL: URL, options: LLMProcessingOptions) async throws -> LLMResponse {
        // Simulate processing delay
        try await Task.sleep(for: .seconds(2))
        return .sample
    }
    
    func processAudioData(_ audioData: Data, format: String, options: LLMProcessingOptions) async throws -> LLMResponse {
        try await Task.sleep(for: .seconds(2))
        return .sample
    }
    
    func cancelCurrentRequest() {}
}
