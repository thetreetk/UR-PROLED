<p align="center"><img src="icon/ur-proled-256_v01.png" width="160" alt="UR-PROLED icon"></p>

<h1 align="center">UR-PROLED</h1>

<p align="center"><b>Adds touch to your macOS.</b></p>

<p align="center"><b>Touchscreen plugged into your Mac, but touching it does nothing?</b><br>macOS ignores most external touchscreens. UR-PROLED fixes that: install it once and your screen<br>works like a giant trackpad you can reach out and touch.</p>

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

**Yours doesn't work yet?** [Open an issue](https://github.com/thetreetk/UR-PROLED/issues) with your screen's model
and USB ID. Fixing it for one screen fixes it for everyone who has the same one.

## LG webOS touch monitors (USB-C)

LG's touch-enabled webOS smart monitors, such as the **Swing (32U889SA)**, trip up a lot of people. In our testing:

- **Touch only arrives over USB-C.** If the monitor gets video over HDMI or DisplayPort, you see the picture but touch does nothing. LG's own help screen says the same.
- **LG lists touch for Windows PCs.** On a Mac, a single USB-C cable carrying video makes the monitor's touch controller show up, but macOS ignores it. UR-PROLED fixes that part.
- **The source needs USB-C video output.** Devices without it, such as a Raspberry Pi 5, can't get touch from these monitors.

So: connect the monitor to your Mac with one USB-C cable that carries video, then install UR-PROLED.

---

[Technical notes](docs/TECHNICAL.md) · [MIT License](LICENSE)

The pinch gesture recipe follows [Touch-Up](https://github.com/shueber/Touch-Up) by Sebastian Hueber (MIT).
Not affiliated with or endorsed by Apple; Apple and related product names are trademarks of Apple Inc.
