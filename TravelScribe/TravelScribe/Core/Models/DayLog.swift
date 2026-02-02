import Foundation
import SwiftData

/// Represents a single day's log within a trip.
/// Contains prose notes (transcribed/translated text) and extracted expenses.
@Model
final class DayLog: Identifiable, Sendable {
    
    // MARK: - Properties
    
    /// Unique identifier for the day log
    @Attribute(.unique)
    var id: UUID
    
    /// Sequential day number within the trip (Day 1, Day 2, etc.)
    var dayNumber: Int
    
    /// The calendar date for this day
    var date: Date
    
    /// The transcribed and translated prose text (editable by user)
    var prose: String
    
    /// Raw transcription before translation (for reference)
    var rawTranscription: String?
    
    /// Path to the original audio recording (if retained)
    var audioFilePath: String?
    
    /// Creation timestamp
    var createdAt: Date
    
    /// Last modified timestamp
    var updatedAt: Date
    
    // MARK: - Relationships
    
    /// Parent trip this day belongs to
    var trip: Trip?
    
    /// Expenses extracted/added for this day
    @Relationship(deleteRule: .cascade, inverse: \Expense.dayLog)
    var expenses: [Expense]
    
    // MARK: - Computed Properties
    
    /// Total of all expenses for this day
    var totalExpenses: Decimal {
        expenses.reduce(Decimal.zero) { $0 + $1.amount }
    }
    
    /// Whether this day has any content
    var hasContent: Bool {
        !prose.isEmpty || !expenses.isEmpty
    }
    
    /// Formatted day label (e.g., "Day 1")
    var dayLabel: String {
        "Day \(dayNumber)"
    }
    
    // MARK: - Initialization
    
    init(
        id: UUID = UUID(),
        dayNumber: Int,
        date: Date = Date(),
        prose: String = "",
        rawTranscription: String? = nil,
        audioFilePath: String? = nil,
        trip: Trip? = nil,
        expenses: [Expense] = []
    ) {
        self.id = id
        self.dayNumber = dayNumber
        self.date = date
        self.prose = prose
        self.rawTranscription = rawTranscription
        self.audioFilePath = audioFilePath
        self.createdAt = Date()
        self.updatedAt = Date()
        self.trip = trip
        self.expenses = expenses
    }
}

// MARK: - Convenience Methods

extension DayLog {
    
    /// Adds a new expense to this day log
    @discardableResult
    func addExpense(
        label: String,
        amount: Decimal,
        currency: String = "INR",
        category: ExpenseCategory = .miscellaneous
    ) -> Expense {
        let expense = Expense(
            label: label,
            amount: amount,
            currency: currency,
            category: category,
            dayLog: self
        )
        expenses.append(expense)
        updatedAt = Date()
        return expense
    }
    
    /// Updates the prose and marks the day as updated
    func updateProse(_ newProse: String) {
        prose = newProse
        updatedAt = Date()
    }
    
    /// Applies LLM response data to this day log
    func applyLLMResponse(_ response: LLMResponse) {
        prose = response.prose
        rawTranscription = response.rawTranscription
        
        // Clear existing expenses and add new ones
        expenses.removeAll()
        
        for extractedExpense in response.expenses {
            addExpense(
                label: extractedExpense.label,
                amount: extractedExpense.amount,
                currency: extractedExpense.currency,
                category: extractedExpense.category
            )
        }
        
        updatedAt = Date()
    }
    
    /// Returns expenses sorted by amount (descending)
    var sortedExpensesByAmount: [Expense] {
        expenses.sorted { $0.amount > $1.amount }
    }
    
    /// Returns expenses grouped by category
    var expensesByCategory: [ExpenseCategory: [Expense]] {
        Dictionary(grouping: expenses, by: \.category)
    }
}
