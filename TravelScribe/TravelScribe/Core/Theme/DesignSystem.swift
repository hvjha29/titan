import SwiftUI

// MARK: - TravelScribe Design System
// Based on the attached HTML mockups, creating a cohesive design system

/// App color palette inspired by the warm, travel-journal aesthetic
enum TSColors {
    // Primary accent color (warm orange)
    static let primary = Color(hex: "#ee652b")
    static let primaryDark = Color(hex: "#d6521b")
    
    // Background colors
    static let backgroundLight = Color(hex: "#fcf9f8")
    static let backgroundDark = Color(hex: "#221510")
    
    // Card/Surface colors
    static let cardLight = Color(hex: "#f4efe9")
    static let cardDark = Color(hex: "#362924")
    
    // Paper colors for content areas
    static let paperLight = Color.white
    static let paperDark = Color(hex: "#2d1b15")
    
    // Text colors
    static let textMain = Color(hex: "#1b120d")
    static let textMuted = Color(hex: "#9a634c")
    static let textLight = Color.white
    
    // Semantic colors
    static let success = Color(hex: "#4bee2b")
    static let warning = Color(hex: "#f39c12")
    static let error = Color(hex: "#e74c3c")
}

// MARK: - Color Extension for Hex Support

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Typography

enum TSTypography {
    static let displayFont = "Plus Jakarta Sans"
    static let serifFont = "Playfair Display"
    
    // Font styles
    static func title(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 24, weight: .bold))
    }
    
    static func headline(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 20, weight: .semibold))
    }
    
    static func body(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16, weight: .regular))
    }
    
    static func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
    }
}

// MARK: - Corner Radius Constants

enum TSRadius {
    static let small: CGFloat = 8
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let extraLarge: CGFloat = 32
    static let full: CGFloat = 9999
}

// MARK: - Spacing Constants

enum TSSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
}

// MARK: - Shadow Styles

extension View {
    func tsSoftShadow() -> some View {
        self.shadow(color: Color.black.opacity(0.08), radius: 15, x: 0, y: 5)
    }
    
    func tsNeumorphicShadow() -> some View {
        self
            .shadow(color: Color.black.opacity(0.1), radius: 10, x: 5, y: 5)
            .shadow(color: Color.white.opacity(0.7), radius: 10, x: -5, y: -5)
    }
    
    func tsPrimaryShadow() -> some View {
        self.shadow(color: TSColors.primary.opacity(0.4), radius: 20, x: 0, y: 10)
    }
}

// MARK: - Custom Button Styles

struct TSPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(TSColors.primary)
            .clipShape(Capsule())
            .tsPrimaryShadow()
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct TSSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(TSColors.textMain)
            .padding(.horizontal, TSSpacing.md)
            .padding(.vertical, TSSpacing.sm)
            .background(TSColors.cardLight)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct TSIconButtonStyle: ButtonStyle {
    let size: CGFloat
    
    init(size: CGFloat = 40) {
        self.size = size
    }
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: size, height: size)
            .background(TSColors.cardLight)
            .clipShape(Circle())
            .tsSoftShadow()
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Custom Card View

struct TSCard<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        content
            .background(TSColors.cardLight)
            .clipShape(RoundedRectangle(cornerRadius: TSRadius.large))
            .overlay(
                RoundedRectangle(cornerRadius: TSRadius.large)
                    .stroke(Color.white.opacity(0.5), lineWidth: 1)
            )
            .tsSoftShadow()
    }
}

// MARK: - Pill/Chip View

struct TSPill: View {
    let icon: String
    let text: String
    var iconColor: Color = TSColors.primary
    
    var body: some View {
        HStack(spacing: TSSpacing.xxs) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(iconColor)
            
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(TSColors.textMain)
        }
        .padding(.horizontal, TSSpacing.sm)
        .padding(.vertical, TSSpacing.xs)
        .background(Color.white.opacity(0.6))
        .clipShape(Capsule())
    }
}

// MARK: - Detail Chip (for extracted details)

struct TSDetailChip: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: TSSpacing.xxs) {
            HStack {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(TSColors.textMuted)
                    .tracking(0.5)
                
                Spacer()
                
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(TSColors.primary)
            }
            
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(TSColors.textMain)
            
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(TSColors.textMuted)
        }
        .padding(TSSpacing.md)
        .frame(minWidth: 140)
        .background(TSColors.paperLight)
        .clipShape(RoundedRectangle(cornerRadius: TSRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: TSRadius.medium)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
        .tsSoftShadow()
    }
}

// MARK: - Floating Action Button

struct TSFloatingActionButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: TSSpacing.sm) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 32, height: 32)
                    
                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                }
                
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            .padding(.leading, TSSpacing.md)
            .padding(.trailing, TSSpacing.lg)
            .padding(.vertical, TSSpacing.md)
            .background(TSColors.primary)
            .clipShape(Capsule())
            .tsPrimaryShadow()
        }
    }
}

// MARK: - Recording Button (Neumorphic style)

struct TSRecordButton: View {
    let isRecording: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                // Outer breathing rings (when recording)
                if isRecording {
                    Circle()
                        .fill(TSColors.primary.opacity(0.1))
                        .frame(width: 200, height: 200)
                        .scaleEffect(isRecording ? 1.1 : 1.0)
                        .animation(
                            .easeInOut(duration: 2).repeatForever(autoreverses: true),
                            value: isRecording
                        )
                    
                    Circle()
                        .fill(TSColors.primary.opacity(0.05))
                        .frame(width: 240, height: 240)
                        .scaleEffect(isRecording ? 1.2 : 1.0)
                        .animation(
                            .easeInOut(duration: 3).repeatForever(autoreverses: true),
                            value: isRecording
                        )
                }
                
                // Main button
                Circle()
                    .fill(TSColors.backgroundLight)
                    .frame(width: 160, height: 160)
                    .tsNeumorphicShadow()
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.4), lineWidth: 1)
                    )
                
                // Inner ring
                Circle()
                    .stroke(Color.black.opacity(0.03), lineWidth: 1)
                    .frame(width: 152, height: 152)
                
                // Mic icon
                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(TSColors.primary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Waveform Visualizer

struct TSWaveformView: View {
    let isAnimating: Bool
    
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(TSColors.textMain.opacity(0.4))
                    .frame(width: 3, height: heights[index])
                    .animation(
                        .easeInOut(duration: durations[index])
                            .repeatForever(autoreverses: true)
                            .delay(delays[index]),
                        value: isAnimating
                    )
            }
        }
        .frame(height: 32)
    }
    
    private var heights: [CGFloat] {
        isAnimating ? [12, 20, 32, 16, 24, 12] : [8, 8, 8, 8, 8, 8]
    }
    
    private var durations: [Double] {
        [1.0, 1.2, 0.8, 1.1, 0.9, 1.3]
    }
    
    private var delays: [Double] {
        [0, 0.1, 0.2, 0.3, 0.4, 0.5]
    }
}

// MARK: - Timeline Dot

struct TSTimelineDot: View {
    let isActive: Bool
    let isPrimary: Bool
    
    var body: some View {
        Circle()
            .fill(isPrimary ? TSColors.primary : TSColors.textMuted.opacity(isActive ? 0.4 : 0.3))
            .frame(width: isPrimary ? 16 : 12, height: isPrimary ? 16 : 12)
            .overlay(
                Circle()
                    .stroke(TSColors.backgroundLight, lineWidth: isPrimary ? 4 : 2)
            )
    }
}

// MARK: - Preview

#Preview("Design System") {
    ScrollView {
        VStack(spacing: 32) {
            // Colors
            HStack(spacing: 8) {
                Circle().fill(TSColors.primary).frame(width: 40, height: 40)
                Circle().fill(TSColors.backgroundLight).frame(width: 40, height: 40)
                Circle().fill(TSColors.cardLight).frame(width: 40, height: 40)
                Circle().fill(TSColors.textMain).frame(width: 40, height: 40)
                Circle().fill(TSColors.textMuted).frame(width: 40, height: 40)
            }
            
            // Pills
            HStack {
                TSPill(icon: "mappin.circle.fill", text: "Arashiyama")
                TSPill(icon: "building.2.fill", text: "Gion District")
            }
            
            // Detail Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    TSDetailChip(title: "Location", value: "The Leela", subtitle: "Udaipur, India", icon: "mappin.circle.fill")
                    TSDetailChip(title: "Cost", value: "₹ 32,000", subtitle: "Total Bill", icon: "creditcard.fill")
                    TSDetailChip(title: "Date", value: "Oct 14", subtitle: "2023", icon: "calendar")
                }
                .padding(.horizontal)
            }
            
            // Buttons
            VStack(spacing: 16) {
                Button("Save Entry") {}
                    .buttonStyle(TSPrimaryButtonStyle())
                
                TSFloatingActionButton(icon: "mic.fill", title: "Add Next Day") {}
            }
            .padding(.horizontal)
            
            // Record Button
            TSRecordButton(isRecording: true) {}
            
            // Waveform
            TSWaveformView(isAnimating: true)
        }
        .padding()
    }
    .background(TSColors.backgroundLight)
}
