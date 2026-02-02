import Foundation
import SwiftData

/// Categories for expense classification
enum ExpenseCategory: String, Codable, CaseIterable, Sendable {
    case transportation = "Transportation"
    case accommodation = "Accommodation"
    case food = "Food & Dining"
    case activities = "Activities & Tours"
    case shopping = "Shopping"
    case communication = "Communication"
    case health = "Health & Medical"
    case miscellaneous = "Miscellaneous"
    
    /// SF Symbol icon name for each category
    var iconName: String {
        switch self {
        case .transportation: return "car.fill"
        case .accommodation: return "bed.double.fill"
        case .food: return "fork.knife"
        case .activities: return "ticket.fill"
        case .shopping: return "bag.fill"
        case .communication: return "phone.fill"
        case .health: return "cross.case.fill"
        case .miscellaneous: return "ellipsis.circle.fill"
        }
    }
    
    /// Color associated with each category (as hex string)
    var colorHex: String {
        switch self {
        case .transportation: return "#3498db"
        case .accommodation: return "#9b59b6"
        case .food: return "#e74c3c"
        case .activities: return "#2ecc71"
        case .shopping: return "#f39c12"
        case .communication: return "#1abc9c"
        case .health: return "#e91e63"
        case .miscellaneous: return "#95a5a6"
        }
    }
}

/// Represents a single expense entry within a day log.
@Model
final class Expense: Identifiable, Sendable {
    
    // MARK: - Properties
    
    /// Unique identifier for the expense
    @Attribute(.unique)
    var id: UUID
    
    /// Description/label for the expense (e.g., "Flight from Delhi")
    var label: String
    
    /// Amount of the expense
    var amount: Decimal
    
    /// Currency code (e.g., "INR", "USD", "EUR")
    var currency: String
    
    /// Category of the expense
    var categoryRawValue: String
    
    /// Optional notes about the expense
    var notes: String?
    
    /// Whether this expense was manually added (vs. extracted by LLM)
    var isManuallyAdded: Bool
    
    /// Confidence score from LLM extraction (0.0 - 1.0)
    var extractionConfidence: Double?
    
    /// Creation timestamp
    var createdAt: Date
    
    /// Last modified timestamp
    var updatedAt: Date
    
    // MARK: - Relationships
    
    /// Parent day log this expense belongs to
    var dayLog: DayLog?
    
    // MARK: - Computed Properties
    
    /// Category enum accessor
    var category: ExpenseCategory {
        get {
            ExpenseCategory(rawValue: categoryRawValue) ?? .miscellaneous
        }
        set {
            categoryRawValue = newValue.rawValue
        }
    }
    
    /// Formatted amount with currency
    var formattedAmount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(currency) \(amount)"
    }
    
    // MARK: - Initialization
    
    init(
        id: UUID = UUID(),
        label: String,
        amount: Decimal,
        currency: String = "INR",
        category: ExpenseCategory = .miscellaneous,
        notes: String? = nil,
        isManuallyAdded: Bool = false,
        extractionConfidence: Double? = nil,
        dayLog: DayLog? = nil
    ) {
        self.id = id
        self.label = label
        self.amount = amount
        self.currency = currency
        self.categoryRawValue = category.rawValue
        self.notes = notes
        self.isManuallyAdded = isManuallyAdded
        self.extractionConfidence = extractionConfidence
        self.createdAt = Date()
        self.updatedAt = Date()
        self.dayLog = dayLog
    }
}

// MARK: - Convenience Methods

extension Expense {
    
    /// Updates the expense details
    func update(
        label: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        category: ExpenseCategory? = nil,
        notes: String? = nil
    ) {
        if let label { self.label = label }
        if let amount { self.amount = amount }
        if let currency { self.currency = currency }
        if let category { self.category = category }
        if let notes { self.notes = notes }
        self.updatedAt = Date()
    }
    
    /// Marks the expense as manually edited
    func markAsEdited() {
        isManuallyAdded = true
        extractionConfidence = nil
        updatedAt = Date()
    }
}

// MARK: - Currency Helpers

extension Expense {
    
    /// Common currencies with their symbols
    static let supportedCurrencies: [(code: String, symbol: String, name: String)] = [
        ("INR", "₹", "Indian Rupee"),
        ("USD", "$", "US Dollar"),
        ("EUR", "€", "Euro"),
        ("GBP", "£", "British Pound"),
        ("JPY", "¥", "Japanese Yen"),
        ("AUD", "A$", "Australian Dollar"),
        ("CAD", "C$", "Canadian Dollar"),
        ("CHF", "Fr", "Swiss Franc"),
        ("SGD", "S$", "Singapore Dollar"),
        ("THB", "฿", "Thai Baht"),
        ("AED", "د.إ", "UAE Dirham")
    ]
    
    /// Gets the symbol for a currency code
    static func symbol(for currencyCode: String) -> String {
        supportedCurrencies.first { $0.code == currencyCode }?.symbol ?? currencyCode
    }
}
