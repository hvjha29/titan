import Foundation
import SwiftUI
import SwiftData

/// ViewModel for the Trip Detail screen showing day timeline.
@MainActor
@Observable
final class TripDetailViewModel {
    
    // MARK: - State
    
    let trip: Trip
    private(set) var dayLogs: [DayLog] = []
    private(set) var isLoading: Bool = false
    private(set) var error: String?
    
    // MARK: - Dependencies
    
    private var repository: TripRepository?
    
    // MARK: - Computed Properties
    
    var tripName: String {
        trip.name
    }
    
    var hasDayLogs: Bool {
        !dayLogs.isEmpty
    }
    
    var totalExpenses: Decimal {
        trip.totalExpenses
    }
    
    var formattedTotalExpenses: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "INR"
        return formatter.string(from: totalExpenses as NSDecimalNumber) ?? "₹0"
    }
    
    var tripDuration: String {
        let days = trip.numberOfDays
        return days == 1 ? "1 day" : "\(days) days"
    }
    
    // MARK: - Initialization
    
    init(trip: Trip) {
        self.trip = trip
    }
    
    /// Sets up the repository with the model context
    func configure(with container: ModelContainer) {
        self.repository = RepositoryProvider.shared.tripRepository(for: container)
    }
    
    // MARK: - Actions
    
    /// Loads day logs for the trip
    func loadDayLogs() async {
        isLoading = true
        error = nil
        
        dayLogs = trip.sortedDayLogs
        
        isLoading = false
    }
    
    /// Creates a new day log
    func createDayLog() async -> DayLog? {
        guard let repository else { return nil }
        
        do {
            let dayLog = try repository.createDayLog(for: trip)
            dayLogs = trip.sortedDayLogs
            return dayLog
        } catch {
            self.error = "Failed to create day: \(error.localizedDescription)"
            return nil
        }
    }
    
    /// Deletes a day log
    func deleteDayLog(_ dayLog: DayLog) async {
        guard let repository else { return }
        
        do {
            try repository.deleteDayLog(dayLog)
            dayLogs = trip.sortedDayLogs
        } catch {
            self.error = "Failed to delete day: \(error.localizedDescription)"
        }
    }
    
    /// Deletes day logs at specified offsets
    func deleteDayLogs(at offsets: IndexSet) async {
        for index in offsets {
            guard dayLogs.indices.contains(index) else { continue }
            await deleteDayLog(dayLogs[index])
        }
    }
    
    /// Updates the trip details
    func updateTrip(name: String? = nil, endDate: Date? = nil) async {
        guard let repository else { return }
        
        if let name { trip.name = name }
        if let endDate { trip.endDate = endDate }
        
        do {
            try repository.updateTrip(trip)
        } catch {
            self.error = "Failed to update trip: \(error.localizedDescription)"
        }
    }
    
    /// Ends the trip with the current date
    func endTrip() async {
        await updateTrip(endDate: Date())
    }
    
    /// Clears any error message
    func clearError() {
        error = nil
    }
}
