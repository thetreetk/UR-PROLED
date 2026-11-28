<p align="center"><img src="icon/ur-proled-256_v01.png" width="160" alt="UR-PROLED icon"></p>

<h1 align="center">UR-PROLED</h1>

<p align="center"><b>Adds touch to your Mac.</b></p>

<p align="center"><b>Touchscreen plugged into your Mac, but touching it does nothing?</b><br>macOS ignores most external touchscreens. UR-PROLED fixes that for the LG Smart Monitor Swing:<br>install it once and your screen works like a multi-touch display.</p>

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

## Make it yours: one easy settings file

Every swipe and tap points at a keyboard shortcut, written out in plain words in one settings file. Change any of
them to your own shortcut, or switch them off. No coding, and nothing extra running.

1. Open the settings file in TextEdit:

   ```sh
   open -e ~/.config/ur-proled/config
   ```

   Installed with Homebrew? `ur-proled --settings` does the same.
2. Change a line and save. It takes effect straight away; there's nothing to restart.

A few lines from the file:

```
three_finger_swipe_up = ctrl+up        # Mission Control
three_finger_tap      = none           # free to use
four_finger_pinch     = open Apps      # opens an app by name
invert_scroll         = no             # yes = scroll the other way
scroll_speed          = 1.5            # higher is faster
```

Every setting has a note above it explaining what it does. Shortcuts are written like `ctrl+up`, `cmd+shift+4` or
`f11`; you can also use `none`, `right_click`, or `open` followed by an app's name. If a line has a typo, UR-PROLED
skips just that line and keeps the rest.

## Set it up in a minute

1. Connect the monitor to your Mac with **one USB-C cable that carries video**. Touch does not work over HDMI or DisplayPort.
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

- **Set it and forget it.** It starts at login, finds your touch screen by itself and picks up again after you unplug it.
- **Tiny, free and open.** Pure Swift, no dependencies, no drivers to install, MIT licensed.

## Works with

Built for and tested on the **LG Smart Monitor Swing (32U889SA)** with an Apple Silicon Mac on macOS 27.
Other screens and older macOS versions are untested and not supported. If you want to adapt it yourself, the
[technical notes](docs/TECHNICAL.md) show what to change.

Building it needs the Swift toolchain (Xcode Command Line Tools).

---

[Technical notes](docs/TECHNICAL.md) · [MIT License](LICENSE)

The pinch gesture recipe follows [Touch-Up](https://github.com/shueber/Touch-Up) by Sebastian Hueber (MIT).
Not affiliated with or endorsed by Apple; Apple and related product names are trademarks of Apple Inc.
