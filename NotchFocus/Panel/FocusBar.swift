import SwiftUI

/// The mode, time and three timer actions, with today's totals on a full row below.
struct FocusBar: View {
    let model: AppModel

    var body: some View {
        let engine = model.engine
        TickView(isActive: engine.isRunning) { now in
            let elapsed = engine.elapsed(at: now)
            let today = model.log.totals(on: now, live: engine.live(at: now))
            let _ = model.dayStamp
            VStack(spacing: 18) {
                HStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: engine.phase.symbol)
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(engine.phase == .idle ? Color.secondary : engine.phase.accent)
                            .frame(width: 36)
                        let time = TimeFormat.clockParts(elapsed)
                        Text("\(time.main)\(Text(time.small).font(.system(size: 24, weight: .medium)))")
                            .font(.system(size: 46, weight: .medium))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)  // ten hours and more
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(engine.phase.label), \(TimeFormat.spoken(elapsed))")
                    Spacer()
                    HStack(spacing: 8) {
                        GlassButton(systemImage: engine.isRunning ? "pause.fill" : "play.fill",
                                    label: engine.isRunning ? "Pause" : engine.phase == .idle ? "Start focus" : "Resume",
                                    fill: engine.phase.accent) {
                            model.engine.togglePlayPause()
                        }
                        GlassButton(systemImage: engine.phase == .rest ? "forward.fill" : "cup.and.saucer",
                                    label: engine.phase == .rest ? "Resume focus" : "Start break") {
                            if engine.phase == .rest { model.engine.resumeFocus() } else { model.engine.startBreak() }
                        }
                        GlassButton(systemImage: "arrow.counterclockwise", label: "Reset") { model.engine.reset() }
                    }
                }
                // Today's focus against break: a total at each end of one bar.
                HStack(spacing: 10) {
                    total(TimerPhase.focus, today.focus, help: "Focus today")
                    DayBar(focus: today.focus, rest: today.rest)
                    total(TimerPhase.rest, today.rest, help: "Break today")
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
        }
    }

    private func total(_ phase: TimerPhase, _ time: TimeInterval, help: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: phase.symbol)
            Text(TimeFormat.duration(time)).monospacedDigit().fixedSize()
        }
        .help(help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(help): \(TimeFormat.spokenDuration(time))")
    }
}

/// The timer's buttons, in Liquid Glass.
private struct GlassButton: View {
    let systemImage: String
    let label: String
    /// A solid colour under the glass rim; glass tint alone turns grey in a window that isn't key.
    var fill: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(fill == nil ? Color.primary : .black)
                .frame(width: 46, height: 46)
                .background(fill ?? .clear, in: .circle)
                // Inside the label, so a press shrinks the whole button and not just its icon.
                .glassEffect(.regular.tint(.white.opacity(0.12)), in: .circle)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Today's focus (green) and break (orange) along an 8-hour working day; the grey rest
/// is what is left of it. A longer day fills the bar.
private struct DayBar: View {
    private static let workingDay: TimeInterval = 8 * 3600

    let focus: TimeInterval
    let rest: TimeInterval

    var body: some View {
        GeometryReader { space in
            let full = max(Self.workingDay, focus + rest)
            HStack(spacing: 0) {
                TimerPhase.focus.accent.frame(width: space.size.width * focus / full)
                TimerPhase.rest.accent.frame(width: space.size.width * rest / full)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.white.opacity(0.12))
            .clipShape(Capsule())
        }
        .frame(height: 3)
        .help("Today against an 8-hour day")
        .accessibilityHidden(true)
    }
}
