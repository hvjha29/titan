import SwiftUI
import SwiftData

/// Main entry point for the TravelScribe app.
@main
struct TravelScribeApp: App {
    
    // MARK: - SwiftData Container
    
    let modelContainer: ModelContainer
    
    // MARK: - Initialization
    
    init() {
        do {
            let schema = Schema([
                Trip.self,
                DayLog.self,
                Expense.self
            ])
            
            let modelConfiguration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true
            )
            
            modelContainer = try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
            
        } catch {
            fatalError("Failed to initialize SwiftData container: \(error)")
        }
    }
    
    // MARK: - Body
    
    var body: some Scene {
        WindowGroup {
            RootContentView()
                .modelContainer(modelContainer)
        }
    }
}

// MARK: - Navigation Destination

/// Navigation destinations for the app
enum AppDestination: Hashable {
    case tripDetail(Trip)
    case dayLog(DayLog)
    case recording(DayLog)
    case review(DayLog, String, [ExtractedExpense])
    case addDetails(DayLog)
    
    func hash(into hasher: inout Hasher) {
        switch self {
        case .tripDetail(let trip):
            hasher.combine("tripDetail")
            hasher.combine(trip.id)
        case .dayLog(let dayLog):
            hasher.combine("dayLog")
            hasher.combine(dayLog.id)
        case .recording(let dayLog):
            hasher.combine("recording")
            hasher.combine(dayLog.id)
        case .review(let dayLog, _, _):
            hasher.combine("review")
            hasher.combine(dayLog.id)
        case .addDetails(let dayLog):
            hasher.combine("addDetails")
            hasher.combine(dayLog.id)
        }
    }
    
    static func == (lhs: AppDestination, rhs: AppDestination) -> Bool {
        switch (lhs, rhs) {
        case (.tripDetail(let l), .tripDetail(let r)):
            return l.id == r.id
        case (.dayLog(let l), .dayLog(let r)):
            return l.id == r.id
        case (.recording(let l), .recording(let r)):
            return l.id == r.id
        case (.review(let l, _, _), .review(let r, _, _)):
            return l.id == r.id
        case (.addDetails(let l), .addDetails(let r)):
            return l.id == r.id
        default:
            return false
        }
    }
}

// MARK: - Root Content View

/// Root view that sets up navigation and injects dependencies.
struct RootContentView: View {
    
    @Environment(\.modelContext) private var modelContext
    @State private var navigationPath = NavigationPath()
    @State private var homeViewModel = HomeViewModel()
    @State private var selectedTrip: Trip?
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            TripListView(
                viewModel: homeViewModel,
                onSelectTrip: { trip in
                    selectedTrip = trip
                }
            )
            .navigationDestination(for: AppDestination.self) { destination in
                destinationView(for: destination)
            }
            .sheet(item: $selectedTrip) { trip in
                NavigationStack {
                    TripTimelineView(
                        trip: trip,
                        onDayTap: { dayLog in
                            selectedTrip = nil
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                navigationPath.append(AppDestination.addDetails(dayLog))
                            }
                        },
                        onAddDay: {
                            Task {
                                if let container = modelContext.container {
                                    let vm = TripDetailViewModel(trip: trip)
                                    vm.configure(with: container)
                                    if let newDay = await vm.createDayLog() {
                                        selectedTrip = nil
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                            navigationPath.append(AppDestination.recording(newDay))
                                        }
                                    }
                                }
                            }
                        },
                        onRecordNew: { dayLog in
                            selectedTrip = nil
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                navigationPath.append(AppDestination.recording(dayLog))
                            }
                        }
                    )
                }
                .presentationDetents([.large])
            }
        }
        .task {
            if let container = modelContext.container {
                homeViewModel.configure(with: container)
                await homeViewModel.loadTrips()
            }
        }
    }
    
    @ViewBuilder
    private func destinationView(for destination: AppDestination) -> some View {
        switch destination {
        case .tripDetail(let trip):
            TripTimelineView(
                trip: trip,
                onDayTap: { dayLog in
                    navigationPath.append(AppDestination.addDetails(dayLog))
                },
                onAddDay: {
                    Task {
                        if let container = modelContext.container {
                            let vm = TripDetailViewModel(trip: trip)
                            vm.configure(with: container)
                            if let newDay = await vm.createDayLog() {
                                navigationPath.append(AppDestination.recording(newDay))
                            }
                        }
                    }
                },
                onRecordNew: { dayLog in
                    navigationPath.append(AppDestination.recording(dayLog))
                }
            )
            
        case .dayLog(let dayLog):
            AddDetailsView(
                dayLog: dayLog,
                onRecordMore: {
                    navigationPath.append(AppDestination.recording(dayLog))
                },
                onDone: {
                    navigationPath.removeLast()
                }
            )
            
        case .recording(let dayLog):
            RecordingView(
                dayLog: dayLog,
                onComplete: { prose, expenses in
                    navigationPath.append(AppDestination.review(dayLog, prose, expenses))
                },
                onCancel: {
                    navigationPath.removeLast()
                }
            )
            
        case .review(let dayLog, let prose, let expenses):
            ReviewEditView(
                dayLog: dayLog,
                initialProse: prose,
                initialExpenses: expenses,
                onSave: {
                    // Pop back to trip timeline
                    navigationPath.removeLast(2)
                },
                onContinue: {
                    // Go back to recording to add more
                    navigationPath.removeLast()
                }
            )
            
        case .addDetails(let dayLog):
            AddDetailsView(
                dayLog: dayLog,
                onRecordMore: {
                    navigationPath.append(AppDestination.recording(dayLog))
                },
                onDone: {
                    navigationPath.removeLast()
                }
            )
        }
    }
}

// MARK: - Trip List View (New Home Screen)

struct TripListView: View {
    
    @Bindable var viewModel: HomeViewModel
    @State private var showingNewTripSheet = false
    @State private var newTripName = ""
    @State private var newTripDestination = ""
    let onSelectTrip: (Trip) -> Void
    
    var body: some View {
        ZStack {
            TSColors.cream.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("TravelScribe")
                                .font(TSTypography.title)
                                .foregroundColor(TSColors.espresso)
                            
                            Text("Your travel stories")
                                .font(TSTypography.caption)
                                .foregroundColor(TSColors.warmGray)
                        }
                        
                        Spacer()
                        
                        Button {
                            showingNewTripSheet = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(TSColors.rust)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    
                    if viewModel.isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.top, 100)
                    } else if viewModel.trips.isEmpty {
                        emptyStateView
                    } else {
                        tripCardsView
                    }
                }
            }
        }
        .sheet(isPresented: $showingNewTripSheet) {
            NewTripSheet(tripName: $newTripName, destination: $newTripDestination) {
                Task {
                    await viewModel.createTrip(name: newTripName, destination: newTripDestination)
                    newTripName = ""
                    newTripDestination = ""
                }
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: "airplane.departure")
                .font(.system(size: 60))
                .foregroundColor(TSColors.sage)
            
            Text("No trips yet")
                .font(TSTypography.headline)
                .foregroundColor(TSColors.espresso)
            
            Text("Start your travel journal by creating your first trip")
                .font(TSTypography.body)
                .foregroundColor(TSColors.warmGray)
                .multilineTextAlignment(.center)
            
            Button {
                showingNewTripSheet = true
            } label: {
                Text("Create Trip")
                    .font(TSTypography.button)
                    .foregroundColor(.white)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 14)
                    .background(TSColors.rust)
                    .cornerRadius(25)
            }
        }
        .padding(40)
        .padding(.top, 60)
    }
    
    private var tripCardsView: some View {
        LazyVStack(spacing: 16) {
            ForEach(viewModel.filteredTrips) { trip in
                TripCardView(trip: trip) {
                    onSelectTrip(trip)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }
}

// MARK: - Trip Card View

struct TripCardView: View {
    
    let trip: Trip
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trip.name)
                            .font(TSTypography.headline)
                            .foregroundColor(TSColors.espresso)
                        
                        if let destination = trip.destination, !destination.isEmpty {
                            Label(destination, systemImage: "mappin.circle.fill")
                                .font(TSTypography.caption)
                                .foregroundColor(TSColors.warmGray)
                        }
                    }
                    
                    Spacer()
                    
                    if trip.isOngoing {
                        Text("Active")
                            .font(TSTypography.caption)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(TSColors.sage)
                            .cornerRadius(12)
                    }
                }
                
                HStack(spacing: 20) {
                    Label(
                        trip.startDate.formatted(date: .abbreviated, time: .omitted),
                        systemImage: "calendar"
                    )
                    .font(TSTypography.caption)
                    .foregroundColor(TSColors.warmGray)
                    
                    if !trip.dayLogs.isEmpty {
                        Label(
                            "\(trip.dayLogs.count) days",
                            systemImage: "doc.text"
                        )
                        .font(TSTypography.caption)
                        .foregroundColor(TSColors.warmGray)
                    }
                    
                    Spacer()
                    
                    Text(formattedExpenses)
                        .font(TSTypography.subheadline)
                        .foregroundColor(TSColors.rust)
                }
            }
            .padding(20)
            .background(Color.white)
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
    
    private var formattedExpenses: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "INR"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: trip.totalExpenses as NSDecimalNumber) ?? "₹0"
    }
}

// MARK: - Trip Timeline View (Day-by-Day View)

struct TripTimelineView: View {
    
    let trip: Trip
    let onDayTap: (DayLog) -> Void
    let onAddDay: () -> Void
    let onRecordNew: (DayLog) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ZStack {
            TSColors.cream.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(TSColors.warmGray)
                            .padding(10)
                            .background(Color.white)
                            .clipShape(Circle())
                    }
                    
                    Spacer()
                    
                    VStack {
                        Text(trip.name)
                            .font(TSTypography.headline)
                            .foregroundColor(TSColors.espresso)
                        
                        if let destination = trip.destination {
                            Text(destination)
                                .font(TSTypography.caption)
                                .foregroundColor(TSColors.warmGray)
                        }
                    }
                    
                    Spacer()
                    
                    // Invisible balance
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                
                if trip.dayLogs.isEmpty {
                    emptyDaysView
                } else {
                    timelineScrollView
                }
                
                // Add Day Button
                Button(action: onAddDay) {
                    HStack {
                        Image(systemName: "plus")
                        Text("Add Day")
                    }
                    .font(TSTypography.button)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(TSColors.rust)
                    .cornerRadius(16)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }
    
    private var emptyDaysView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "doc.text")
                .font(.system(size: 48))
                .foregroundColor(TSColors.sage)
            
            Text("No days recorded yet")
                .font(TSTypography.body)
                .foregroundColor(TSColors.warmGray)
            
            Text("Tap 'Add Day' to start journaling")
                .font(TSTypography.caption)
                .foregroundColor(TSColors.warmGray)
            
            Spacer()
        }
    }
    
    private var timelineScrollView: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(sortedDayLogs) { dayLog in
                    TimelineDayRow(
                        dayLog: dayLog,
                        isLast: dayLog.id == sortedDayLogs.last?.id,
                        onTap: { onDayTap(dayLog) },
                        onRecord: { onRecordNew(dayLog) }
                    )
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
    }
    
    private var sortedDayLogs: [DayLog] {
        trip.dayLogs.sorted { $0.dayNumber < $1.dayNumber }
    }
}

// MARK: - Timeline Day Row

struct TimelineDayRow: View {
    
    let dayLog: DayLog
    let isLast: Bool
    let onTap: () -> Void
    let onRecord: () -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Timeline line and dot
            VStack(spacing: 0) {
                Circle()
                    .fill(dayLog.hasContent ? TSColors.rust : TSColors.warmGray.opacity(0.3))
                    .frame(width: 12, height: 12)
                
                if !isLast {
                    Rectangle()
                        .fill(TSColors.warmGray.opacity(0.2))
                        .frame(width: 2)
                        .frame(minHeight: 80)
                }
            }
            
            // Day content card
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(dayLog.dayLabel)
                            .font(TSTypography.headline)
                            .foregroundColor(TSColors.espresso)
                        
                        Spacer()
                        
                        Text(dayLog.date.formatted(date: .abbreviated, time: .omitted))
                            .font(TSTypography.caption)
                            .foregroundColor(TSColors.warmGray)
                    }
                    
                    if dayLog.hasContent {
                        Text(dayLog.prose)
                            .font(TSTypography.body)
                            .foregroundColor(TSColors.warmGray)
                            .lineLimit(2)
                        
                        if !dayLog.expenses.isEmpty {
                            HStack {
                                Text("\(dayLog.expenses.count) expenses")
                                    .font(TSTypography.caption)
                                    .foregroundColor(TSColors.warmGray)
                                
                                Spacer()
                                
                                Text(formattedTotal)
                                    .font(TSTypography.subheadline)
                                    .foregroundColor(TSColors.rust)
                            }
                        }
                    } else {
                        Button(action: onRecord) {
                            Label("Record", systemImage: "mic.fill")
                                .font(TSTypography.caption)
                                .foregroundColor(TSColors.rust)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: Color.black.opacity(0.03), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, isLast ? 0 : 8)
    }
    
    private var formattedTotal: String {
        let total = dayLog.expenses.reduce(Decimal.zero) { $0 + $1.amount }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "INR"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: total as NSDecimalNumber) ?? "₹0"
    }
}

// MARK: - New Trip Sheet

struct NewTripSheet: View {
    
    @Environment(\.dismiss) private var dismiss
    @Binding var tripName: String
    @Binding var destination: String
    let onCreate: () -> Void
    
    var body: some View {
        NavigationStack {
            ZStack {
                TSColors.cream.ignoresSafeArea()
                
                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Trip Name")
                            .font(TSTypography.caption)
                            .foregroundColor(TSColors.warmGray)
                        
                        TextField("e.g., Summer in Europe", text: $tripName)
                            .font(TSTypography.body)
                            .padding()
                            .background(Color.white)
                            .cornerRadius(12)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Destination")
                            .font(TSTypography.caption)
                            .foregroundColor(TSColors.warmGray)
                        
                        TextField("e.g., Paris, France", text: $destination)
                            .font(TSTypography.body)
                            .padding()
                            .background(Color.white)
                            .cornerRadius(12)
                    }
                    
                    Spacer()
                    
                    Button {
                        onCreate()
                        dismiss()
                    } label: {
                        Text("Create Trip")
                            .font(TSTypography.button)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                tripName.trimmingCharacters(in: .whitespaces).isEmpty
                                    ? TSColors.warmGray
                                    : TSColors.rust
                            )
                            .cornerRadius(16)
                    }
                    .disabled(tripName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(24)
            }
            .navigationTitle("New Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(TSColors.warmGray)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Previews

#Preview("Trip List") {
    RootContentView()
        .modelContainer(for: [Trip.self, DayLog.self, Expense.self], inMemory: true)
}

#Preview("Trip Timeline") {
    let trip = Trip(name: "Test Trip", destination: "Paris")
    return TripTimelineView(
        trip: trip,
        onDayTap: { _ in },
        onAddDay: { },
        onRecordNew: { _ in }
    )
}

#Preview("Trip Card") {
    let trip = Trip(name: "Summer in Italy", destination: "Rome, Florence, Venice")
    return TripCardView(trip: trip) { }
        .padding()
        .background(TSColors.cream)
}
