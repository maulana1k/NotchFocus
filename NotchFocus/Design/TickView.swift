import SwiftUI

/// Re-renders every second while `isActive`; static otherwise, so an idle or
/// paused timer costs nothing.
struct TickView<Content: View>: View {
    let isActive: Bool
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        if isActive {
            TimelineView(.periodic(from: .now, by: 1)) { context in content(context.date) }
        } else {
            content(Date())
        }
    }
}
