import SwiftUI
import SwiftData

/// Recording View - Full screen capture mode
/// Based on recording_code.html mockup with neumorphic design
struct RecordingView: View {
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @State private var viewModel: RecordingViewModel?
    @State private var showingReview = false
    @State private var showingSettings = false
    
    let dayLog: DayLog
    
    var body: some View {
        ZStack {
            // Paper texture background
            TSColors.backgroundLight
                .ignoresSafeArea()
            
            // Subtle paper texture overlay
            paperTextureOverlay
            
            VStack(spacing: 0) {
                // Top Bar
                topBar
                
                Spacer()
                
                // Status Section
                statusSection
                
                Spacer()
                
                // Central Record Button
                recordButtonSection
                
                Spacer()
                
                // Bottom Controls
                bottomControls
                
                Spacer()
                    .frame(height: TSSpacing.xxl)
            }
        }
        .task {
            setupViewModel()
        }
        .fullScreenCover(isPresented: $showingReview) {
            if let vm = viewModel, case .reviewing(let response) = vm.flowState {
                ReviewEditView(
                    dayLog: dayLog,
                    initialProse: vm.editableProse,
                    initialExpenses: vm.editableExpenses,
                    onSave: {
                        Task {
                            try? await vm.save()
                            dismiss()
                        }
                    },
                    onDiscard: {
                        Task {
                            await vm.discard()
                        }
                    }
                )
            }
        }
        .onChange(of: viewModel?.flowState) { oldValue, newValue in
            if case .reviewing = newValue {
                showingReview = true
            } else if case .completed = newValue {
                dismiss()
            }
        }
    }
    
    // MARK: - Setup
    
    private func setupViewModel() {
        if let container = modelContext.container {
            let repository = RepositoryProvider.shared.tripRepository(for: container)
            viewModel = RecordingViewModel(dayLog: dayLog, repository: repository)
        }
    }
    
    // MARK: - Paper Texture Overlay
    
    private var paperTextureOverlay: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                // Create subtle noise pattern
                for _ in 0..<1000 {
                    let x = CGFloat.random(in: 0...size.width)
                    let y = CGFloat.random(in: 0...size.height)
                    let opacity = Double.random(in: 0.01...0.03)
                    
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: 1, height: 1)),
                        with: .color(Color.black.opacity(opacity))
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
    
    // MARK: - Top Bar
    
    private var topBar: some View {
        HStack {
            // Close button
            Button {
                Task {
                    await viewModel?.cancelRecording()
                    dismiss()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(TSColors.textMain)
                    .frame(width: 48, height: 48)
            }
            
            Spacer()
            
            // Settings button
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 20))
                    .foregroundStyle(TSColors.textMain)
                    .frame(width: 48, height: 48)
            }
        }
        .padding(.horizontal, TSSpacing.md)
        .padding(.top, TSSpacing.md)
    }
    
    // MARK: - Status Section
    
    private var statusSection: some View {
        VStack(spacing: TSSpacing.md) {
            // Language pill
            HStack(spacing: TSSpacing.xs) {
                Text("Hindi / English")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(TSColors.primary.opacity(0.8))
                    .textCase(.uppercase)
                    .tracking(1.5)
            }
            .padding(.horizontal, TSSpacing.md)
            .padding(.vertical, TSSpacing.xs)
            .background(Color.white.opacity(0.5))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.black.opacity(0.05), lineWidth: 1)
            )
            
            // Main status text
            Text(statusText)
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(TSColors.textMain.opacity(0.9))
                .tracking(-0.5)
            
            // Duration (when recording)
            if viewModel?.isRecording == true {
                Text(viewModel?.formattedDuration ?? "00:00")
                    .font(.system(size: 48, weight: .thin, design: .monospaced))
                    .foregroundStyle(TSColors.primary)
            }
        }
    }
    
    private var statusText: String {
        guard let vm = viewModel else { return "Ready" }
        
        switch vm.flowState {
        case .idle:
            return "Tap to record"
        case .recording:
            return "Listening..."
        case .processing:
            return "Processing..."
        case .reviewing:
            return "Review ready"
        case .saving:
            return "Saving..."
        case .completed:
            return "Saved!"
        case .error(let message):
            return message
        }
    }
    
    // MARK: - Record Button Section
    
    private var recordButtonSection: some View {
        ZStack {
            // Breathing animation rings
            if viewModel?.isRecording == true {
                breathingRings
            }
            
            // Main record button
            Button {
                Task {
                    await handleRecordButtonTap()
                }
            } label: {
                ZStack {
                    // Neumorphic circle base
                    Circle()
                        .fill(TSColors.backgroundLight)
                        .frame(width: 160, height: 160)
                        .shadow(color: Color.black.opacity(0.1), radius: 20, x: 10, y: 10)
                        .shadow(color: Color.white.opacity(0.9), radius: 20, x: -10, y: -10)
                    
                    // Inner border
                    Circle()
                        .stroke(Color.white.opacity(0.4), lineWidth: 1)
                        .frame(width: 160, height: 160)
                    
                    // Secondary inner ring
                    Circle()
                        .stroke(Color.black.opacity(0.03), lineWidth: 1)
                        .frame(width: 152, height: 152)
                    
                    // Icon
                    Group {
                        if viewModel?.isProcessing == true {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: TSColors.primary))
                                .scaleEffect(1.5)
                        } else {
                            Image(systemName: viewModel?.isRecording == true ? "stop.fill" : "mic.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(TSColors.primary)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(viewModel?.isProcessing == true)
        }
    }
    
    private var breathingRings: some View {
        ZStack {
            Circle()
                .fill(TSColors.primary.opacity(0.05))
                .frame(width: 256, height: 256)
                .blur(radius: 20)
                .scaleEffect(1.1)
                .animation(
                    .easeInOut(duration: 4).repeatForever(autoreverses: true),
                    value: viewModel?.isRecording
                )
            
            Circle()
                .fill(TSColors.primary.opacity(0.1))
                .frame(width: 200, height: 200)
                .blur(radius: 10)
                .scaleEffect(1.05)
                .animation(
                    .easeInOut(duration: 3).repeatForever(autoreverses: true),
                    value: viewModel?.isRecording
                )
        }
    }
    
    private func handleRecordButtonTap() async {
        guard let vm = viewModel else { return }
        
        if vm.isRecording {
            await vm.stopRecordingAndProcess()
        } else if vm.canStartRecording {
            await vm.startRecording()
        }
    }
    
    // MARK: - Bottom Controls
    
    private var bottomControls: some View {
        VStack(spacing: TSSpacing.lg) {
            // Waveform visualizer
            if viewModel?.isRecording == true {
                TSWaveformView(isAnimating: true)
                    .opacity(0.4)
            }
            
            // Hint text
            Text(hintText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TSColors.textMain.opacity(0.5))
                .textCase(.uppercase)
                .tracking(1)
            
            // Error state
            if case .error(let message) = viewModel?.flowState {
                VStack(spacing: TSSpacing.sm) {
                    Text(message)
                        .font(.system(size: 14))
                        .foregroundStyle(TSColors.error)
                        .multilineTextAlignment(.center)
                    
                    Button("Try Again") {
                        viewModel?.clearError()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TSColors.primary)
                }
                .padding(.horizontal, TSSpacing.xl)
            }
        }
    }
    
    private var hintText: String {
        guard let vm = viewModel else { return "" }
        
        switch vm.flowState {
        case .idle:
            return "Hold or tap to record"
        case .recording:
            return "Tap to stop"
        case .processing:
            return "Transcribing audio..."
        default:
            return ""
        }
    }
}

// MARK: - Waveform View (Enhanced)

struct TSWaveformView: View {
    let isAnimating: Bool
    
    @State private var animationPhase: [Bool] = Array(repeating: false, count: 6)
    
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(TSColors.textMain)
                    .frame(width: 4, height: animationPhase[index] ? heights[index] : 8)
                    .animation(
                        .easeInOut(duration: durations[index])
                            .repeatForever(autoreverses: true)
                            .delay(delays[index]),
                        value: animationPhase[index]
                    )
            }
        }
        .frame(height: 32)
        .onAppear {
            if isAnimating {
                for i in 0..<6 {
                    animationPhase[i] = true
                }
            }
        }
    }
    
    private var heights: [CGFloat] {
        [12, 20, 32, 16, 24, 12]
    }
    
    private var durations: [Double] {
        [1.0, 1.2, 0.8, 1.1, 0.9, 1.3]
    }
    
    private var delays: [Double] {
        [0, 0.1, 0.2, 0.3, 0.4, 0.5]
    }
}

// MARK: - Preview

#Preview {
    let dayLog = DayLog(dayNumber: 1, date: Date())
    
    RecordingView(dayLog: dayLog)
        .modelContainer(for: [Trip.self, DayLog.self, Expense.self], inMemory: true)
}
