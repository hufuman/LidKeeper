<p align="center">
  <img src="icon/AppIcon.png" width="128" height="128" alt="LidKeeper icon">
</p>

<h1 align="center">LidKeeper</h1>

<p align="center">
  <b>Close the lid. Keep it running.</b><br>
  A tiny macOS menu bar app that keeps your MacBook awake with the lid shut —<br>
  no external display needed — and puts it to sleep before it overheats.
</p>

<p align="center">
  <a href="https://dotapps.dev/en/lidkeeper/"><b>Website</b></a> ·
  <a href="https://dotapps.dev/downloads/LidKeeper-1.0.zip"><b>Download v1.0</b></a> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-only-informational" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-single%20file-orange?logo=swift" alt="Swift">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
  <a href="https://github.com/hufuman/LidKeeper/releases/latest"><img src="https://img.shields.io/github/v/release/hufuman/LidKeeper?label=release" alt="Latest release"></a>
  <a href="https://github.com/hufuman/LidKeeper/releases"><img src="https://img.shields.io/github/downloads/hufuman/LidKeeper/total?label=downloads" alt="Downloads"></a>
  <a href="https://github.com/hufuman/homebrew-tap"><img src="https://img.shields.io/badge/brew-hufuman%2Ftap%2Flidkeeper-fbb040?logo=homebrew&logoColor=white" alt="Homebrew"></a>
  <a href="https://alternativeto.net/software/lidkeeper/"><img src="https://img.shields.io/badge/AlternativeTo-LidKeeper-1e88e5" alt="AlternativeTo"></a>
  <a href="https://github.com/hufuman/LidKeeper/stargazers"><img src="https://img.shields.io/github/stars/hufuman/LidKeeper?style=flat" alt="GitHub stars"></a>
</p>

---

## Why

I built LidKeeper because I run AI agents like Claude Code on long tasks, and every time the Mac went to sleep — or I closed the lid to walk away — the agent was paused mid-task.

macOS sleeps the moment you close a MacBook's lid unless an external display, keyboard and power are attached ("clamshell mode"). Tools like `caffeinate` or Amphetamine keep the *system* awake, but closing the lid still sends it to sleep.

LidKeeper flips the `disablesleep` power setting so the Mac really keeps running with the lid shut — on battery, in a bag, with no display — and watches the chip temperature so it never cooks while doing so.

## Features

- **Stay awake, lid closed** — downloads, builds, SSH sessions and renders keep going after you close the lid.
- **Overheat protection** — checks the hottest sensor every 5 seconds and sleeps the Mac above your threshold (85 ℃ by default; 60–95 ℃ or off).
- **Live temperature** in the menu bar.
- **Lock screen / Sleep now** in one click.
- **Remembers your choice** — after an overheat or manual sleep, Stay Awake resumes on wake. Quitting restores normal sleep.
- **Launch at login** (via `SMAppService`).
- **Clean uninstall** from the menu: restores defaults, removes its permission rule and login item, moves itself to the Trash.
- Interface in English, 简体中文, 繁體中文 and 日本語 (follows the system, or pick one in Settings).

Screenshots and a comparison with Amphetamine, KeepingYouAwake and `caffeinate` are on the [website](https://dotapps.dev/en/lidkeeper/).

## Install

With [Homebrew](https://brew.sh):

```sh
brew install --cask hufuman/tap/lidkeeper
```

Or manually:

1. Download [LidKeeper-1.0.zip](https://dotapps.dev/downloads/LidKeeper-1.0.zip) (or from [Releases](https://github.com/hufuman/LidKeeper/releases)), unzip it and drag **LidKeeper.app** into **Applications**.
2. Open it. The app is ad-hoc signed (not notarized), so the first time macOS will refuse — go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Click the moon icon in the menu bar and turn on **Stay Awake**. You'll be asked for your admin password once (see below).

**Requirements:** macOS 13 Ventura or later, Apple Silicon (M1 or newer).

Like LidKeeper? Star the repo or give it a like on [AlternativeTo](https://alternativeto.net/software/lidkeeper/) — it helps others find it.

## How it works

| What | How |
| --- | --- |
| Keep awake with lid closed | `sudo pmset -a disablesleep 1` (and `0` to restore) |
| Admin rights | On first use, installs `/etc/sudoers.d/lidkeeper` allowing **only** `pmset -a disablesleep 0` and `pmset -a disablesleep 1` without a password — validated with `visudo -c` first. No other privilege, no background daemon. |
| Temperature | Reads Apple Silicon thermal sensors through IOHID (`IOHIDEventSystemClient`), no root needed; reports the hottest one. |
| Lock screen | `SACLockScreenImmediate` from `login.framework` (same as ⌃⌘Q), falling back to `pmset displaysleepnow`. |
| Sleep | `pmset sleepnow` |

If LidKeeper ever crashes while Stay Awake is on, reopen it, or run:

```bash
sudo pmset -a disablesleep 0
pmset -g | grep SleepDisabled   # 0 = normal
```

## Build from source

Requires the Xcode command line tools (`xcode-select --install`). No Xcode project, no dependencies — it's one Swift file.

```bash
git clone https://github.com/hufuman/LidKeeper.git
cd LidKeeper
./build.sh            # builds and ad-hoc signs LidKeeper.app
./build.sh --install  # also copies it to /Applications
```

```
main.swift        the whole app: temperature reader, pmset control, menu, i18n
Info.plist        bundle info (LSUIElement = menu bar only)
build.sh          swiftc + codesign
icon/             AppIcon.icns/png and the Swift script that draws them
```

## FAQ

**Is my Mac really still running with the lid closed?**
Yes. Only the built-in display turns off. Apps, network connections and SSH sessions keep going.

**Is it safe in a bag?**
That's what overheat protection is for. In a bag, 80–85 ℃ is a sensible threshold. On a desk, M-series chips can normally reach 90 ℃+ under full load.

**Intel Macs?**
Not supported in 1.0 — the temperature reader relies on Apple Silicon sensors.

## More from Dot Apps

- [Snapshots](https://github.com/hufuman/snapshots) — turn any web page or Markdown into a clean, shareable image. [Try it](https://dotapps.dev/snapshots/).
- All apps: [dotapps.dev](https://dotapps.dev)

## License

[MIT](LICENSE)
