<p align="center"><img src="icon/ur-proled-256_v01.png" width="160" alt="UR-PROLED icon"></p>

<h1 align="center">UR-PROLED</h1>

<p align="center">Make any USB touchscreen work like a Mac trackpad.</p>

macOS ignores external touchscreens. UR-PROLED is a small background tool that reads your screen's touch
data and turns it into the gestures you already know from a trackpad.

| Fingers | Gesture | Result |
|---|---|---|
| 1 | tap, drag | click, drag |
| 2 | slide | scroll, with coasting |
| 2 | pinch / twist | zoom / rotate |
| 2 | tap | right click |
| 3 | swipe up / down | Mission Control / App Exposé |
| 3 | swipe left / right | next / previous Space |
| 4 | pinch / spread | Apps / Show Desktop |

Written in Swift with no dependencies. MIT licensed. Not affiliated with or endorsed by Apple; Apple and related
product names are trademarks of Apple Inc.

## Tested on

- LG Smart Monitor Swing (32U889SA-W), touch controller USB ID `284B:8301`, on an Apple Silicon Mac.

This monitor only sends touch when it also gets video over USB-C. It does not send touch over HDMI or DisplayPort.
Other touchscreens should work if they use the same report layout (see [Other touchscreens](#other-touchscreens));
otherwise a small code change is needed.

## Build and run

```sh
swift build -c release
.build/release/ur-proled --dry      # print what it would do, post nothing
.build/release/ur-proled            # run it (Ctrl-C to stop)
```

macOS will ask for two permissions for the program: **Accessibility** (to post mouse and key events) and
**Input Monitoring** (to read the touch device). Turn both on in System Settings > Privacy & Security.

The three-finger and four-finger gestures use the macOS keyboard shortcuts for Mission Control, App Exposé and
Spaces. Keep those enabled in System Settings > Keyboard > Keyboard Shortcuts.

## Run at login

```sh
scripts/install.sh            # builds, installs and starts a LaunchAgent
scripts/uninstall.sh          # removes it
```

After installing, allow the installed `ur-proled` under Accessibility and Input Monitoring, then restart it:

```sh
launchctl kickstart -k gui/$(id -u)/com.ur-proled.agent
```

The log is at `~/Library/Logs/ur-proled/ur-proled.log`. Rebuilding changes the program's signature, so macOS asks
for permission again after an update. Extra arguments to `install.sh` are passed to the program, for example
`scripts/install.sh --vid 1234 --pid 5678`.

## Options

```
--vid <hex> --pid <hex>   USB ID of the touchscreen (default 284B:8301)
--xmax N --ymax N         touch coordinate range from the HID descriptor (default 19190 x 10790)
--vendor <hex>            display vendor ID of the touch monitor (default 1E6D, LG)
--display <id>            force a display instead of auto-detecting it
--gain G                  scroll speed (default 1.5)         --zoom Z   pinch speed (default 4)
--invert                  reverse scroll direction           --flip-rotate   reverse rotation
--dry   --list   --seconds N
```

UR-PROLED finds the touch monitor's screen by display vendor, including when that monitor is mirroring another
display, and reconnects on its own if the monitor is unplugged or goes to sleep.

## Other touchscreens

Find your screen's USB ID with `ioreg -p IOUSB -l | grep -iE "touch|idVendor|idProduct"` (values are decimal;
convert them to hex). UR-PROLED expects a HID multitouch device whose input report ID 2 starts with a contact
count, followed by 6-byte contacts: `id, tip, X (16-bit little-endian), Y (16-bit little-endian)`, up to 10
contacts. The X and Y maximums come from the device's HID report descriptor. If your screen differs, the decoder
in `handle()` in `Sources/ur-proled/main.swift` is the one place to change.

## How it works

The touch data is read with `IOHIDManager`. Taps and drags are posted as mouse events, and scrolling as pixel
scroll events with trackpad-style phases. Pinch and rotate are posted as undocumented gesture events (type 29);
these could change in a future macOS release. Swipes press the existing system keyboard shortcuts.

## The icon

`icon/make_icon_v06.swift` draws the icon (option A). Run `swift icon/make_icon_v06.swift icon` to regenerate it.

## Credits

The pinch gesture event recipe follows [Touch-Up](https://github.com/shueber/Touch-Up) by Sebastian Hueber (MIT).
The rotate event values were captured from a Magic Trackpad. Everything else is original.

## License

MIT, see [LICENSE](LICENSE).
