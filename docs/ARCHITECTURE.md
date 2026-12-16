# Architecture

A menu bar app (`LSUIElement`) in SwiftUI, with AppKit panels for everything around the notch.

## Layout

| Folder | Owns |
|---|---|
| `App` | Start-up, wiring, shared UI state (`AppModel`) |
| `Claude` | Reading sessions, deciding alerts, the alert bar, the mascot |
| `Notch` | Notch geometry, the borderless panel, hover and dismissal, menu bar items |
| `Panel` | The panel's views and its opening animation |
| `Design` | Shared metrics and controls |
| `Timer`, `Log`, `Tasks` | Domain logic, with no views |
| `Persistence`, `Settings` | JSON storage and the Settings window |

## Claude sessions

```
~/.claude*/sessions/<pid>.json
        │  every second
        ▼
SessionMonitor ──► AppModel.claudeSessions ──► panel list, menu bar count
        │
        ▼
ClaudeSessions.Watcher ──► ClaudeNotice (the alert bar)
```

- `ClaudeSessions.live` reads each profile's session files and drops those whose process has exited.
- `Watcher` compares each status with the previous one. Becoming `waiting` is an alert, classified from `waitingFor`. Becoming `idle` is an alert, classified from the transcript's last turn (`SessionAlert.swift`).
- The first read reports nothing, so launching the app raises no alerts.

## Windows

- The panel, the two menu bar items and the alert bar are separate non-activating `NotchPanel`s, so none takes focus from the app you are in.
- Liquid Glass looks inactive in a window that is not key. The panel becomes key when shown; the alert bar only reports that it is, since it must not take typing.
- The panel's shadow is cut out under its shape. A fill there would be what the glass blurs.

## Performance

The mascot is pre-rendered into frames and animated with Core Animation. A repeating SwiftUI animation redrew the view every frame and used about 10% CPU. The timer re-renders once a second only while running.

## Tests

`NotchFocusTests` covers the timer, focus log, task store, time formatting, session reading, alert classification and profile discovery. The app hosts the tests but uses a temporary data folder.
