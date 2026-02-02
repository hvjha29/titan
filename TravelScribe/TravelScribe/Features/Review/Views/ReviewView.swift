import SwiftUI
import SwiftData

/// Review & Edit View - Journal entry editing with extracted details
/// Based on edit_code.html mockup
struct ReviewEditView: View {
    
    @Environment(\.dismiss) private var dismiss
    
    let dayLog: DayLog
    
    @State private var title: String
    @State private var prose: String
    @State private var expenses: [EditableExpense]
    @State private var isSaving = false
    @State private var showingDiscardAlert = false
    
    let onSave: () -> Void
    let onDiscard: () -> Void
    
    init(
        dayLog: DayLog,
        initialProse: String = "",
        initialExpenses: [EditableExpense] = [],
        onSave: @escaping () -> Void = {},
        onDiscard: @escaping () -> Void = {}
    ) {
        self.dayLog = dayLog
        self._title = State(initialValue: "Day \(dayLog.dayNumber) Entry")
        self._prose = State(initialValue: initialProse.isEmpty ? dayLog.prose : initialProse)
        self._expenses = State(initialValue: initialExpenses.isEmpty 
            ? dayLog.expenses.map { EditableExpense(from: $0) }
            : initialExpenses
        )
        self.onSave = onSave
        self.onDiscard = onDiscard
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Background
            TSColors.backgroundLight
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Navigation
                topNavigationBar
                
                // Main Content
                ScrollView {
                    VStack(spacing: 0) {
                        // Paper Sheet Area
                        paperContentArea
                        
                        // Extracted Details Section
                        extractedDetailsSection
                        
                        // Bottom spacer for save button
                        Spacer()
                            .frame(height: 120)
                    }
                }
            }
            
            // Bottom Save Button
            saveButtonArea
        }
        .alert("Discard Changes?", isPresented: $showingDiscardAlert) {
            Button("Discard", role: .destructive) {
                onDiscard()
                dismiss()
            }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("Your unsaved changes will be lost.")
        }
    }
    
    // MARK: - Top Navigation Bar
    
    private var topNavigationBar: some View {
        HStack {
            // Back button
            Button {
                showingDiscardAlert = true
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TSColors.textMain)
                    .frame(width: 40, height: 40)
            }
            
            Spacer()
            
            // Title
            Text("Review Entry")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(TSColors.textMain)
            
            Spacer()
            
            // Share button
            Button {
                // Share action
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18))
                    .foregroundStyle(TSColors.textMain)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, TSSpacing.md)
        .padding(.vertical, TSSpacing.sm)
        .background(
            TSColors.backgroundLight.opacity(0.95)
                .background(.ultraThinMaterial)
        )
    }
    
    // MARK: - Paper Content Area
    
    private var paperContentArea: some View {
        VStack(alignment: .leading, spacing: TSSpacing.md) {
            // Title input
            VStack(alignment: .leading, spacing: TSSpacing.xxs) {
                TextField("Title your story...", text: $title)
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundStyle(TSColors.textMain)
                    .textFieldStyle(.plain)
                
                // Date/time label
                HStack(spacing: TSSpacing.xs) {
                    Image(systemName: "clock")
                        .font(.system(size: 14))
                        .foregroundStyle(TSColors.textMuted)
                    
                    Text(dayLog.date.formatted(.dateTime.weekday(.wide).hour().minute()))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TSColors.textMuted)
                }
            }
            
            // Divider
            Rectangle()
                .fill(TSColors.textMuted.opacity(0.1))
                .frame(height: 1)
            
            // Body text area
            ZStack(alignment: .topLeading) {
                if prose.isEmpty {
                    Text("Start writing or dictating your travel memories...")
                        .font(.system(size: 17))
                        .foregroundStyle(TSColors.textMuted.opacity(0.5))
                        .padding(.top, 8)
                }
                
                TextEditor(text: $prose)
                    .font(.system(size: 17))
                    .foregroundStyle(TSColors.textMain.opacity(0.9))
                    .scrollContentBackground(.hidden)
                    .background(.clear)
                    .frame(minHeight: 250)
            }
        }
        .padding(TSSpacing.lg)
        .background(paperTextureBackground)
    }
    
    private var paperTextureBackground: some View {
        ZStack {
            // Paper base
            TSColors.paperLight
            
            // Subtle texture
            GeometryReader { geometry in
                Canvas { context, size in
                    for _ in 0..<500 {
                        let x = CGFloat.random(in: 0...size.width)
                        let y = CGFloat.random(in: 0...size.height)
                        
                        context.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: 1, height: 1)),
                            with: .color(Color.black.opacity(0.01))
                        )
                    }
                }
            }
        }
    }
    
    // MARK: - Extracted Details Section
    
    private var extractedDetailsSection: some View {
        VStack(alignment: .leading, spacing: TSSpacing.md) {
            // Section header
            HStack(spacing: TSSpacing.xs) {
                Image(systemName: "sparkles")
                    .font(.system(size: 16))
                    .foregroundStyle(TSColors.primary)
                
                Text("EXTRACTED DETAILS")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(TSColors.textMain)
                    .tracking(1)
            }
            .padding(.horizontal, TSSpacing.lg)
            .padding(.top, TSSpacing.lg)
            
            // Horizontal scrolling chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TSSpacing.md) {
                    // Expense chips
                    ForEach(Array(expenses.enumerated()), id: \.element.id) { index, expense in
                        ExpenseChipView(expense: $expenses[index]) {
                            removeExpense(at: index)
                        }
                    }
                    
                    // Add new button
                    addNewChipButton
                }
                .padding(.horizontal, TSSpacing.lg)
                .padding(.bottom, TSSpacing.md)
            }
        }
        .background(
            LinearGradient(
                colors: [TSColors.backgroundLight, TSColors.backgroundLight],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
    
    private var addNewChipButton: some View {
        Button {
            addNewExpense()
        } label: {
            VStack(spacing: TSSpacing.xs) {
                Image(systemName: "plus")
                    .font(.system(size: 20))
                    .foregroundStyle(TSColors.textMuted)
                
                Text("Add")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(TSColors.textMuted)
            }
            .frame(width: 100, height: 100)
            .background(
                RoundedRectangle(cornerRadius: TSRadius.medium)
                    .strokeBorder(
                        style: StrokeStyle(lineWidth: 2, dash: [6])
                    )
                    .foregroundStyle(TSColors.textMuted.opacity(0.3))
            )
        }
    }
    
    // MARK: - Save Button Area
    
    private var saveButtonArea: some View {
        VStack {
            Spacer()
            
            Button {
                saveEntry()
            } label: {
                HStack(spacing: TSSpacing.sm) {
                    if isSaving {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    } else {
                        Image(systemName: "checkmark")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    
                    Text("Save Entry")
                        .font(.system(size: 17, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(TSColors.primary)
                .clipShape(Capsule())
                .tsPrimaryShadow()
            }
            .disabled(isSaving)
            .padding(.horizontal, TSSpacing.lg)
            .padding(.bottom, TSSpacing.lg)
        }
        .background(
            LinearGradient(
                colors: [
                    TSColors.backgroundLight.opacity(0),
                    TSColors.backgroundLight,
                    TSColors.backgroundLight
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }
    
    // MARK: - Actions
    
    private func addNewExpense() {
        let newExpense = EditableExpense(
            id: UUID(),
            label: "",
            amount: 0,
            currency: "INR",
            category: .miscellaneous,
            confidence: 1.0,
            isManuallyAdded: true
        )
        expenses.append(newExpense)
    }
    
    private func removeExpense(at index: Int) {
        guard expenses.indices.contains(index) else { return }
        expenses.remove(at: index)
    }
    
    private func saveEntry() {
        isSaving = true
        
        // Update dayLog
        dayLog.prose = prose
        
        // Trigger save callback
        onSave()
    }
}

// MARK: - Expense Chip View

struct ExpenseChipView: View {
    @Binding var expense: EditableExpense
    let onDelete: () -> Void
    
    @State private var isEditing = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: TSSpacing.xxs) {
            // Header row
            HStack {
                Text(expense.category.rawValue.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(TSColors.textMuted)
                    .tracking(0.5)
                    .lineLimit(1)
                
                Spacer()
                
                Image(systemName: expense.category.sfSymbol)
                    .font(.system(size: 16))
                    .foregroundStyle(TSColors.primary)
            }
            
            // Value
            if isEditing {
                TextField("Amount", value: $expense.amount, format: .number)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(TSColors.textMain)
                    .textFieldStyle(.plain)
                    .keyboardType(.decimalPad)
            } else {
                Text(expense.formattedAmount)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(TSColors.textMain)
                    .lineLimit(1)
            }
            
            // Label
            if isEditing {
                TextField("Label", text: $expense.label)
                    .font(.system(size: 11))
                    .foregroundStyle(TSColors.textMuted)
                    .textFieldStyle(.plain)
            } else {
                Text(expense.label.isEmpty ? "Tap to edit" : expense.label)
                    .font(.system(size: 11))
                    .foregroundStyle(TSColors.textMuted)
                    .lineLimit(1)
            }
            
            // Confidence indicator (if extracted)
            if !expense.isManuallyAdded && expense.confidence < 0.9 {
                HStack(spacing: 2) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 8))
                    Text("Review")
                        .font(.system(size: 8, weight: .medium))
                }
                .foregroundStyle(TSColors.warning)
            }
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
        .onTapGesture {
            isEditing.toggle()
        }
        .contextMenu {
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
            
            Menu("Change Category") {
                ForEach(ExpenseCategory.allCases, id: \.self) { category in
                    Button {
                        expense.category = category
                    } label: {
                        Label(category.rawValue, systemImage: category.sfSymbol)
                    }
                }
            }
        }
    }
}

// MARK: - EditableExpense Convenience Init

extension EditableExpense {
    init(from expense: Expense) {
        self.id = expense.id
        self.label = expense.label
        self.amount = expense.amount
        self.currency = expense.currency
        self.category = expense.category
        self.confidence = expense.extractionConfidence ?? 1.0
        self.isManuallyAdded = expense.isManuallyAdded
    }
    
    var formattedAmount: String {
        let symbol = Expense.symbol(for: currency)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        let formatted = formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
        return "\(symbol) \(formatted)"
    }
}

// MARK: - Preview

#Preview {
    let dayLog = DayLog(dayNumber: 1, date: Date())
    dayLog.prose = """
    The view over Lake Pichola was breathtaking. We arrived just as the sun was setting, casting a golden glow over the water. The architecture of the palace is simply stunning—every corner tells a story of royalty and history.

    We ordered the Rajasthani Thali, which was an explosion of flavors. The spices, the textures, everything was perfect.
    """
    
    return ReviewEditView(
        dayLog: dayLog,
        initialExpenses: [
            EditableExpense(
                label: "Dinner at The Leela",
                amount: 32000,
                currency: "INR",
                category: .food,
                confidence: 0.95
            ),
            EditableExpense(
                label: "Taxi to hotel",
                amount: 450,
                currency: "INR",
                category: .transportation,
                confidence: 0.88
            )
        ]
    )
}
