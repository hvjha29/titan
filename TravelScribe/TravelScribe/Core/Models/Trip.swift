import Foundation
import SwiftData

/// Represents a travel trip containing multiple day logs.
/// Example: "Italy 2026", "Japan Spring Trip"
@Model
final class Trip: Identifiable, Sendable {
    
    // MARK: - Properties
    
    /// Unique identifier for the trip
    @Attribute(.unique)
    var id: UUID
    
    /// User-defined name for the trip
    var name: String
    
    /// When the trip starts
    var startDate: Date
    
    /// When the trip ends (nil if ongoing)
    var endDate: Date?
    
    /// Cover image data (optional)
    @Attribute(.externalStorage)
    var coverImageData: Data?
    
    /// Notes or description for the trip
    var notes: String?
    
    /// Creation timestamp
    var createdAt: Date
    
    /// Last modified timestamp
    var updatedAt: Date
    
    // MARK: - Relationships
    
    /// All day logs associated with this trip
    @Relationship(deleteRule: .cascade, inverse: \DayLog.trip)
    var dayLogs: [DayLog]
    
    // MARK: - Computed Properties
    
    /// Calculates the total number of days in the trip
    var numberOfDays: Int {
        guard let endDate else {
            return Calendar.current.dateComponents([.day], from: startDate, to: Date()).day ?? 1
        }
        return Calendar.current.dateComponents([.day], from: startDate, to: endDate).day ?? 1
    }
    
    /// Total expenses across all day logs
    var totalExpenses: Decimal {
        dayLogs.reduce(Decimal.zero) { sum, dayLog in
            sum + dayLog.totalExpenses
        }
    }
    
    /// Whether the trip is currently ongoing
    var isOngoing: Bool {
        endDate == nil
    }
    
    // MARK: - Initialization
    
    init(
        id: UUID = UUID(),
        name: String,
        startDate: Date = Date(),
        endDate: Date? = nil,
        coverImageData: Data? = nil,
        notes: String? = nil,
        dayLogs: [DayLog] = []
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.coverImageData = coverImageData
        self.notes = notes
        self.createdAt = Date()
        self.updatedAt = Date()
        self.dayLogs = dayLogs
    }
}

// MARK: - Convenience Methods

extension Trip {
    
    /// Creates a new day log for the next sequential day
    func createNextDayLog() -> DayLog {
        let nextDayNumber = (dayLogs.map(\.dayNumber).max() ?? 0) + 1
        let dayDate = Calendar.current.date(byAdding: .day, value: nextDayNumber - 1, to: startDate) ?? Date()
        
        let dayLog = DayLog(
            dayNumber: nextDayNumber,
            date: dayDate,
            trip: self
        )
        
        dayLogs.append(dayLog)
        updatedAt = Date()
        
        return dayLog
    }
    
    /// Finds a day log by its day number
    func dayLog(forDay number: Int) -> DayLog? {
        dayLogs.first { $0.dayNumber == number }
    }
    
    /// Returns day logs sorted by day number
    var sortedDayLogs: [DayLog] {
        dayLogs.sorted { $0.dayNumber < $1.dayNumber }
    }
}
