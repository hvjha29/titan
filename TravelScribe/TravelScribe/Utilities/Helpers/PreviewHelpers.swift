import Foundation
import SwiftUI
import SwiftData

// MARK: - Preview Data

/// Sample data for SwiftUI Previews
enum PreviewData {
    
    // MARK: - Sample Trips
    
    static var sampleTrip: Trip {
        let trip = Trip(
            name: "Summer in Italy",
            destination: "Rome, Florence, Venice",
            startDate: Calendar.current.date(byAdding: .day, value: -5, to: Date())!,
            endDate: nil,
            notes: "Amazing adventure through Italian cities"
        )
        trip.dayLogs = [sampleDayLog1, sampleDayLog2, sampleDayLog3]
        return trip
    }
    
    static var completedTrip: Trip {
        let trip = Trip(
            name: "Weekend in Paris",
            destination: "Paris, France",
            startDate: Calendar.current.date(byAdding: .month, value: -2, to: Date())!,
            endDate: Calendar.current.date(byAdding: .day, value: -57, to: Date())!,
            notes: "Quick romantic getaway"
        )
        return trip
    }
    
    static var emptyTrip: Trip {
        Trip(
            name: "Upcoming Thailand",
            destination: "Bangkok, Phuket",
            startDate: Date()
        )
    }
    
    // MARK: - Sample Day Logs
    
    static var sampleDayLog1: DayLog {
        let dayLog = DayLog(
            dayNumber: 1,
            date: Calendar.current.date(byAdding: .day, value: -5, to: Date())!,
            trip: nil
        )
        dayLog.entries = [
            "Started the day with a wonderful breakfast at a local café near the Spanish Steps.",
            "Visited the Colosseum in the morning - absolutely breathtaking!",
            "Had the most amazing pasta for lunch at a tiny trattoria recommended by our hotel."
        ]
        dayLog.expenses = [sampleExpense1, sampleExpense2, sampleExpense3]
        return dayLog
    }
    
    static var sampleDayLog2: DayLog {
        let dayLog = DayLog(
            dayNumber: 2,
            date: Calendar.current.date(byAdding: .day, value: -4, to: Date())!,
            trip: nil
        )
        dayLog.entries = [
            "Took the train to Florence early morning.",
            "Explored the Uffizi Gallery - Botticelli's works are incredible!",
            "Walked across the Ponte Vecchio as the sun was setting."
        ]
        dayLog.expenses = [sampleExpense4]
        return dayLog
    }
    
    static var sampleDayLog3: DayLog {
        let dayLog = DayLog(
            dayNumber: 3,
            date: Calendar.current.date(byAdding: .day, value: -3, to: Date())!,
            trip: nil
        )
        // Empty day - no entries yet
        return dayLog
    }
    
    static var emptyDayLog: DayLog {
        DayLog(
            dayNumber: 1,
            date: Date(),
            trip: nil
        )
    }
    
    // MARK: - Sample Expenses
    
    static var sampleExpense1: Expense {
        Expense(
            amount: Decimal(45.50),
            currency: "EUR",
            category: .food,
            label: "Breakfast at café",
            notes: "Great cappuccino and croissant",
            dayLog: nil
        )
    }
    
    static var sampleExpense2: Expense {
        Expense(
            amount: Decimal(25.00),
            currency: "EUR",
            category: .activities,
            label: "Colosseum tickets",
            notes: "Skip-the-line entry",
            dayLog: nil
        )
    }
    
    static var sampleExpense3: Expense {
        Expense(
            amount: Decimal(38.00),
            currency: "EUR",
            category: .food,
            label: "Lunch - pasta & wine",
            notes: "Best carbonara ever",
            dayLog: nil
        )
    }
    
    static var sampleExpense4: Expense {
        Expense(
            amount: Decimal(85.00),
            currency: "EUR",
            category: .transportation,
            label: "Train to Florence",
            notes: "First class, worth it!",
            dayLog: nil
        )
    }
    
    // MARK: - Sample Extracted Expenses (from LLM)
    
    static var sampleExtractedExpenses: [ExtractedExpense] {
        [
            ExtractedExpense(
                amount: 850,
                currency: "INR",
                category: "food",
                label: "Dinner at rooftop restaurant",
                notes: "Tandoori platter with naan"
            ),
            ExtractedExpense(
                amount: 2500,
                currency: "INR",
                category: "transportation",
                label: "Auto rickshaw day tour",
                notes: nil
            ),
            ExtractedExpense(
                amount: 150,
                currency: "INR",
                category: "miscellaneous",
                label: "Temple offering",
                notes: nil
            )
        ]
    }
    
    // MARK: - Sample Prose
    
    static var sampleProse: String {
        """
        Started the morning with a peaceful walk through the old city. The narrow streets were already \
        bustling with vendors setting up their stalls. Stopped for chai at a small tea shop - the owner \
        told us about a hidden temple nearby that most tourists miss.
        
        Spent the afternoon exploring the local market. Found beautiful handwoven textiles and bargained \
        for a gorgeous scarf. The colors here are incredible - saffron, deep reds, and gold everywhere.
        
        For dinner, we went to a rooftop restaurant overlooking the river. The tandoori chicken was \
        amazing, and watching the sunset paint the buildings orange was unforgettable.
        """
    }
}

// MARK: - Preview Container

/// Container configuration for SwiftUI previews
struct PreviewContainer {
    
    let container: ModelContainer
    
    init() {
        do {
            let schema = Schema([Trip.self, DayLog.self, Expense.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create preview container: \(error)")
        }
    }
    
    @MainActor
    func addSampleData() {
        let context = container.mainContext
        
        // Add sample trips
        context.insert(PreviewData.sampleTrip)
        context.insert(PreviewData.completedTrip)
        context.insert(PreviewData.emptyTrip)
        
        try? context.save()
    }
}

// MARK: - Preview Modifiers

extension View {
    
    /// Applies preview styling with sample data
    func withPreviewData() -> some View {
        let container = PreviewContainer()
        Task { @MainActor in
            container.addSampleData()
        }
        return self.modelContainer(container.container)
    }
    
    /// Applies preview styling with empty data
    func withEmptyPreviewData() -> some View {
        let container = PreviewContainer()
        return self.modelContainer(container.container)
    }
}

// MARK: - Mock Services

/// Mock audio recorder for previews
final class MockAudioRecorderService: AudioRecorderService, @unchecked Sendable {
    
    var state: RecordingState = .idle
    var currentRecordingURL: URL?
    var recordingDuration: TimeInterval = 0
    var audioLevelPublisher: AsyncStream<Float> {
        AsyncStream { continuation in
            // Simulate audio levels
            Task {
                while true {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    continuation.yield(Float.random(in: 0.1...0.8))
                }
            }
        }
    }
    
    func startRecording() async throws -> URL {
        state = .recording
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mock_recording.m4a")
        currentRecordingURL = url
        return url
    }
    
    func stopRecording() async throws -> URL {
        state = .idle
        recordingDuration = 45.0
        return currentRecordingURL ?? FileManager.default.temporaryDirectory.appendingPathComponent("mock.m4a")
    }
    
    func pauseRecording() async throws {
        state = .paused
    }
    
    func resumeRecording() async throws {
        state = .recording
    }
    
    func cancelRecording() async {
        state = .idle
        currentRecordingURL = nil
    }
}

/// Mock LLM service for previews
final class MockLLMService: LLMServiceProtocol, @unchecked Sendable {
    
    let provider: LLMProvider = .openAI
    
    func processAudio(at url: URL, sourceLanguages: [String], targetLanguage: String) async throws -> TranscriptionResult {
        // Simulate processing delay
        try await Task.sleep(nanoseconds: 2_000_000_000)
        
        return TranscriptionResult(
            originalText: "मैंने आज सुबह नाश्ते में पराठा खाया, 150 रुपये का था।",
            translatedText: "I had paratha for breakfast this morning, it cost 150 rupees.",
            prose: PreviewData.sampleProse,
            expenses: PreviewData.sampleExtractedExpenses
        )
    }
}
