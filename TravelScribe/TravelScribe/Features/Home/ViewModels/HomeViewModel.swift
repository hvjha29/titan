import Foundation
import SwiftUI
import SwiftData

/// ViewModel for the Home screen displaying list of trips.
@MainActor
@Observable
final class HomeViewModel {
    
    // MARK: - State
    
    private(set) var trips: [Trip] = []
    private(set) var isLoading: Bool = false
    private(set) var error: String?
    
    var searchQuery: String = ""
    
    // MARK: - Dependencies
    
    private var repository: TripRepository?
    
    // MARK: - Computed Properties
    
    var hasTrips: Bool {
        !trips.isEmpty
    }
    
    var ongoingTrips: [Trip] {
        trips.filter { $0.isOngoing }
    }
    
    var completedTrips: [Trip] {
        trips.filter { !$0.isOngoing }
    }
    
    /// Filtered trips based on search query
    var filteredTrips: [Trip] {
        if searchQuery.isEmpty {
            return trips
        }
        let query = searchQuery.lowercased()
        return trips.filter { trip in
            trip.name.lowercased().contains(query) ||
            (trip.destination?.lowercased().contains(query) ?? false)
        }
    }
    
    // MARK: - Initialization
    
    init() {}
    
    /// Sets up the repository with the model context
    func configure(with container: ModelContainer) {
        self.repository = RepositoryProvider.shared.tripRepository(for: container)
    }
    
    // MARK: - Actions
    
    /// Loads all trips from the repository
    func loadTrips() async {
        guard let repository else { return }
        
        isLoading = true
        error = nil
        
        do {
            trips = try repository.fetchAllTrips()
        } catch {
            self.error = "Failed to load trips: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    /// Creates a new trip with optional destination
    func createTrip(name: String, destination: String = "", startDate: Date = Date()) async {
        guard let repository else { return }
        
        do {
            let trip = try repository.createTrip(
                name: name,
                destination: destination.isEmpty ? nil : destination,
                startDate: startDate
            )
            trips.insert(trip, at: 0)
        } catch {
            self.error = "Failed to create trip: \(error.localizedDescription)"
        }
    }
    
    /// Deletes a trip
    func deleteTrip(_ trip: Trip) async {
        guard let repository else { return }
        
        do {
            try repository.deleteTrip(trip)
            trips.removeAll { $0.id == trip.id }
        } catch {
            self.error = "Failed to delete trip: \(error.localizedDescription)"
        }
    }
    
    /// Deletes trips at specified offsets
    func deleteTrips(at offsets: IndexSet) async {
        for index in offsets {
            guard trips.indices.contains(index) else { continue }
            await deleteTrip(trips[index])
        }
    }
    
    /// Clears any error message
    func clearError() {
        error = nil
    }
}
