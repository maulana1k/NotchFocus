# NotchFocus

A macOS notch app with two jobs: a focus timer with a to-do list, and a companion for [Claude Code](https://claude.com/claude-code) that tells you when a session finishes or needs you.

> NotchFocus is an independent project. It is not made or endorsed by Anthropic.

## Features

**Claude Code companion**
- A small mascot and a count left of the notch while sessions are working.
- A frosted glass alert drops from the notch when a session changes, with its title:

  | Alert | When | Sound |
  |---|---|---|
  | Finished | A turn ends | Glass |
  | Task complete | A turn that used a task list, or met a `/goal`, ends | Hero |
  | Asking you | A question box is open, or the reply ends with `?` | Ping |
  | Needs approval | A permission prompt is open | Submarine |
  | Blocked | Another dialog is open, or an API error such as a usage limit | Basso |

- The panel lists open sessions. A working one has a moving mascot; an idle one a grey dot.
- Terminal and desktop (Code tab) sessions are both seen, across every profile (`~/.claude`, `~/.claude2`, …). No hooks or settings changes are needed. Claude Desktop's normal chat is not detected.

**Focus timer and tasks**
- A count-up timer with focus and break modes, shown right of the notch.
- Today's focus and break totals against an 8-hour day.
- A to-do list with tags, drag to reorder, and an archive of past days.

## Quick install

Needs only macOS 26 or later; no clone, no Xcode:

```bash
curl -fsSL https://raw.githubusercontent.com/maulana1k/NotchFocus/main/scripts/get.sh | sh
```

It downloads the latest release, installs it in `~/Applications`, starts it and turns on launch at login. The app is **not notarized by Apple**, and installing this way skips the Gatekeeper check a browser download would get. Read [the script](scripts/get.sh) first, or build from source.

## Build from source

Requirements:

- macOS 26 or later
- Xcode 26 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

A Mac with a notch is recommended. Without one the items sit at the top center and hover-to-open is off.

```bash
git clone https://github.com/maulana1k/NotchFocus.git
cd NotchFocus
./scripts/install.sh
```

This builds a release, copies it to `~/Applications`, starts it and turns on **Launch at login**. The app has no Dock icon.

## Uninstall

```bash
pkill -x NotchFocus; rm -rf ~/Applications/NotchFocus.app
```

To remove your tasks and focus history too: `rm -rf ~/Library/Application\ Support/NotchFocus`.

### Mascot artwork (optional, source builds only)

The mascot is Anthropic's artwork, so it is not part of this repository. Without it the app shows a sparkle. If you have the Claude Code VS Code extension, copy the file from your own installation before building, for personal use:

```bash
mkdir -p NotchFocus/Resources && cp ~/.vscode/extensions/anthropic.claude-code-*/resources/clawd.svg NotchFocus/Resources/
```

If several versions of the extension are installed, name one folder instead of using `*`.

## Use

| Action | How |
|---|---|
| Open the panel | Hover the notch, click a menu bar item, or press Option+Space |
| Close it | Move the pointer away, click outside, or press Esc |
| Keep it open | Pin it |
| Settings and Quit | Right-click a menu bar item |

The panel also opens at launch and after wake. It closes as soon as the pointer leaves it, unless it is pinned or holds a task you have typed but not added.

To preview the alerts:

```bash
for s in done goal asking approval blocked; do notifyutil -p com.notchfocus.claude-$s; sleep 6; done
```

## Release

```bash
./scripts/release.sh
gh release create v1.0.0 dist/NotchFocus.zip
```

## Privacy

Everything stays on your Mac; the app makes no network requests.

- It reads `~/.claude*/sessions/*.json` every second, and the end of a session's transcript in `projects/` when a turn finishes, to choose the alert.
- It writes only to `~/Library/Application Support/NotchFocus/` (tasks, focus log, timer state). The shortcut is kept in the app's preferences.
- It needs no system permissions.

## Limitations

- Claude Code's session files and transcripts are not a public interface. An update to Claude Code can break detection.
- Status is read once a second, so a very short turn can be missed.
- Stopping a reply yourself also counts as finished.
- A crowded menu bar can run under the items beside the notch.

## Develop

```bash
xcodegen generate
xcodebuild test -project NotchFocus.xcodeproj -scheme NotchFocus -destination 'platform=macOS'
```

The Xcode project is generated from `project.yml`; run `xcodegen generate` after adding or moving files. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the code is laid out.

Debug builds accept `NOTCHFOCUS_DEMO=1` (sample data in a temporary folder) and `NOTCHFOCUS_SNAPSHOT_DIR=<dir>` (writes an image of the panel and quits; glass and animation do not show in it).

The one dependency is [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts).

## License

[MIT](LICENSE). The license covers this code, not Anthropic's names or artwork.
