<p align="center"><img src="docs/icon.png" width="128" alt=""></p>
<h1 align="center">Lid Shortcuts</h1>
<p align="center">Tilt your MacBook's screen partway down to hide it, mute the mic and pause your music.<br>Raise it, and everything comes back.</p>
<p align="center"><a href="https://github.com/anaselfadili/lid-shortcuts/releases/latest/download/Lid-Shortcuts.zip"><b>Download for Mac</b></a></p>

![The Lid Shortcuts panel, ready on the left and tilted down on the right](docs/panel.png)

## What it does

When you tilt the screen below an angle you choose, Lid Shortcuts:

- **blacks out the screen**, including external displays
- **mutes the microphone** for every app
- **pauses music and video**

Raise the screen to undo all three. Music only starts again if the tilt is what paused it. You can turn each action on or off from the laptop icon in the menu bar.

> [!IMPORTANT]
> The black screen is **not a lock**. Anyone can raise the lid, click or press Esc to see your screen. To lock your Mac, press <kbd>⌃</kbd><kbd>⌘</kbd><kbd>Q</kbd>.

## Install

1. [Download Lid-Shortcuts.zip](https://github.com/anaselfadili/lid-shortcuts/releases/latest/download/Lid-Shortcuts.zip) and open it.
2. Move **Lid Shortcuts** to your Applications folder.
3. Open it. macOS will block it the first time, because the app isn't notarized by Apple. That needs a paid developer account.
4. Go to **System Settings → Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to Lid Shortcuts. Confirm with your password or Touch ID.

You only do this once per version. Apple describes the same steps [here](https://support.apple.com/102445).

Don't want to run a download that Apple hasn't checked? [Build it yourself](#build-it-yourself). Every release is also built by GitHub from the code in this repository, and you can read [how](.github/workflows/build.yml).

## Will it work on my Mac?

You need **macOS 14.2 or newer** and a MacBook with a lid angle sensor. Desktop Macs don't have one.

| Mac | Lid sensor |
|---|---|
| MacBook Pro with M4 Pro | Works. This is where the app is developed. |
| Other MacBooks with M2 or newer | Should work. A few reports say M2 doesn't. |
| MacBooks with M1 | Reported not to work. |
| Intel MacBooks | The 16-inch MacBook Pro from 2019 was the first with this sensor. Not tested. |

The app tells you if it can't find the sensor. If you try it on a Mac that isn't confirmed here, please [open an issue](https://github.com/anaselfadili/lid-shortcuts/issues) and say how it went.

## Good to know

- **Closing the laptop fully** undoes everything, so the app stays out of the way when you use your Mac closed with an external display.
- **If the app crashes** while the mic is muted, it unmutes the mic the next time it opens.
- **Can't see the menu bar icon?** The notch may be hiding it. Open the app again and its panel appears as a window.
- **A macOS update could break it.** Apple has no public way to read the lid angle or pause other apps, so this uses private parts of macOS. For the same reason it can't be in the App Store.
- **Private by design.** It doesn't use the internet, record sound or collect anything.

## Build it yourself

You need Xcode 26 or newer.

```bash
git clone https://github.com/anaselfadili/lid-shortcuts.git
cd lid-shortcuts
./build.sh
open "Lid Shortcuts.app"
```

`./test.sh` checks the tilt logic. It needs no special hardware.

| File | What's in it |
|---|---|
| [`LidLogic.swift`](Sources/LidLogic.swift) | Turns lid angles into "tilted" and "raised" |
| [`Hardware.c`](Sources/Hardware.c) | Reads the lid sensor, mutes the mic, sends pause and play |
| [`Actions.swift`](Sources/Actions.swift) | The three actions, and how each one is undone |
| [`Controller.swift`](Sources/Controller.swift) | Connects the lid to the actions |

To publish a new version, change [`VERSION`](VERSION), then push a matching tag such as `v1.2.0`.

## License

[MIT](LICENSE)
