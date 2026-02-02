import SwiftUI
import SwiftData

/// Trip Timeline View - Main screen showing day-by-day timeline
/// Based on main_code.html mockup with vertical timeline design
struct TripTimelineView: View {
    
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: TripDetailViewModel
    @State private var showingRecording = false
    @State private var selectedDayLog: DayLog?
    
    let trip: Trip
    
    init(trip: Trip) {
        self.trip = trip
        self._viewModel = State(initialValue: TripDetailViewModel(trip: trip))
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Background
            TSColors.backgroundLight
                .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // Hero Header
                    TripHeroHeader(trip: trip)
                    
                    // Timeline Section
                    VStack(spacing: 0) {
                        timelineContent
                    }
                    .padding(.horizontal, TSSpacing.md)
                    
                    // Bottom spacer for FAB
                    Spacer()
                        .frame(height: 120)
                }
            }
            
            // Floating Action Button
            VStack {
                Spacer()
                
                TSFloatingActionButton(
                    icon: "mic.fill",
                    title: "Add Next Day"
                ) {
                    Task {
                        if let newDay = await viewModel.createDayLog() {
                            selectedDayLog = newDay
                            showingRecording = true
                        }
                    }
                }
                .padding(.bottom, 100) // Above tab bar
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text("My Journal")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(TSColors.textMuted)
                        .textCase(.uppercase)
                        .tracking(1)
                    
                    HStack(spacing: 6) {
                        Image(systemName: "book.pages.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(TSColors.primary)
                        
                        Text("TravelScribe")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(TSColors.textMain)
                    }
                }
            }
            
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    // Settings action
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(TSColors.textMain)
                }
                .buttonStyle(TSIconButtonStyle())
            }
        }
        .fullScreenCover(isPresented: $showingRecording) {
            if let dayLog = selectedDayLog {
                RecordingView(dayLog: dayLog)
            }
        }
        .task {
            if let container = modelContext.container {
                viewModel.configure(with: container)
                await viewModel.loadDayLogs()
            }
        }
    }
    
    // MARK: - Timeline Content
    
    @ViewBuilder
    private var timelineContent: some View {
        if viewModel.dayLogs.isEmpty {
            emptyTimelineView
        } else {
            // Vertical timeline with dashed line
            HStack(alignment: .top, spacing: 0) {
                // Timeline line
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.dayLogs.enumerated()), id: \.element.id) { index, dayLog in
                        TimelineDayCard(
                            dayLog: dayLog,
                            isToday: index == 0,
                            isLast: index == viewModel.dayLogs.count - 1
                        ) {
                            selectedDayLog = dayLog
                            showingRecording = true
                        }
                    }
                }
            }
            .padding(.leading, TSSpacing.sm)
        }
    }
    
    private var emptyTimelineView: some View {
        VStack(spacing: TSSpacing.lg) {
            Image(systemName: "airplane.departure")
                .font(.system(size: 64))
                .foregroundStyle(TSColors.textMuted.opacity(0.5))
            
            Text("Start Your Journey")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(TSColors.textMain)
            
            Text("Tap the button below to record your first day's experiences")
                .font(.system(size: 14))
                .foregroundStyle(TSColors.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, TSSpacing.xl)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, TSSpacing.xxl)
    }
}

// MARK: - Trip Hero Header

struct TripHeroHeader: View {
    let trip: Trip
    
    var body: some View {
        VStack(spacing: TSSpacing.md) {
            // Cover Image
            ZStack(alignment: .bottomLeading) {
                // Placeholder gradient for cover image
                if let imageData = trip.coverImageData,
                   let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 200)
                        .clipped()
                } else {
                    LinearGradient(
                        colors: [
                            TSColors.primary.opacity(0.8),
                            TSColors.primary.opacity(0.4)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 200)
                    .overlay(
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 48))
                            .foregroundStyle(.white.opacity(0.5))
                    )
                }
                
                // Gradient overlay
                LinearGradient(
                    colors: [.clear, .black.opacity(0.6)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Trip info overlay
                VStack(alignment: .leading, spacing: TSSpacing.xxs) {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(TSColors.primary)
                        
                        Text(trip.notes ?? "Adventure")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    
                    Text(trip.name)
                        .font(.system(size: 28, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                }
                .padding(TSSpacing.lg)
            }
            .clipShape(RoundedRectangle(cornerRadius: TSRadius.extraLarge))
            .tsSoftShadow()
            .padding(.horizontal, TSSpacing.md)
            
            // Trip metadata row
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(trip.startDate.formatted(.dateTime.month().year()))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TSColors.textMuted)
                    
                    Text("Trip Timeline")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(TSColors.textMain)
                }
                
                Spacer()
                
                // Days pill
                HStack(spacing: 4) {
                    Text("\(trip.numberOfDays) Days")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(TSColors.primary)
                }
                .padding(.horizontal, TSSpacing.sm)
                .padding(.vertical, TSSpacing.xxs)
                .background(TSColors.cardLight)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(TSColors.primary.opacity(0.2), lineWidth: 1)
                )
            }
            .padding(.horizontal, TSSpacing.lg)
        }
        .padding(.bottom, TSSpacing.lg)
    }
}

// MARK: - Timeline Day Card

struct TimelineDayCard: View {
    let dayLog: DayLog
    let isToday: Bool
    let isLast: Bool
    let onTap: () -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: TSSpacing.md) {
            // Timeline connector
            VStack(spacing: 0) {
                // Dot
                Circle()
                    .fill(isToday ? TSColors.primary : TSColors.textMuted.opacity(0.4))
                    .frame(width: isToday ? 16 : 12, height: isToday ? 16 : 12)
                    .overlay(
                        Circle()
                            .stroke(TSColors.backgroundLight, lineWidth: isToday ? 4 : 2)
                    )
                
                // Line (if not last)
                if !isLast {
                    Rectangle()
                        .fill(TSColors.primary.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 20)
            
            // Card content
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: TSSpacing.sm) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isToday ? "Day \(dayLog.dayNumber) • Today" : "Day \(dayLog.dayNumber)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isToday ? TSColors.primary : TSColors.textMuted)
                                .textCase(.uppercase)
                                .tracking(0.5)
                            
                            Text(dayLog.date.formatted(.dateTime.month(.abbreviated).day()))
                                .font(.system(size: 24, weight: .bold, design: .serif))
                                .foregroundStyle(TSColors.textMain)
                        }
                        
                        Spacer()
                        
                        if isToday && dayLog.prose.isEmpty {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 20))
                                .foregroundStyle(TSColors.textMuted)
                                .frame(width: 40, height: 40)
                                .background(Color.white)
                                .clipShape(Circle())
                                .tsSoftShadow()
                        }
                    }
                    
                    // Location pills
                    if !dayLog.expenses.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: TSSpacing.xs) {
                                ForEach(dayLog.expenses.prefix(3)) { expense in
                                    TSPill(
                                        icon: expense.category.sfSymbol,
                                        text: expense.label.truncated(to: 15)
                                    )
                                }
                            }
                        }
                    }
                    
                    // Prose preview
                    if !dayLog.prose.isEmpty {
                        Text(dayLog.prose)
                            .font(.system(size: 14))
                            .foregroundStyle(TSColors.textMain.opacity(0.8))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    } else {
                        Text("Tap to add your story...")
                            .font(.system(size: 14))
                            .foregroundStyle(TSColors.textMuted)
                            .italic()
                    }
                    
                    // Photo thumbnails (placeholder)
                    if dayLog.hasContent && !dayLog.expenses.isEmpty {
                        HStack(spacing: TSSpacing.xs) {
                            RoundedRectangle(cornerRadius: TSRadius.medium)
                                .fill(TSColors.cardLight)
                                .frame(width: 48, height: 48)
                                .overlay(
                                    Image(systemName: "photo")
                                        .foregroundStyle(TSColors.textMuted)
                                )
                            
                            if dayLog.expenses.count > 1 {
                                Text("+\(dayLog.expenses.count - 1)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(TSColors.textMuted)
                                    .frame(width: 48, height: 48)
                                    .background(Color.white.opacity(0.6))
                                    .clipShape(RoundedRectangle(cornerRadius: TSRadius.medium))
                            }
                        }
                    }
                }
                .padding(TSSpacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(TSColors.cardLight)
                .clipShape(RoundedRectangle(cornerRadius: TSRadius.large))
                .overlay(
                    RoundedRectangle(cornerRadius: TSRadius.large)
                        .stroke(Color.white.opacity(0.5), lineWidth: 1)
                )
                .tsSoftShadow()
            }
            .buttonStyle(.plain)
            .opacity(isToday ? 1.0 : 0.8)
        }
        .padding(.bottom, TSSpacing.lg)
    }
}

// MARK: - ExpenseCategory SF Symbol Extension

extension ExpenseCategory {
    var sfSymbol: String {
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
}

// MARK: - Preview

#Preview {
    NavigationStack {
        TripTimelineView(trip: .preview)
    }
    .modelContainer(for: [Trip.self, DayLog.self, Expense.self], inMemory: true)
}

// MARK: - Preview Data

extension Trip {
    static var preview: Trip {
        let trip = Trip(name: "Kyoto Autumn", startDate: Date(), notes: "Japan")
        
        let day1 = DayLog(dayNumber: 1, date: Date().addingTimeInterval(-86400 * 3), trip: trip)
        day1.prose = "The thousand torii gates were endless. Climbed to the very top for a view of the whole city..."
        
        let day2 = DayLog(dayNumber: 2, date: Date().addingTimeInterval(-86400 * 2), trip: trip)
        day2.prose = "Spotted a Geisha on the way to tea. The historic streets feel like time travel. Had the best kaiseki dinner..."
        
        let day3 = DayLog(dayNumber: 3, date: Date().addingTimeInterval(-86400), trip: trip)
        day3.prose = "Walked through the bamboo forest at dawn. The light filtering through the stalks was magical. Stopped for matcha ice cream..."
        
        let day4 = DayLog(dayNumber: 4, date: Date(), trip: trip)
        
        trip.dayLogs = [day4, day3, day2, day1]
        
        return trip
    }
}
