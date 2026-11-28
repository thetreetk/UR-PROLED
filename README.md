<p align="center"><img src="icon/ur-proled-256_v01.png" width="160" alt="UR-PROLED icon"></p>

<h1 align="center">UR-PROLED</h1>

<p align="center"><b>Adds touch to your Mac.</b></p>

<p align="center"><b>Touchscreen plugged into your Mac, but touching it does nothing?</b><br>macOS ignores most external touchscreens. UR-PROLED fixes that for screens with the <b>MFTouch</b> touch controller:<br>install it once and your screen works like a multi-touch display.</p>

## Everything you already know

| Touch it like this | And it does this |
|---|---|
| Tap, drag | Click, drag |
| Slide two fingers | Smooth scrolling that coasts to a stop |
| Pinch, twist | Zoom, rotate |
| Tap with two fingers | Right-click |
| Swipe with three fingers | Mission Control, App Exposé, switch Spaces |
| Pinch or spread with four | Apps, Show Desktop |
| Tap with five fingers | Show or hide the on-screen keyboard |
| Tap with three or four fingers | Nothing yet: yours to choose |

The three- and four-finger gestures use the macOS keyboard shortcuts for Mission Control, App Exposé and Spaces.
Keep those switched on in **System Settings > Keyboard > Keyboard Shortcuts**.

The five-finger tap presses Option-Command-F5, the macOS Accessibility Shortcut. In **System Settings >
Accessibility > Shortcut**, leave only **Accessibility Keyboard** ticked so the tap shows or hides the keyboard
straight away.

## Make it yours

Want three fingers to do something else? Every gesture is one line in a short settings file, in plain words:

```
three_finger_swipe_up = ctrl+up        # Mission Control
three_finger_tap      = none           # free to use
four_finger_pinch     = open Apps      # opens an app by name
invert_scroll         = no             # yes = scroll the other way
```

Read the note, change the value, save. It works straight away, with nothing to restart.

**See the whole file:** [`config`](config) is exactly the settings file UR-PROLED creates for you, notes and all.
[Download it](https://raw.githubusercontent.com/thetreetk/UR-PROLED/main/config) to look it over, or to set it up
before you install: save it as `config` in a folder named `ur-proled` inside `~/.config`.

- **Open the file:** paste `open -e ~/.config/ur-proled/config` into Terminal, or run `ur-proled --settings` if you
  installed with Homebrew. It opens in TextEdit.
- **Write shortcuts the way you'd say them:** `ctrl+up`, `cmd+shift+4`, `f11`.
- **Other choices:** `none` switches a gesture off, `right_click` right-clicks, `open Notes` opens an app.
- **Typos are safe:** a line that doesn't make sense is skipped, and everything else keeps working.
- **AI friendly:** it's one short plain-text file, so your AI assistant can read it and make the change for you.

## Set it up in a minute

1. Connect your touch screen to your Mac. Some monitors, like the LG Smart Monitor Swing, only send touch over
   **a USB-C cable that also carries video**, not over HDMI or DisplayPort.
2. Install it with [Homebrew](https://brew.sh):

   ```sh
   brew install thetreetk/tap/ur-proled
   brew services start ur-proled
   ```

3. Switch on `ur-proled` under **System Settings > Privacy & Security** for *Accessibility* and *Input Monitoring*.
4. Restart it so the permissions take effect:

   ```sh
   brew services restart ur-proled
   ```

Now touch your screen.

<details>
<summary>Prefer not to use Homebrew?</summary>

```sh
git clone https://github.com/thetreetk/UR-PROLED.git
cd UR-PROLED
scripts/install.sh
```

Then allow it as in step 3 and restart it with `launchctl kickstart -k gui/$(id -u)/com.ur-proled.agent`.
`scripts/uninstall.sh` removes it.
</details>

## Benefits

- **Easy to make your own.** Every gesture is one plain line you can change and save.
- **Set it and forget it.** It starts at login, finds your touch screen by itself and picks up again after you unplug it.
- **Tiny, free and open.** Pure Swift, no dependencies, no drivers to install, MIT licensed.

## Works with

Touch screens with the **MFTouch** touch controller (USB ID `284B:8301`). To check yours, plug it in and open
**System Information** (hold Option and choose Apple menu > System Information), then look under **USB** for
**MFTouch**.

Tested on the **LG Smart Monitor Swing (32U889SA)** with an Apple Silicon Mac on macOS 27. Other touch controllers
aren't supported yet; the [technical notes](docs/TECHNICAL.md) show what would need to change.

Have an LG Smart Monitor Swing and touch isn't working? See [what we found](docs/LG-SWING-TOUCH.md) about which
cables and computers give you touch.

Building it needs the Swift toolchain (Xcode Command Line Tools).

---

[Technical notes](docs/TECHNICAL.md) · [MIT License](LICENSE)

The pinch gesture recipe follows [Touch-Up](https://github.com/shueber/Touch-Up) by Sebastian Hueber (MIT).
Not affiliated with or endorsed by Apple; Apple and related product names are trademarks of Apple Inc.
