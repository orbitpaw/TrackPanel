# TrackPanel

[Français](README.md) · **English**

TrackPanel turns your MacBook trackpad into a control panel. Hold **Fn** and the trackpad becomes a numeric keypad, a calculator, or a shortcuts page with brightness and volume. Release it and you get your normal trackpad back.

<!-- Screenshot or GIF to add: put the file in docs/ and uncomment the next line.
![TrackPanel in action](docs/demo.gif)
-->
*Screenshot coming soon.*

## Features

- **Brightness and volume:** slide a finger up or down. Tap the volume column to mute.
- **Protection below 5% brightness:** you have to keep pulling to go any lower.
- **Numeric keypad** covering the whole trackpad, that types into the active app. ⌫ repeats while held.
- **Calculator** with a live result.
- **9 shortcuts** of your choice: open an app, take a screenshot, lock the Mac, Mission Control.
- **Keeps your text visible**: the panel moves if it covers the spot where you are typing.
- **Haptic feedback**, plus adjustable color, size, position and Liquid Glass style.
- **Mouse mode:** click the panel with the pointer instead.

## Requirements

- An **Apple Silicon** MacBook with a Force Touch trackpad. Intel Macs are not supported.
- macOS 14 or later. Liquid Glass needs macOS 26.
- The app has only been tried on a MacBook Air running macOS 27. Reports from other models are welcome.

## Installation

### Prebuilt app

1. Download `TrackPanel.zip` from the [Releases](../../releases) page, once a version is published there.
2. Open the zip file and drag **TrackPanel** to your **Applications** folder.
3. Open the app. macOS shows a warning because it is not signed by a developer registered with Apple:
   - **macOS 14:** right-click the app → **Open**, then confirm with **Open**.
   - **macOS 15 and later:** right-clicking is no longer enough. Dismiss the warning, go to **System Settings → Privacy & Security**, scroll down to **Security** and click **Open Anyway**.

Only bypass this warning for apps whose origin you know. If in doubt, build it yourself.

### From source

Requires Xcode 26 or later.

```sh
git clone https://github.com/orbitpaw/TrackPanel.git
cd TrackPanel
./installer.sh
```

The script builds the app, copies it to Applications and launches it.

<details>
<summary>Keep the permission between builds</summary>

Without a certificate, macOS treats every build as a new app. To avoid that, create a local certificate:

1. Open **Keychain Access**, then **Keychain Access → Certificate Assistant → Create a Certificate**.
2. Name: `TrackPanel Local`. Identity type: **Self-Signed Root**. Certificate type: **Code Signing**.
3. Run `./installer.sh` again.

The certificate stays on your Mac. Do not share it.
</details>

## Accessibility permission

TrackPanel needs it to detect the Fn key, block the mouse while the panel is open, and type digits.

1. On first launch, click **Ouvrir les Réglages** (Open Settings).
2. In **System Settings → Privacy & Security → Accessibility**, turn on **TrackPanel**.
3. The app starts on its own. Its menu bar icon is no longer dimmed.

**After an update**, macOS may ignore the previous permission even though the switch looks on. If so, remove TrackPanel from the list with **−**, then add it again with **+**. If the list does not show it, quit System Settings with Cmd + Q and reopen it.

**Privacy:** this permission technically allows an app to see keystrokes. TrackPanel only uses it to recognize the activation key, Escape and keyboard shortcuts. It also asks macOS for the position of the text cursor, never the text itself, so it does not cover it. Nothing is recorded or sent, and the app contains no networking code.

## Usage

| Gesture | Effect |
|---|---|
| Hold **Fn** | Opens the panel |
| Double-press **Fn** | Keeps the panel open; **Fn** or **Escape** closes it |
| Tap a key | Types the character |
| Swipe with **two fingers** | Switches page: keypad, calculator, shortcuts |
| Shortcuts page: slide in the left columns | Adjusts brightness or volume |
| Shortcuts page: tap the volume column | Mutes or unmutes |

The whole trackpad maps to the panel shown on screen. Everything is configured from the menu bar icon → **Réglages…** (Settings).

## Known limitations

- The app uses **private Apple frameworks** (MultitouchSupport, DisplayServices, login). A macOS update may break a feature, and the app cannot be published on the App Store.
- Three- and four-finger system gestures, such as Mission Control, may still trigger. A two-finger swipe from the right edge may open Notification Center.
- When Fn is the activation key, a short press on 🌐 no longer opens the emoji picker or switches the input language. Choose **Option droite** (right Option) if you need it.
- Some apps do not report where the text cursor is. The panel then stays in its usual place.
- Only the built-in trackpad is read, not the Magic Trackpad.
- Some audio outputs, such as HDMI, have no adjustable volume.
- The locked panel closes in password fields, where macOS hides the keyboard.
- The interface is only available in French for now.

## Development

```sh
xcodebuild test -project TrackPanel.xcodeproj -scheme TrackPanel -destination 'platform=macOS,arch=arm64'
```

The tests simulate fingers and do not need the Accessibility permission. **The pointer freezes at times** during the few seconds `TestsEntrees` runs; this is expected.

Code and comments are in French. The main folders are `Trackpad` (finger input, haptics), `Zones` (layout and gestures), `Curseurs` (sliders), `Clavier` (activation key, mouse blocking, typing), `Overlay` (on-screen panel) and `App` (startup, menu bar, permission).

## Uninstalling

Untick **Lancer au démarrage du Mac** (launch at login) in the menu, quit the app, then move it to the Trash. Also remove it from the Accessibility list.

## About

Designed and tested by orbitpaw, with code written with the help of Claude (AI). Feedback and code reviews are welcome.

## License

[MIT](LICENSE). Independent project, not affiliated with Apple.
