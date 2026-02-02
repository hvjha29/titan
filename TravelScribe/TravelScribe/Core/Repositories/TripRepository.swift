import Foundation
import SwiftData

/// Repository for managing Trip data persistence.
/// Provides a clean abstraction over SwiftData operations.
@MainActor
final class TripRepository: Sendable {
    
    // MARK: - Properties
    
    private let modelContext: ModelContext
    
    // MARK: - Initialization
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    // MARK: - Trip Operations
    
    /// Creates and saves a new trip
    @discardableResult
    func createTrip(
        name: String,
        destination: String? = nil,
        startDate: Date = Date(),
        endDate: Date? = nil,
        notes: String? = nil
    ) throws -> Trip {
        let trip = Trip(
            name: name,
            destination: destination,
            startDate: startDate,
            endDate: endDate,
            notes: notes
        )
        
        modelContext.insert(trip)
        try modelContext.save()
        
        return trip
    }
    
    /// Fetches all trips, sorted by start date (newest first)
    func fetchAllTrips() throws -> [Trip] {
        let descriptor = FetchDescriptor<Trip>(
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }
    
    /// Fetches ongoing trips (no end date set)
    func fetchOngoingTrips() throws -> [Trip] {
        let predicate = #Predicate<Trip> { trip in
            trip.endDate == nil
        }
        let descriptor = FetchDescriptor<Trip>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }
    
    /// Fetches a trip by its ID
    func fetchTrip(by id: UUID) throws -> Trip? {
        let predicate = #Predicate<Trip> { trip in
            trip.id == id
        }
        let descriptor = FetchDescriptor<Trip>(predicate: predicate)
        return try modelContext.fetch(descriptor).first
    }
    
    /// Updates an existing trip
    func updateTrip(_ trip: Trip) throws {
        trip.updatedAt = Date()
        try modelContext.save()
    }
    
    /// Deletes a trip and all its associated data
    func deleteTrip(_ trip: Trip) throws {
        modelContext.delete(trip)
        try modelContext.save()
    }
    
    // MARK: - DayLog Operations
    
    /// Creates a new day log for a trip
    @discardableResult
    func createDayLog(
        for trip: Trip,
        dayNumber: Int? = nil,
        date: Date = Date()
    ) throws -> DayLog {
        let number = dayNumber ?? (trip.dayLogs.count + 1)
        
        let dayLog = DayLog(
            dayNumber: number,
            date: date,
            trip: trip
        )
        
        trip.dayLogs.append(dayLog)
        trip.updatedAt = Date()
        try modelContext.save()
        
        return dayLog
    }
    
    /// Fetches all day logs for a trip
    func fetchDayLogs(for trip: Trip) throws -> [DayLog] {
        return trip.sortedDayLogs
    }
    
    /// Updates a day log with new content
    func updateDayLog(
        _ dayLog: DayLog,
        prose: String? = nil,
        rawTranscription: String? = nil
    ) throws {
        if let prose { dayLog.prose = prose }
        if let rawTranscription { dayLog.rawTranscription = rawTranscription }
        dayLog.updatedAt = Date()
        try modelContext.save()
    }
    
    /// Applies LLM response to a day log
    func applyLLMResponse(_ response: LLMResponse, to dayLog: DayLog) throws {
        dayLog.applyLLMResponse(response)
        try modelContext.save()
    }
    
    /// Deletes a day log
    func deleteDayLog(_ dayLog: DayLog) throws {
        if let trip = dayLog.trip {
            trip.dayLogs.removeAll { $0.id == dayLog.id }
            trip.updatedAt = Date()
        }
        modelContext.delete(dayLog)
        try modelContext.save()
    }
    
    // MARK: - Expense Operations
    
    /// Adds an expense to a day log
    @discardableResult
    func addExpense(
        to dayLog: DayLog,
        label: String,
        amount: Decimal,
        currency: String = "INR",
        category: ExpenseCategory = .miscellaneous,
        notes: String? = nil
    ) throws -> Expense {
        let expense = Expense(
            label: label,
            amount: amount,
            currency: currency,
            category: category,
            notes: notes,
            isManuallyAdded: true,
            dayLog: dayLog
        )
        
        dayLog.expenses.append(expense)
        dayLog.updatedAt = Date()
        try modelContext.save()
        
        return expense
    }
    
    /// Updates an expense
    func updateExpense(
        _ expense: Expense,
        label: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        category: ExpenseCategory? = nil,
        notes: String? = nil
    ) throws {
        expense.update(
            label: label,
            amount: amount,
            currency: currency,
            category: category,
            notes: notes
        )
        expense.markAsEdited()
        try modelContext.save()
    }
    
    /// Deletes an expense
    func deleteExpense(_ expense: Expense) throws {
        if let dayLog = expense.dayLog {
            dayLog.expenses.removeAll { $0.id == expense.id }
            dayLog.updatedAt = Date()
        }
        modelContext.delete(expense)
        try modelContext.save()
    }
    
    // MARK: - Search & Query
    
    /// Searches trips by name
    func searchTrips(query: String) throws -> [Trip] {
        let predicate = #Predicate<Trip> { trip in
            trip.name.localizedStandardContains(query)
        }
        let descriptor = FetchDescriptor<Trip>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }
    
    /// Gets total expenses for a date range
    func totalExpenses(from startDate: Date, to endDate: Date) throws -> Decimal {
        let predicate = #Predicate<Trip> { trip in
            trip.startDate >= startDate && trip.startDate <= endDate
        }
        let descriptor = FetchDescriptor<Trip>(predicate: predicate)
        let trips = try modelContext.fetch(descriptor)
        
        return trips.reduce(Decimal.zero) { $0 + $1.totalExpenses }
    }
}

// MARK: - Repository Provider

/// Provides repository instances with proper context management
@MainActor
final class RepositoryProvider {
    
    static let shared = RepositoryProvider()
    
    private var _tripRepository: TripRepository?
    
    private init() {}
    
    func tripRepository(for container: ModelContainer) -> TripRepository {
        if let existing = _tripRepository {
            return existing
        }
        let repository = TripRepository(modelContext: container.mainContext)
        _tripRepository = repository
        return repository
    }
}
