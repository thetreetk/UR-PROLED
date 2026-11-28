<p align="center"><img src="icon/ur-proled-256_v01.png" width="160" alt="UR-PROLED icon"></p>

<h1 align="center">UR-PROLED</h1>

<p align="center"><b>Adds touch to your touchscreen.</b></p>

<p align="center">Your Mac doesn't know your touchscreen can feel a finger. UR-PROLED teaches it, and the screen<br>behaves like a giant trackpad you can reach out and touch.</p>

## Everything you already know

| Touch it like this | And it does this |
|---|---|
| Tap, drag | Click, drag |
| Slide two fingers | Smooth scrolling that coasts to a stop |
| Pinch, twist | Zoom, rotate |
| Tap with two fingers | Right-click |
| Swipe with three fingers | Mission Control, App Exposé, switch Spaces |
| Pinch or spread with four | Apps, Show Desktop |

## Set it up in a minute

```sh
git clone https://github.com/thetreetk/UR-PROLED.git
cd UR-PROLED
scripts/install.sh
```

Then switch on UR-PROLED under **System Settings > Privacy & Security** for *Accessibility* and *Input Monitoring*,
and touch your screen. That's it.

## Why you'll like it

- **It feels native.** Coasting scroll, pinch and rotate, and the swipes you already use.
- **Set it and forget it.** It starts at login, finds your touch screen by itself and picks up again after you unplug it.
- **Tiny, free and open.** Pure Swift, no dependencies, no drivers to install, MIT licensed.

## Works with

Built and tested on the **LG Smart Monitor Swing**. Other USB HID touchscreens often work too; the
[technical notes](docs/TECHNICAL.md) explain how to point UR-PROLED at yours.

Requires macOS 13 or later and the Swift toolchain (Xcode Command Line Tools).

---

[Technical notes](docs/TECHNICAL.md) · [MIT License](LICENSE)

The pinch gesture recipe follows [Touch-Up](https://github.com/shueber/Touch-Up) by Sebastian Hueber (MIT).
Not affiliated with or endorsed by Apple; Apple and related product names are trademarks of Apple Inc.
