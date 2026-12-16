import SwiftUI

extension TimerPhase {
    var accent: Color { self == .rest ? .orange : .green }

    /// The mode's icon, in the menu bar and the panel.
    var symbol: String {
        switch self {
        case .idle: "timer"
        case .focus: "brain.head.profile"
        case .rest: "cup.and.saucer.fill"
        }
    }

    var label: String {
        switch self {
        case .idle: "Ready"
        case .focus: "Focus"
        case .rest: "Break"
        }
    }
}
