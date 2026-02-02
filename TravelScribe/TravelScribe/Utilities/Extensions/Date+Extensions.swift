import Foundation

// MARK: - Date Extensions

extension Date {
    
    /// Returns the start of the day for this date
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }
    
    /// Returns the end of the day for this date
    var endOfDay: Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return Calendar.current.date(byAdding: components, to: startOfDay) ?? self
    }
    
    /// Returns a formatted string for display in the app
    var displayFormat: String {
        formatted(date: .abbreviated, time: .omitted)
    }
    
    /// Returns a relative description (Today, Yesterday, etc.)
    var relativeDescription: String {
        let calendar = Calendar.current
        
        if calendar.isDateInToday(self) {
            return "Today"
        } else if calendar.isDateInYesterday(self) {
            return "Yesterday"
        } else if calendar.isDateInTomorrow(self) {
            return "Tomorrow"
        } else {
            return displayFormat
        }
    }
    
    /// Returns the number of days between this date and another date
    func days(from date: Date) -> Int {
        Calendar.current.dateComponents([.day], from: date.startOfDay, to: self.startOfDay).day ?? 0
    }
    
    /// Returns true if this date is in the same day as another date
    func isSameDay(as date: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: date)
    }
    
    /// Returns a date with time set to a specific hour
    func at(hour: Int, minute: Int = 0) -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: self)
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components) ?? self
    }
}

// MARK: - TimeInterval Extensions

extension TimeInterval {
    
    /// Formats the time interval as MM:SS
    var formattedDuration: String {
        let minutes = Int(self) / 60
        let seconds = Int(self) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    /// Formats the time interval as HH:MM:SS if over an hour
    var formattedDurationLong: String {
        let hours = Int(self) / 3600
        let minutes = (Int(self) % 3600) / 60
        let seconds = Int(self) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - String Extensions

extension String {
    
    /// Returns the string with leading and trailing whitespace removed
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Returns true if the string is empty or contains only whitespace
    var isBlank: Bool {
        trimmed.isEmpty
    }
    
    /// Returns the string truncated to a maximum length with ellipsis
    func truncated(to maxLength: Int, trailing: String = "…") -> String {
        if count <= maxLength {
            return self
        }
        return String(prefix(maxLength - trailing.count)) + trailing
    }
}

// MARK: - Decimal Extensions

extension Decimal {
    
    /// Formats the decimal as currency with the given currency code
    func formatted(currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.string(from: self as NSDecimalNumber) ?? "\(currencyCode) \(self)"
    }
    
    /// Rounds the decimal to a specified number of decimal places
    func rounded(to places: Int) -> Decimal {
        var result = Decimal()
        var copy = self
        NSDecimalRound(&result, &copy, places, .plain)
        return result
    }
}

// MARK: - Array Extensions

extension Array {
    
    /// Safely accesses the element at the specified index
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Data Extensions

extension Data {
    
    /// Returns the size of the data in a human-readable format
    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(count))
    }
}
