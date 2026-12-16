<h1 align="center">NotchFocus</h1>

<p align="center">
  <strong>Your MacBook's notch, as a focus timer and a Claude Code companion.</strong><br>
  Know when a session finishes or needs you, without watching the terminal.
</p>

<p align="center">
  <a href="https://github.com/maulana1k/NotchFocus/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/maulana1k/NotchFocus?style=flat-square&color=7c3aed"></a>
  <img alt="macOS 26+" src="https://img.shields.io/badge/macOS-26%2B-000000?style=flat-square&logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-22c55e?style=flat-square"></a>
</p>

## Install

Paste this into Terminal. It needs macOS 26 or later, and nothing else: no clone, no Xcode.

```bash
curl -fsSL https://raw.githubusercontent.com/maulana1k/NotchFocus/main/scripts/get.sh | sh
```

Then **hover your notch**. The app also starts by itself at every login. It has no Dock icon; right-click the timer beside the notch for Settings and Quit.

<details>
<summary>What the script does, and a note on security</summary>

It downloads the [latest release](https://github.com/maulana1k/NotchFocus/releases/latest), installs it in `~/Applications` (no admin account needed), starts it and turns on launch at login.

The app is **not notarized by Apple**, and installing this way skips the Gatekeeper check a browser download would get. Read [the script](scripts/get.sh) first, or [build from source](#build-from-source).

</details>

<p align="center">
  <img src="docs/images/hero.png" alt="The NotchFocus panel growing out of the notch: a timer, Claude Code sessions and a to-do list" width="720">
</p>

<p align="center">
  <a href="#claude-code-companion">Claude Code</a> ·
  <a href="#focus-timer-and-tasks">Focus</a> ·
  <a href="#using-it">Using it</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#build-from-source">Build</a> ·
  <a href="docs/ARCHITECTURE.md">Architecture</a>
</p>

## Claude Code companion

Beside the notch: how many sessions are working on the left, your timer on the right.

<p align="center">
  <img src="docs/images/bar.png" alt="Session count left of the notch and focus timer right of it" width="500">
</p>

When a session changes, a frosted glass alert drops from the notch with its title.

<p align="center">
  <img src="docs/images/alerts.png" alt="The five alerts: Finished, Task complete, Asking you, Needs approval, Blocked" width="400">
</p>

| Alert | When | Sound |
|---|---|---|
| **Finished** | A turn ends | Glass |
| **Task complete** | A turn that used a task list, or met a `/goal`, ends | Hero |
| **Asking you** | A question box is open, or the reply ends with `?` | Ping |
| **Needs approval** | A permission prompt is open | Submarine |
| **Blocked** | Another dialog is open, or an API error such as a usage limit | Basso |

- **No setup.** No hooks and no settings changes.
- **Terminal and desktop.** Claude Code in any terminal and in the Claude desktop app's Code tab. The desktop app's normal chat is not detected.
- **Every profile.** `~/.claude`, `~/.claude2` and any other `~/.claude*`.

## Focus timer and tasks

- A count-up timer with **focus** and **break** modes, always visible beside the notch.
- Today's focus and break time against an **8-hour day**.
- A to-do list with **tags**, drag to reorder, and an archive of past days.
- Sleep pauses the timer, and the daily totals restart at midnight.

## Using it

| To | Do this |
|---|---|
| Open the panel | Hover the notch, click a menu bar item, or press <kbd>⌥</kbd> <kbd>Space</kbd> |
| Close it | Move the pointer away, click outside, or press <kbd>Esc</kbd> |
| Keep it open | Pin it |
| Open Settings or quit | Right-click a menu bar item |

A Mac with a notch is recommended. Without one, the items sit at the top center and hover-to-open is off.

To preview every alert:

```bash
for s in done goal asking approval blocked; do notifyutil -p com.notchfocus.claude-$s; sleep 6; done
```

## Privacy

**Everything stays on your Mac. The app makes no network requests and needs no system permissions.**

- It reads `~/.claude*/sessions/*.json` every second, and the end of a session's transcript when a turn finishes, to choose the alert.
- It writes only to `~/Library/Application Support/NotchFocus/`. The keyboard shortcut is kept in the app's preferences.

## Limitations

- Claude Code's session files and transcripts are not a public interface. A Claude Code update can break detection.
- Status is read once a second, so a very short turn can be missed.
- Stopping a reply yourself also counts as finished.
- A crowded menu bar can run under the items beside the notch.

## Uninstall

```bash
pkill -x NotchFocus; rm -rf ~/Applications/NotchFocus.app
```

To remove your tasks and focus history too: `rm -rf ~/Library/Application\ Support/NotchFocus`.

## Build from source

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
git clone https://github.com/maulana1k/NotchFocus.git
cd NotchFocus
./scripts/install.sh
```

The Xcode project is generated from `project.yml`; run `xcodegen generate` after adding or moving files.

```bash
xcodebuild test -project NotchFocus.xcodeproj -scheme NotchFocus -destination 'platform=macOS'
```

Debug builds accept `NOTCHFOCUS_DEMO=1` (sample data) and `NOTCHFOCUS_SNAPSHOT_DIR=<dir>` (writes an image of the panel and quits). The one dependency is [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts). Code layout is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

<details>
<summary>Optional: the Claude Code mascot</summary>

The mascot is Anthropic's artwork, so it is not part of this repository; the app shows a sparkle instead. If you have the Claude Code VS Code extension, you can copy the file from your own installation before building, for personal use:

```bash
mkdir -p NotchFocus/Resources && cp ~/.vscode/extensions/anthropic.claude-code-*/resources/clawd.svg NotchFocus/Resources/
```

If several versions of the extension are installed, name one folder instead of using `*`.

</details>

<details>
<summary>Publishing a release (maintainers)</summary>

```bash
./scripts/release.sh
gh release create vX.Y.Z dist/NotchFocus.zip
```

</details>

## License

[MIT](LICENSE). The license covers this code, not Anthropic's names or artwork.

NotchFocus is an independent project. It is not made or endorsed by Anthropic.
