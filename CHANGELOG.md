# Changelog

All notable changes to UR-PROLED are listed here. Versions follow [Semantic Versioning](https://semver.org).

## [1.2.1] - 2026-11-28

### Fixed
- After a three-finger swipe left or right, single taps turned into right-clicks. macOS kept the Control key
  held after the shortcut; every shortcut now releases its modifier keys afterwards.

## [1.2.0] - 2026-11-28

### Added
- Settings file at `~/.config/ur-proled/config`, created on first run with a plain-English note for every line.
  Every swipe and tap points at a keyboard shortcut you can change, set to `none`, `right_click` or `open <App>`.
  Saving the file applies it straight away.
- New gestures you can assign: three-finger tap and four-finger tap (off by default).
- Switches for scroll direction, scroll coasting, pinch zoom and rotate, and speeds for scrolling and pinching.
- `--settings` opens the settings file in TextEdit; `--config <file>` uses a different file; `--list` shows the active
  settings.

### Changed
- Default behavior is the same as 1.1.0; it now comes from the settings file instead of being fixed in the code.

## [1.1.0] - 2026-11-28

### Added
- Five-finger tap shows or hides the on-screen keyboard. It presses Option-Command-F5, the macOS Accessibility
  Shortcut; leave only **Accessibility Keyboard** ticked under System Settings > Accessibility > Shortcut.
- `--version` flag.

### Changed
- Four-finger pinch and spread no longer fire when a fifth finger is down.

## [1.0.0] - 2026-11-28

### Added
- First release for the LG Smart Monitor Swing: click and drag, scrolling with coasting, right-click, pinch, rotate,
  three-finger swipes and four-finger gestures.
- Runs at login, finds the touch monitor's screen by itself and reconnects after unplugging.

[1.2.1]: https://github.com/thetreetk/UR-PROLED/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/thetreetk/UR-PROLED/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/thetreetk/UR-PROLED/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/thetreetk/UR-PROLED/releases/tag/v1.0.0
