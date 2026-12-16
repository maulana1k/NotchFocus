import Foundation

enum TimeFormat {
    /// `mm:ss`, or `h:mm:ss` from one hour.
    static func clock(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let hours = total / 3600, minutes = total / 60 % 60, seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }

    /// The clock in two parts, for the panel's big timer: from one hour the seconds are set
    /// smaller, so the time keeps its size beside the buttons.
    static func clockParts(_ interval: TimeInterval) -> (main: String, small: String) {
        let text = clock(interval)
        return interval >= 3600 ? (String(text.dropLast(3)), String(text.suffix(3))) : (text, "")
    }

    /// `3h 12m`, or `42m` under an hour.
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int(interval) / 60)
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    static func spokenDuration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int(interval) / 60)
        let h = "\(minutes / 60) hour\(minutes / 60 == 1 ? "" : "s")"
        let m = "\(minutes % 60) minute\(minutes % 60 == 1 ? "" : "s")"
        return minutes >= 60 ? "\(h) \(m)" : m
    }

    static func spoken(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let seconds = total % 60
        let s = "\(seconds) second\(seconds == 1 ? "" : "s")"
        return total >= 60 ? "\(spokenDuration(interval)) \(s)" : s
    }
}
