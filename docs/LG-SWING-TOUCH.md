# Getting touch from the LG Smart Monitor Swing: what we found

The LG Smart Monitor Swing (32U889SA) has a touch screen, but getting that touch to a computer is confusing. These
are the results of testing it with a Mac Studio, a Windows Surface Go and a Raspberry Pi 5, in plain terms.

## The short version

- **Touch only travels over USB-C.** The computer has to send its picture to the monitor through a USB-C cable
  (one that carries video). Then the same cable carries touch back.
- **HDMI and DisplayPort give you a picture, but no touch.** LG's own help screen on the monitor says this too.
- **Windows works straight away** over USB-C. No software needed.
- **A Mac gets the touch, but ignores it.** That's the part UR-PROLED fixes.
- **Some computers can't do it at all.** If the USB-C port can't send video (a Raspberry Pi 5, for example), touch
  never turns on.

## What we tested

| Computer and cable | Picture | Touch |
|---|---|---|
| Windows Surface Go, one USB-C cable | Yes | Yes, no software needed |
| Mac Studio, one USB-C cable | Yes | The monitor sends it, macOS ignores it (UR-PROLED makes it work) |
| Mac Studio, HDMI plus a separate USB cable | Yes | No |
| Raspberry Pi 5, USB cable (its USB-C port is power only) | No | No |

## Details

- **What the touch shows up as.** Over USB-C, the monitor's touch controller appears to the computer as a USB device
  named **MFTouch** (USB ID `284B:8301`). It reports up to 10 fingers at once. On a Mac you can see it in
  System Information under USB.
- **Over HDMI with a USB cable,** the computer sees the monitor's USB hub, but the MFTouch touch controller never
  appears.
- **A "Billboard Device" in the USB list** means the computer's USB-C port couldn't send video to the monitor. On
  those computers, touch won't work.
- **LG's help screen** (Mirroring PC Screen) says touch works for Windows PCs over USB-C, isn't supported over HDMI
  or DisplayPort, and with two or more monitors only works on the one set as the main display.
- **The monitor's own apps** (webOS) have their own touch and on-screen keyboard. Those don't reach the computer.

## On a Mac

1. Connect with one USB-C cable that carries video.
2. Install UR-PROLED (see the [README](../README.md)).
3. Touch now works like a multi-touch display: tap, drag, scroll, pinch, rotate, and multi-finger swipes.

For typing on the screen, the macOS Accessibility Keyboard works well. With UR-PROLED, tapping with five fingers
shows or hides it.
