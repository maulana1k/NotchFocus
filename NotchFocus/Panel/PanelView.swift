import SwiftUI

struct PanelView: View {
    static let size = CGSize(width: 428, height: 440)
    static let slack: CGFloat = 30
    static let windowSize = CGSize(width: size.width + 2 * slack, height: size.height + slack)

    let model: AppModel

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 16) {
                FocusBar(model: model)
                    .padding(.bottom, 8)  // more air before the sessions
                SessionsSection(model: model)
                TasksColumn(model: model)
            }
            .padding(.top, Metrics.topBand)
            .padding(.bottom, Metrics.inset)
            .padding(.horizontal, Metrics.sidePadding)

            // Close and pin sit in the top corners, either side of the notch.
            HStack {
                FlatButton(systemImage: "xmark", label: "Close panel") { model.closePanel() }
                Spacer()
                FlatButton(systemImage: model.isPinned ? "pin.fill" : "pin",
                           label: model.isPinned ? "Unpin panel" : "Pin panel") { model.togglePin() }
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 6)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        // The panel never becomes the key window on its own (so it can't steal focus), but its
        // controls should look live from the first frame, not only after a click.
        .environment(\.appearsActive, true)
        .notchGrow(presented: model.isPanelPresented, from: model.notchSize, to: Self.size, radius: Metrics.panelRadius)
        .frame(width: Self.windowSize.width, height: Self.windowSize.height, alignment: .top)
        .onExitCommand { model.closePanel() }
    }
}
