<div align="center">

<img src="design/AppIcon.svg" width="128" alt="Coolomb icon">

# Coolomb

**A macOS menu bar app that helps you slow down battery ageing.**

[![Latest release](https://img.shields.io/github/v/release/XiangHu1998/Coolomb)](https://github.com/XiangHu1998/Coolomb/releases/latest)
![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-blue)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-required-lightgrey)

[Features](#features) · [Installation](#installation) · [Alerts](#alerts) · [Privacy](#privacy) · [Development](#development)

</div>

Heat and long hours at full charge wear a lithium-ion battery out early. Coolomb watches both, warns you while you can still do something about it, and sets the macOS charge limit from the menu bar.

<table align="center">
  <tr>
    <td valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/window-dark.png">
        <img src="docs/images/window-light.png" width="300" alt="The Coolomb window: charge limit, temperature, capacity, energy use and a temperature chart">
      </picture>
    </td>
    <td valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/alerts-dark.png">
        <img src="docs/images/alerts-light.png" width="400" alt="The alert settings, with thresholds for temperature and charge">
      </picture>
    </td>
  </tr>
</table>

<p align="center"><sub>Shown with sample data.</sub></p>

## Features

- **Temperature at a glance.** The menu bar shows the battery temperature, and whether the Mac is charging or only plugged in.
- **Charge limit in one click.** Choose 80% to 100% without opening System Settings. Before a day out, charge to full once; your limit then comes back.
- **Early warnings.** Get a notification when the battery runs hot, drains fast, stays highly charged for too long or loses health too quickly.
- **Energy use.** See the five apps and processes that use the most energy, and quit the ones you don't need.
- **Battery facts.** Capacity in mAh now and when new, maximum capacity, power and cycle count.
- **History.** Charts of temperature, charge and health, and a weekly report of what wore the battery most.
- **Your language.** English, Simplified Chinese, Traditional Chinese and Spanish, following the system language. Other languages fall back to English.

## Requirements

| | |
| --- | --- |
| Mac | Apple silicon |
| macOS | 14 or later |
| Charge limit control | macOS 26.4 or later |

## Installation

### Homebrew

```bash
brew tap xianghu1998/coolomb https://github.com/XiangHu1998/Coolomb
brew install --cask xianghu1998/coolomb/coolomb
```

To remove the app, run `brew uninstall --cask coolomb`. Add `--zap` to delete its settings and history as well.

### DMG

Download the DMG from the [latest release](https://github.com/XiangHu1998/Coolomb/releases/latest), open it and drag Coolomb to Applications.

### First launch

Coolomb is not notarized by Apple yet, so macOS blocks it the first time, whichever way you install it:

1. Open Coolomb once and dismiss the warning.
2. Go to **System Settings > Privacy & Security** and choose **Open Anyway**.

Apple explains this step in [Safely open apps on your Mac](https://support.apple.com/en-us/102445). When Coolomb asks to send notifications, allow it, or you won't receive any alerts.

## Alerts

| Alert | Default |
| --- | --- |
| Warm | 35°C or more for 5 minutes |
| Heat | 40°C or more for 1 minute |
| Warm and highly charged | 30°C or more while above 82%, for 30 minutes |
| Fast drain | 25% an hour or more, measured over 15 minutes |
| Low charge | 30% while on battery |
| High charge | Above 85% while plugged in, for 4 hours |
| Unplug | Charging reaches 80%. Off by default |
| Fast ageing | 2 points of health lost in 30 days, or 5 points below what the cycle count suggests |

To change the thresholds, choose **Settings…** in the Coolomb window. The fast ageing alert has no setting and needs at least 7 days of records.

## Limitations

- **Charge limit.** Apple offers no public interface for it, so Coolomb uses a private one that a macOS update could break. If that happens, Coolomb links to Battery settings instead.
- **Energy figures.** They cover the CPU, not graphics or the screen, and leave out processes that macOS keeps private.
- **Health comparison.** It is a rough guide that assumes 80% capacity after 1,000 cycles.

## Privacy

Coolomb makes no network connections. Your battery history stays on your Mac, in `~/Library/Application Support/Coolomb`.

## Development

Building needs Xcode.

```bash
swift test                 # run the tests
./scripts/build-app.sh     # build build/Coolomb.app
open build/Coolomb.app
```

| Path | Contents |
| --- | --- |
| `Sources/CoolombCore` | Alert rules, history and health calculations, with no system dependencies |
| `Sources/CoolombSystem` | Battery, energy and charge limit access, and the history file |
| `Sources/PowerUIBridge` | Objective-C bridge to the private charge limit interface |
| `Sources/Coolomb` | The SwiftUI app |
| `Resources`, `design` | Translations, symbols and the app icon |
| `Casks` | The Homebrew cask |

`./scripts/render-screenshots.sh` draws every view with sample data, in each language, into `build/screenshots`. `./scripts/build-dmg.sh` builds the DMG.

### Releasing

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, and merge that to `main`.
2. Tag that commit with the same version, such as `v0.2.0`, and push the tag.

GitHub Actions then runs the tests, publishes the DMG and updates the Homebrew cask.

## Feedback

Report a bug or suggest a feature in [Issues](https://github.com/XiangHu1998/Coolomb/issues). Please include your Mac model and macOS version.

## Credits

Created and maintained by [Xiang](https://github.com/XiangHu1998), and developed together with [Claude](https://claude.com/claude-code) by Anthropic. The icons are original.

## License

Released under the [MIT License](LICENSE).
