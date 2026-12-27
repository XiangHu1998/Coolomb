<div align="center">

<img src="design/AppIcon.svg" width="128" alt="Coolomb icon">

# Coolomb

**A macOS menu bar app that helps you slow down battery ageing.**

[![Latest release](https://img.shields.io/github/v/release/XiangHu1998/Coolomb)](https://github.com/XiangHu1998/Coolomb/releases/latest)
![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-blue)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-required-lightgrey)

[Why it matters](#why-it-matters) · [Features](#features) · [Installation](#installation) · [Alerts](#alerts) · [Privacy](#privacy) · [Development](#development)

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

## Why it matters

Every lithium-ion battery ages, but how fast depends partly on how it is used. Published studies point to three habits that Coolomb helps you avoid:

| Habit | What studies found | How Coolomb helps |
| --- | --- | --- |
| **Running hot** | After 260 cycles, a lithium cobalt oxide cell had lost 4.2% of its maximum charge storage at 25°C, and another one 13.2% at 55°C [[1]](#references). | Shows the temperature, warns you when it is high and lists the apps using the most energy |
| **Staying highly charged** | A study of storage at 16 charge levels advises against high ones, which speed up the loss of usable lithium [[2]](#references). In another, storage at 100% had a large effect, while the charge level mattered little below 80% [[3]](#references). For an electric car driven in small cycles, charging to only 50% extended the expected battery life by 44–130%, leaving out ageing while parked [[4]](#references). At 45°C and 55°C, but not at 25°C or 35°C, cells left full for 12 to 24 hours after each charge aged faster [[5]](#references). | Sets the macOS charge limit and warns you when the battery stays above 85%, or is warm and highly charged at once |
| **Deep cycles** | In three commercial cell chemistries, capacity faded faster the deeper each cycle went [[6]](#references). | Reminds you to charge before the battery runs low |

**What this does not show.** These studies tested individual cells, often at higher temperatures than a Mac reaches, and results vary with chemistry. An 80% limit is a compromise between wear and battery life per charge: in [[2]](#references), ageing sped up once the graphite electrode was more than half full, well before the cell was. One study of small cells stored at 45°C even found that those at 75% kept less capacity than full ones [[7]](#references). None of them tested a MacBook, and nobody has measured how much Coolomb itself extends battery life.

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

`./scripts/render-screenshots.sh` draws every view with sample data, in each language, into `build/screenshots`. `./scripts/build-dmg.sh` builds the DMG.

### Releasing

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, and merge that to `main`.
2. Tag that commit with the same version, such as `v0.2.0`, and push the tag.

GitHub Actions then runs the tests and publishes the DMG. The [Homebrew tap](https://github.com/XiangHu1998/homebrew-coolomb) picks up the new release within about an hour.

## References

1. F. Leng, C. M. Tan and M. Pecht, "Effect of Temperature on the Aging rate of Li Ion Battery Operating above Room Temperature," *Scientific Reports*, 2015. [doi:10.1038/srep12967](https://doi.org/10.1038/srep12967)
2. P. Keil et al., "Calendar Aging of Lithium-Ion Batteries: I. Impact of the Graphite Anode on Capacity Fade," *Journal of The Electrochemical Society*, 2016. [doi:10.1149/2.0411609jes](https://doi.org/10.1149/2.0411609jes)
3. D. Werner, S. Paarmann and T. Wetzel, "Calendar Aging of Li-Ion Cells—Experimental Investigation and Empirical Correlation," *Batteries*, 2021. [doi:10.3390/batteries7020028](https://doi.org/10.3390/batteries7020028)
4. E. Wikner and T. Thiringer, "Extending Battery Lifetime by Avoiding High SOC," *Applied Sciences*, 2018. [doi:10.3390/app8101825](https://doi.org/10.3390/app8101825)
5. S. Saxena, "Effects of Rest Time and Temperature on Graphite/LiCoO2 Battery Degradation," PhD dissertation, University of Maryland, 2020. [hdl:1903/26511](https://drum.lib.umd.edu/handle/1903/26511). Related paper: [doi:10.1016/j.jpowsour.2020.229246](https://doi.org/10.1016/j.jpowsour.2020.229246)
6. Y. Preger et al., "Degradation of Commercial Lithium-Ion Cells as a Function of Chemistry and Cycling Conditions," *Journal of The Electrochemical Society*, 2020. [doi:10.1149/1945-7111/abae37](https://doi.org/10.1149/1945-7111/abae37)
7. W. Liu et al., "A study of the capacity fade of a LiCoO2/graphite battery during the temperature storage process at 45 °C under different SOCs," *RSC Advances*, 2024. [doi:10.1039/d3ra07938d](https://doi.org/10.1039/d3ra07938d)

## Feedback

Report a bug or suggest a feature in [Issues](https://github.com/XiangHu1998/Coolomb/issues). Please include your Mac model and macOS version.

## Credits

Created and maintained by [Xiang](https://github.com/XiangHu1998), and developed together with [Claude](https://claude.com/claude-code) by Anthropic. The icons are original.

## License

Released under the [MIT License](LICENSE).
