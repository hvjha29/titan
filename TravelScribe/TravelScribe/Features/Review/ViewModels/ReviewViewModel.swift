import Foundation
import SwiftUI
import SwiftData

/// ViewModel for the Review screen where users edit prose and expenses.
@MainActor
@Observable
final class ReviewViewModel {
    
    // MARK: - State
    
    let dayLog: DayLog
    
    var prose: String
    var expenses: [EditableExpense]
    
    private(set) var isSaving: Bool = false
    private(set) var error: String?
    private(set) var hasUnsavedChanges: Bool = false
    
    // MARK: - Dependencies
    
    private var repository: TripRepository?
    
    // MARK: - Computed Properties
    
    var dayLabel: String {
        dayLog.dayLabel
    }
    
    var dateFormatted: String {
        dayLog.date.formatted(date: .abbreviated, time: .omitted)
    }
    
    var totalExpenses: Decimal {
        expenses.reduce(Decimal.zero) { $0 + $1.amount }
    }
    
    var formattedTotal: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = expenses.first?.currency ?? "INR"
        return formatter.string(from: totalExpenses as NSDecimalNumber) ?? "₹0"
    }
    
    var expenseCount: Int {
        expenses.count
    }
    
    var lowConfidenceExpenses: [EditableExpense] {
        expenses.filter { $0.needsReview }
    }
    
    // MARK: - Initialization
    
    init(dayLog: DayLog) {
        self.dayLog = dayLog
        self.prose = dayLog.prose
        self.expenses = dayLog.expenses.map { expense in
            EditableExpense(
                id: expense.id,
                label: expense.label,
                amount: expense.amount,
                currency: expense.currency,
                category: expense.category,
                confidence: expense.extractionConfidence ?? 1.0,
                isManuallyAdded: expense.isManuallyAdded
            )
        }
    }
    
    /// Convenience initializer from LLM response
    init(dayLog: DayLog, response: LLMResponse) {
        self.dayLog = dayLog
        self.prose = response.prose
        self.expenses = response.expenses.map { expense in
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
    
    /// Sets up the repository with the model context
    func configure(with container: ModelContainer) {
        self.repository = RepositoryProvider.shared.tripRepository(for: container)
    }
    
    // MARK: - Actions
    
    /// Marks that changes have been made
    func markAsChanged() {
        hasUnsavedChanges = true
    }
    
    /// Adds a new empty expense
    func addExpense() {
        let newExpense = EditableExpense(
            id: UUID(),
            label: "",
            amount: 0,
            currency: expenses.first?.currency ?? "INR",
            category: .miscellaneous,
            confidence: 1.0,
            isManuallyAdded: true
        )
        expenses.append(newExpense)
        hasUnsavedChanges = true
    }
    
    /// Removes an expense at the specified index
    func removeExpense(at index: Int) {
        guard expenses.indices.contains(index) else { return }
        expenses.remove(at: index)
        hasUnsavedChanges = true
    }
    
    /// Removes expenses at the specified offsets
    func removeExpenses(at offsets: IndexSet) {
        expenses.remove(atOffsets: offsets)
        hasUnsavedChanges = true
    }
    
    /// Saves all changes to SwiftData
    func save() async throws {
        guard let repository else {
            throw ReviewError.repositoryNotConfigured
        }
        
        isSaving = true
        error = nil
        
        do {
            // Update prose
            dayLog.prose = prose
            dayLog.updatedAt = Date()
            
            // Clear existing expenses and add new ones
            dayLog.expenses.removeAll()
            
            for expense in expenses {
                // Skip empty expenses
                guard !expense.label.trimmingCharacters(in: .whitespaces).isEmpty else {
                    continue
                }
                
                dayLog.addExpense(
                    label: expense.label,
                    amount: expense.amount,
                    currency: expense.currency,
                    category: expense.category
                )
            }
            
            try repository.updateDayLog(dayLog)
            hasUnsavedChanges = false
            
        } catch {
            self.error = "Failed to save: \(error.localizedDescription)"
            throw error
        }
        
        isSaving = false
    }
    
    /// Reverts all changes to the last saved state
    func revert() {
        prose = dayLog.prose
        expenses = dayLog.expenses.map { expense in
            EditableExpense(
                id: expense.id,
                label: expense.label,
                amount: expense.amount,
                currency: expense.currency,
                category: expense.category,
                confidence: expense.extractionConfidence ?? 1.0,
                isManuallyAdded: expense.isManuallyAdded
            )
        }
        hasUnsavedChanges = false
        error = nil
    }
    
    /// Clears any error message
    func clearError() {
        error = nil
    }
}

// MARK: - Review Errors

enum ReviewError: Error, LocalizedError {
    case repositoryNotConfigured
    case saveFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .repositoryNotConfigured:
            return "Repository is not configured"
        case .saveFailed(let reason):
            return "Save failed: \(reason)"
        }
    }
}
