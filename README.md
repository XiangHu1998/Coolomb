# Coolomb

A macOS menu bar app that helps you slow down battery ageing.

- Shows the battery temperature in the menu bar, with a bolt while charging and a plug when plugged in without charging; charge, capacity in mAh, power and cycle count one click away
- Changes the charge limit built into macOS, without opening System Settings
- Warns you when the battery runs hot, drains fast or loses health too quickly
- Reminds you when the charge is low, or when it has stayed high on the charger for hours
- Lists the five apps and processes that use the most energy, in mWh per hour, first in the window when the battery is hot, and quits them with one click. The figures cover the CPU, not graphics or the screen, and leave out processes macOS keeps private
- Charges to full once before a day out, then brings your limit back
- Sums up each week: how long the battery was warm or highly charged, and which mattered more
- Charts temperature, charge and health. Everything stays on your Mac

Coolomb follows your system language: English, Simplified Chinese, Traditional Chinese or Spanish. Any other language falls back to English.

## Requirements

A Mac with Apple silicon and macOS 14 or later. Building needs Xcode. The charge limit needs macOS 26.4 or later. Apple offers no public interface for it, so Coolomb uses a private one that a macOS update could break; it then links to Battery settings instead.

## Build

```bash
swift test
./scripts/build-app.sh
open build/Coolomb.app
```

`./scripts/render-screenshots.sh` draws every view with made-up data, in each language, into `build/screenshots`.

The icons are original. The menu bar battery is drawn in `BatteryIcon.swift`; the symbols in the windows are SVG files in `Resources/Glyphs`; `Resources/AppIcon.icns` is rendered from `design/AppIcon.svg`.

## Default alerts

| Alert | When |
| --- | --- |
| Warm | 35°C for 5 minutes |
| Overheating | 40°C for 1 minute |
| Fast drain | 25% an hour or more, measured over 15 minutes |
| Low charge | 30% while on battery |
| Highly charged for too long | Above 85% while plugged in, for 4 hours |
| Warm and highly charged | 30°C while above 82%, for 30 minutes |
| Fast ageing | 2 points lost in 30 days, or 5 points below what the cycle count suggests |

You can change the temperature, drain, low charge and high charge alerts under Settings in the menu, and turn off the combined one. The health comparison is a rough guide that assumes 80% after 1,000 cycles. The ageing alert needs at least 7 days of records.
