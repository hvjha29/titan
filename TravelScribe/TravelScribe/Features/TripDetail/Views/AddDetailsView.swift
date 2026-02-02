import SwiftUI
import SwiftData

/// Add Details View - Continue adding to an existing day's story
/// Based on single_code.html mockup with green accent
struct AddDetailsView: View {
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let dayLog: DayLog
    
    @State private var isRecording = false
    @State private var showingRecordingSheet = false
    
    var body: some View {
        ZStack {
            // Background
            Color(hex: "#f6f8f6")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Navigation
                topNavigationBar
                
                // Main Content
                ScrollView {
                    VStack(spacing: TSSpacing.lg) {
                        // Headline
                        headlineSection
                        
                        // Paper content area showing existing content
                        paperContentPreview
                    }
                }
                
                // Bottom Action Area
                bottomActionArea
            }
        }
    }
    
    // MARK: - Top Navigation Bar
    
    private var topNavigationBar: some View {
        HStack {
            // Back button
            Button {
                dismiss()
            } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color(hex: "#101b0d"))
                    .frame(width: 40, height: 40)
            }
            
            Spacer()
            
            // Title
            Text("Add Details")
                .font(.custom("Newsreader", size: 17))
                .fontWeight(.bold)
                .foregroundStyle(Color(hex: "#101b0d"))
            
            Spacer()
            
            // Spacer for balance
            Color.clear
                .frame(width: 40, height: 40)
        }
        .padding(.horizontal, TSSpacing.md)
        .padding(.top, TSSpacing.xl)
        .padding(.bottom, TSSpacing.sm)
    }
    
    // MARK: - Headline Section
    
    private var headlineSection: some View {
        Text("What happened next?")
            .font(.custom("Newsreader", size: 32))
            .fontWeight(.medium)
            .italic()
            .foregroundStyle(Color(hex: "#101b0d"))
            .multilineTextAlignment(.center)
            .padding(.horizontal, TSSpacing.lg)
            .padding(.top, TSSpacing.md)
    }
    
    // MARK: - Paper Content Preview
    
    private var paperContentPreview: some View {
        VStack(alignment: .leading, spacing: TSSpacing.md) {
            // Show existing prose with fade effect
            if !dayLog.prose.isEmpty {
                ZStack(alignment: .bottom) {
                    Text(dayLog.prose)
                        .font(.custom("Newsreader", size: 18))
                        .foregroundStyle(Color(hex: "#101b0d").opacity(0.5))
                        .lineSpacing(6)
                        .blur(radius: 0.5)
                    
                    // Fade overlay
                    LinearGradient(
                        colors: [
                            Color.clear,
                            Color.white.opacity(0.9),
                            Color.white
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 100)
                }
            } else {
                Text("Your story will appear here...")
                    .font(.custom("Newsreader", size: 18))
                    .foregroundStyle(Color(hex: "#101b0d").opacity(0.3))
                    .italic()
            }
        }
        .padding(TSSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 300)
        .background(
            RoundedRectangle(cornerRadius: TSRadius.large)
                .fill(Color.white)
                .overlay(
                    // Dot pattern texture
                    GeometryReader { geometry in
                        Canvas { context, size in
                            let gridSize: CGFloat = 24
                            for x in stride(from: 0, to: size.width, by: gridSize) {
                                for y in stride(from: 0, to: size.height, by: gridSize) {
                                    context.fill(
                                        Path(ellipseIn: CGRect(x: x, y: y, width: 1, height: 1)),
                                        with: .color(Color.black.opacity(0.03))
                                    )
                                }
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: TSRadius.large))
                )
                .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TSRadius.large)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
        .padding(.horizontal, TSSpacing.lg)
    }
    
    // MARK: - Bottom Action Area
    
    private var bottomActionArea: some View {
        VStack(spacing: TSSpacing.md) {
            // Bounce indicator
            Text("Tap to talk")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color(hex: "#599a4c"))
                .padding(.horizontal, TSSpacing.md)
                .padding(.vertical, TSSpacing.xs)
                .background(Color.white)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.black.opacity(0.05), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
                .offset(y: isRecording ? 0 : -5)
                .animation(
                    .easeInOut(duration: 1.5).repeatForever(autoreverses: true),
                    value: isRecording == false
                )
            
            // Record button
            Button {
                showingRecordingSheet = true
            } label: {
                ZStack {
                    // Outer ripple rings
                    ForEach(0..<2) { index in
                        Circle()
                            .stroke(Color(hex: "#4bee2b").opacity(0.3 - Double(index) * 0.1), lineWidth: 1)
                            .frame(width: 90 + CGFloat(index) * 20, height: 90 + CGFloat(index) * 20)
                            .scaleEffect(isRecording ? 1.1 : 1.0)
                            .animation(
                                .easeInOut(duration: 1.5 + Double(index) * 0.3)
                                    .repeatForever(autoreverses: true),
                                value: isRecording
                            )
                    }
                    
                    // Main button
                    Circle()
                        .fill(Color(hex: "#4bee2b"))
                        .frame(width: 80, height: 80)
                        .shadow(color: Color(hex: "#4bee2b").opacity(0.3), radius: 15, x: 0, y: 5)
                    
                    // Mic icon
                    Image(systemName: "mic.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color(hex: "#101b0d"))
                }
            }
            
            // Auto-save label
            Text("Auto-saving to journal")
                .font(.system(size: 11))
                .foregroundStyle(Color(hex: "#599a4c").opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .background(
            LinearGradient(
                colors: [
                    Color(hex: "#f6f8f6").opacity(0),
                    Color(hex: "#f6f8f6"),
                    Color(hex: "#f6f8f6")
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .fullScreenCover(isPresented: $showingRecordingSheet) {
            RecordingView(dayLog: dayLog)
        }
    }
}

// MARK: - Preview

#Preview {
    let dayLog = DayLog(dayNumber: 1, date: Date())
    dayLog.prose = """
    The morning light hit the Piazza San Marco just as we arrived. The pigeons were already gathering, a fluttering grey cloud against the ancient stones.

    We stopped for an espresso at Caffe Florian. The velvet seats felt like stepping back into the 18th century. The waiter, dressed in a crisp white jacket...
    """
    
    return AddDetailsView(dayLog: dayLog)
        .modelContainer(for: [Trip.self, DayLog.self, Expense.self], inMemory: true)
}
