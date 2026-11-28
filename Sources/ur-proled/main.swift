import Foundation
import IOKit.hid
import ApplicationServices

// UR-PROLED: adds touch to macOS for USB HID multitouch screens.
//
//   1 finger   click, drag          2 fingers  scroll (with coasting), pinch zoom, rotate
//   2-finger tap   right click      3 fingers  swipe: Mission Control, App Expose, Spaces
//   4 fingers  pinch: Apps, spread: Show Desktop
//   5-finger tap   show or hide the Accessibility Keyboard (Option-Command-F5)
//
// Every swipe and tap points at a keyboard shortcut in a plain settings file (~/.config/ur-proled/config,
// or $XDG_CONFIG_HOME/ur-proled/config). Saving the file applies it right away. `ur-proled --settings` opens it.
//
// Pinch and rotate are posted as undocumented gesture events (type 29). The pinch field recipe follows
// Touch-Up (https://github.com/shueber/Touch-Up, MIT).
//
// Usage: ur-proled [--version] [--settings] [--config <file>] [--list] [--dry] [--seconds N] [--display <id>] [--vendor <hex>]
//                       [--vid <hex>] [--pid <hex>] [--xmax N] [--ymax N]
//                       [--gain G] [--zoom Z] [--invert] [--flip-rotate]
//   --vid/--pid      USB ID of the touchscreen (default 284B:8301, LG Smart Monitor Swing 32U889SA)
//   --xmax/--ymax    logical X/Y range from the device's HID descriptor (default 19190 x 10790)
//   --vendor         display vendor ID (hex) of the touch monitor, used to find its screen (default 1E6D, LG)
//   --display        force a display ID instead of auto-detecting
//   --dry            print what would be posted, post nothing

let args = Array(CommandLine.arguments.dropFirst())
setvbuf(stdout, nil, _IOLBF, 0)
let VERSION = "1.2.1"
if args.contains("--version") { print("ur-proled \(VERSION)"); exit(0) }
func opt(_ n: String) -> String? { if let i = args.firstIndex(of: n), i + 1 < args.count { return args[i + 1] }; return nil }
func hexOpt(_ n: String) -> Int? { opt(n).flatMap { Int($0.replacingOccurrences(of: "0x", with: ""), radix: 16) } }
let VID = hexOpt("--vid") ?? 0x284B, PID = hexOpt("--pid") ?? 0x8301
let LG_VENDOR = UInt32(hexOpt("--vendor") ?? 0x1E6D)
let XMAX = Double(opt("--xmax") ?? "") ?? 19190.0, YMAX = Double(opt("--ymax") ?? "") ?? 10790.0
let dry = args.contains("--dry")
let seconds = Double(opt("--seconds") ?? "") ?? 0

// MARK: - Settings file: each gesture points at a shortcut, the motions have switches.

enum Action: Equatable { case none, rightClick, open(String), keys(CGKeyCode, CGEventFlags, String) }

let keyCodes: [String: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14,
    "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26, "-": 27,
    "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41,
    "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "`": 50,
    "return": 36, "enter": 36, "tab": 48, "space": 49, "delete": 51, "backspace": 51, "escape": 53, "esc": 53,
    "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101, "f10": 109,
    "f11": 103, "f12": 111, "f13": 105, "f14": 107, "f15": 113, "f16": 106, "f17": 64, "f18": 79, "f19": 80, "f20": 90,
    "home": 115, "pageup": 116, "forwarddelete": 117, "end": 119, "pagedown": 121,
    "left": 123, "right": 124, "down": 125, "up": 126]
let modifierFlags: [String: CGEventFlags] = [
    "cmd": .maskCommand, "command": .maskCommand, "opt": .maskAlternate, "option": .maskAlternate, "alt": .maskAlternate,
    "ctrl": .maskControl, "control": .maskControl, "shift": .maskShift, "fn": .maskSecondaryFn]

/// Reads one setting value: none, right_click, open <App>, or a shortcut such as ctrl+up or opt+cmd+f5.
func parseAction(_ raw: String) -> Action? {
    let v = raw.trimmingCharacters(in: .whitespaces)
    let low = v.lowercased()
    if low == "none" || low == "off" || low.isEmpty { return Action.none }
    if low == "right_click" || low == "right click" { return .rightClick }
    if low.hasPrefix("open ") { return .open(String(v.dropFirst(5)).trimmingCharacters(in: .whitespaces)) }
    let parts = low.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
    guard let keyName = parts.last, let code = keyCodes[keyName] else { return nil }
    var flags: CGEventFlags = []
    for m in parts.dropLast() { guard let f = modifierFlags[m] else { return nil }; flags.insert(f) }
    if [123, 124, 125, 126].contains(code) { flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }   // arrow keys
    else if keyName.hasPrefix("f") && keyName.count > 1 || [115, 116, 117, 119, 121].contains(code) { flags.insert(.maskSecondaryFn) }
    return .keys(code, flags, v)
}

let gestureNames = ["three_finger_swipe_up", "three_finger_swipe_down", "three_finger_swipe_left", "three_finger_swipe_right",
                    "four_finger_pinch", "four_finger_spread", "five_finger_tap", "two_finger_tap",
                    "three_finger_tap", "four_finger_tap"]
let defaultSettingsText = """
# UR-PROLED settings
#
# Each gesture points at a keyboard shortcut. Change it to your own shortcut, or to none to switch it off.
# Save this file and the change takes effect right away. No restart needed.
#
# Write shortcuts like:   ctrl+up    cmd+shift+4    opt+cmd+f5    f11    cmd+space
#   Modifier keys:  cmd  opt  ctrl  shift  fn
#   Other keys:     a-z  0-9  f1-f20  up down left right  space return tab escape delete
#                   home end pageup pagedown
# Other choices:    none          do nothing
#                   right_click   right-click where your fingers are
#                   open Notes    open an app by its name

# --- Swipes and taps (yours to change) ---
three_finger_swipe_up    = ctrl+up        # Mission Control
three_finger_swipe_down  = ctrl+down      # App Exposé
three_finger_swipe_left  = ctrl+right     # next Space
three_finger_swipe_right = ctrl+left      # previous Space
four_finger_pinch        = open Apps      # Apps (it has no shortcut, so this opens the app)
four_finger_spread       = f11            # Show Desktop
five_finger_tap          = opt+cmd+f5     # on-screen keyboard (see the README)
two_finger_tap           = right_click
three_finger_tap         = none           # free to use
four_finger_tap          = none           # free to use

# --- Built-in motions (adjust, or switch off) ---
invert_scroll   = no      # yes = scroll the other way
scroll_speed    = 1.5     # higher is faster
scroll_coasting = yes     # keep scrolling for a moment after a quick flick
pinch_zoom      = yes     # two-finger pinch zooms
pinch_speed     = 4       # higher is faster
rotate          = yes     # two-finger twist rotates
flip_rotate     = no      # yes = rotate the other way

"""

var actions: [String: Action] = [:]
var invertScroll = false, scrollSpeed = 1.5, scrollCoasting = true
var pinchZoom = true, pinchSpeed = 4.0, rotateOn = true, flipRotate = false

/// Built-in defaults, read from the same text the default file is written from, so the two never disagree.
func resetSettings() {
    actions = [:]
    invertScroll = false; scrollSpeed = 1.5; scrollCoasting = true
    pinchZoom = true; pinchSpeed = 4.0; rotateOn = true; flipRotate = false
    _ = applySettings(defaultSettingsText)
}
func parseBool(_ v: String) -> Bool? {
    switch v.lowercased() { case "yes", "on", "true", "1": return true; case "no", "off", "false", "0": return false; default: return nil }
}
/// Applies `key = value` lines; returns one message per line it could not use.
func applySettings(_ text: String) -> [String] {
    var problems: [String] = []
    for (i, line) in text.components(separatedBy: .newlines).enumerated() {
        let content = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        guard let eq = content.firstIndex(of: "=") else {
            if !content.trimmingCharacters(in: .whitespaces).isEmpty { problems.append("line \(i + 1): no = sign") }
            continue
        }
        let key = content[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
        let value = content[content.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        func bad() { problems.append("line \(i + 1): \(key) = \(value) is not understood") }
        if gestureNames.contains(key) {
            if let a = parseAction(value) { actions[key] = a } else { bad() }
            continue
        }
        switch key {
        case "invert_scroll": if let b = parseBool(value) { invertScroll = b } else { bad() }
        case "scroll_coasting": if let b = parseBool(value) { scrollCoasting = b } else { bad() }
        case "pinch_zoom": if let b = parseBool(value) { pinchZoom = b } else { bad() }
        case "rotate": if let b = parseBool(value) { rotateOn = b } else { bad() }
        case "flip_rotate": if let b = parseBool(value) { flipRotate = b } else { bad() }
        case "scroll_speed": if let d = Double(value), d > 0 { scrollSpeed = d } else { bad() }
        case "pinch_speed": if let d = Double(value), d > 0 { pinchSpeed = d } else { bad() }
        default: problems.append("line \(i + 1): unknown setting \(key)")
        }
    }
    return problems
}

let settingsURL: URL = {
    if let c = opt("--config") { return URL(fileURLWithPath: (c as NSString).expandingTildeInPath) }
    let base = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? NSHomeDirectory() + "/.config"
    return URL(fileURLWithPath: base).appendingPathComponent("ur-proled/config")
}()
func ensureSettingsFile() {
    let fm = FileManager.default
    guard !fm.fileExists(atPath: settingsURL.path) else { return }
    try? fm.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? defaultSettingsText.write(to: settingsURL, atomically: true, encoding: .utf8)
    print("created settings file: \(settingsURL.path)")
}
func loadSettings() {
    resetSettings()
    guard let text = try? String(contentsOf: settingsURL, encoding: .utf8) else { print("settings: using defaults (no file at \(settingsURL.path))"); return }
    let problems = applySettings(text)
    print("settings loaded: \(settingsURL.path)" + (problems.isEmpty ? "" : ", \(problems.count) line(s) ignored"))
    for p in problems { print("  settings \(p)") }
}

// Command-line options still work and win over the file.
let cliGain = Double(opt("--gain") ?? ""), cliZoom = Double(opt("--zoom") ?? "")
let cliInvert = args.contains("--invert"), cliFlip = args.contains("--flip-rotate")
var gain: Double { cliGain ?? scrollSpeed }
var zoomGain: Double { cliZoom ?? pinchSpeed }
var dirSign: Double { cliInvert || invertScroll ? -1 : 1 }
var rotSign: Double { cliFlip || flipRotate ? -1 : 1 }

if args.contains("--settings") {
    ensureSettingsFile()
    print(settingsURL.path)
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-e", settingsURL.path]
    try? p.run(); p.waitUntilExit()
    exit(0)
}
ensureSettingsFile()
loadSettings()

/// Reload when the file is saved. Watches the folder too, because editors save by replacing the file.
var settingsSources: [DispatchSourceFileSystemObject] = []
var reloadPending = false
func watchSettings() {
    settingsSources.forEach { $0.cancel() }
    settingsSources = []
    for path in [settingsURL.deletingLastPathComponent().path, settingsURL.path] {
        let fd = open(path, O_EVTONLY)
        guard fd >= 0 else { continue }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .delete, .extend], queue: .main)
        src.setEventHandler {
            guard !reloadPending else { return }
            reloadPending = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { reloadPending = false; loadSettings(); watchSettings() }
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        settingsSources.append(src)
    }
}


// Target display: the touch monitor if it is active, or the display it mirrors; --display <id> overrides.
let fixedDisplay: CGDirectDisplayID? = opt("--display").flatMap { UInt32($0) }
var bounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)
var boundsAt = 0.0
var boundsDesc = ""
func refreshBounds() {
    var online = [CGDirectDisplayID](repeating: 0, count: 16)
    var cnt: UInt32 = 0
    CGGetOnlineDisplayList(16, &online, &cnt)
    var target = CGMainDisplayID()
    var why = "main display (no touch monitor found)"
    if let f = fixedDisplay { target = f; why = "fixed display" }
    else if let lg = online.prefix(Int(cnt)).first(where: { CGDisplayVendorNumber($0) == LG_VENDOR }) {
        let master = CGDisplayMirrorsDisplay(lg)
        if master != kCGNullDirectDisplay { target = master; why = "mirrored by touch monitor" } else { target = lg; why = "touch monitor" }
    }
    let b = CGDisplayBounds(target)
    let desc = "display \(target) (\(why)) bounds \(b)"
    if desc != boundsDesc { print("target: \(desc)"); boundsDesc = desc }
    bounds = b
}
func pt(_ x: Double, _ y: Double) -> CGPoint {
    if now() - boundsAt > 2 { boundsAt = now(); refreshBounds() }
    return CGPoint(x: bounds.minX + x / XMAX * bounds.width, y: bounds.minY + y / YMAX * bounds.height)
}
refreshBounds()
if args.contains("--list") {
    for g in gestureNames {
        let a = actions[g] ?? .none
        let shown: String
        switch a { case .none: shown = "none"; case .rightClick: shown = "right_click"; case .open(let app): shown = "open \(app)"; case .keys(_, _, let text): shown = text }
        print("  \(g) = \(shown)")
    }
    print("  invert_scroll=\(invertScroll) scroll_speed=\(gain) scroll_coasting=\(scrollCoasting) pinch_zoom=\(pinchZoom) pinch_speed=\(zoomGain) rotate=\(rotateOn) flip_rotate=\(flipRotate)")
    exit(0)
}
if !dry {
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    print("accessibility trusted:", AXIsProcessTrustedWithOptions(opts))
    print("input monitoring granted:", IOHIDRequestAccess(kIOHIDRequestTypeListenEvent))
}
func dist(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(Double(a.x - b.x), Double(a.y - b.y)) }
func now() -> Double { CFAbsoluteTimeGetCurrent() }

func post(_ type: CGEventType, _ p: CGPoint, _ button: CGMouseButton = .left) {
    if dry { print("  mouse \(type.rawValue) at \(Int(p.x)),\(Int(p.y))"); return }
    guard let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: button) else { return }
    if type != .mouseMoved { e.setIntegerValueField(.mouseEventClickState, value: 1) }
    e.post(tap: .cghidEventTap)
}

// Press, then release 30 ms later (menus ignore an instant press+release).
func click(_ down: CGEventType, _ up: CGEventType, _ p: CGPoint, _ button: CGMouseButton = .left) {
    post(.mouseMoved, p)
    post(down, p, button)
    if dry { post(up, p, button); return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { post(up, p, button) }
}

// Scroll events (pixel units, with begin/change/end phases like native scrolling)
var accX = 0.0, accY = 0.0
func sendScroll(dx: Double, dy: Double, phase: Int64, momentum: Int64, at p: CGPoint) {
    accX += dx; accY += dy
    let ix = Int32(accX.rounded(.towardZero)), iy = Int32(accY.rounded(.towardZero))
    accX -= Double(ix); accY -= Double(iy)
    if dry { print("  scroll dx \(ix) dy \(iy) phase \(phase) momentum \(momentum)"); return }
    guard let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: iy, wheel2: ix, wheel3: 0) else { return }
    e.location = p
    e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
    e.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
    e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
    e.post(tap: .cghidEventTap)
}

// Pinch zoom: undocumented gesture event (type 29), same technique as Touch-Up (MIT).
func magnify(_ m: Double, phase: Int64, at p: CGPoint) { gesture(8, m, phase, p) }
func rotate(_ deg: Double, phase: Int64, at p: CGPoint) { gesture(5, deg, phase, p) }
// subtype (field 110): 8 = magnify, 5 = rotate; phase (field 132): 1 begin, 2 change, 4 end
func gesture(_ subtype: Int64, _ m: Double, _ phase: Int64, _ p: CGPoint) {
    if dry { print("  gesture \(subtype) value \(m) phase \(phase)"); return }
    guard let e = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left),
          let t = CGEventType(rawValue: 29) else { print("cannot build gesture event"); return }
    e.type = t
    e.flags = []
    for f in [113, 114, 116, 118] { e.setDoubleValueField(CGEventField(rawValue: UInt32(f))!, value: m) }
    e.setIntegerValueField(CGEventField(rawValue: 50)!, value: 248)
    e.setIntegerValueField(CGEventField(rawValue: 101)!, value: 4)
    e.setIntegerValueField(CGEventField(rawValue: 110)!, value: subtype)
    e.setIntegerValueField(CGEventField(rawValue: 132)!, value: phase)
    e.post(tap: .cghidEventTap)
}

var momentumTimer: Timer?
var momentumPoint = CGPoint.zero
func cancelMomentum() {
    guard let t = momentumTimer else { return }
    t.invalidate(); momentumTimer = nil
    sendScroll(dx: 0, dy: 0, phase: 0, momentum: 3, at: momentumPoint)
}
func startMomentum(vx: Double, vy: Double, at p: CGPoint) {
    var vx = vx, vy = vy, first = true
    momentumPoint = p
    momentumTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { t in
        sendScroll(dx: vx / 60, dy: vy / 60, phase: 0, momentum: first ? 1 : 2, at: p)
        first = false
        vx *= 0.95; vy *= 0.95
        if hypot(vx, vy) < 40 {
            t.invalidate(); momentumTimer = nil
            sendScroll(dx: 0, dy: 0, phase: 0, momentum: 3, at: p)
        }
    }
}

// After a shortcut, tell macOS each modifier key was let go; otherwise it keeps them held (Control + tap = right-click).
let modifierKeys: [(CGEventFlags, CGKeyCode)] = [(.maskControl, 59), (.maskAlternate, 58), (.maskCommand, 55), (.maskShift, 56), (.maskSecondaryFn, 63)]
func releaseModifiers(_ src: CGEventSource?, _ flags: CGEventFlags) {
    var left = flags.subtracting(.maskNumericPad)
    for (mask, key) in modifierKeys where left.contains(mask) {
        left.remove(mask)
        let r = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: false)
        r?.type = .flagsChanged; r?.flags = left; r?.post(tap: .cghidEventTap)
    }
}

// Runs whatever a gesture points at in the settings file.
func perform(_ gesture: String, at p: CGPoint) {
    let action = actions[gesture] ?? .none
    switch action {
    case .none:
        if dry { print("  \(gesture): none") }
    case .rightClick:
        if dry { print("  \(gesture): right_click") }
        click(.rightMouseDown, .rightMouseUp, p, .right)
    case .open(let app):
        if dry { print("  \(gesture): open \(app)"); return }
        let proc = Process(); proc.executableURL = URL(fileURLWithPath: "/usr/bin/open"); proc.arguments = ["-a", app]
        try? proc.run()
    case .keys(let code, let flags, let text):
        if dry { print("  \(gesture): \(text)"); return }
        DispatchQueue.global().async {
            let src = CGEventSource(stateID: .hidSystemState)
            let down = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)
            down?.flags = flags; down?.post(tap: .cghidEventTap)
            usleep(50000)
            let up = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)
            up?.flags = flags; up?.post(tap: .cghidEventTap)
            releaseModifiers(src, flags)
        }
    }
}

enum Mode { case idle, pending, drag, two, multi, ignore }
var mode = Mode.idle
var fingers: [UInt8: CGPoint] = [:]
var t0 = 0.0, startPt = CGPoint.zero, lastPt = CGPoint.zero
var twoStart = CGPoint.zero, twoLast = CGPoint.zero, twoT0 = 0.0, scrolling = false
var pinching = false, twoD0 = 0.0, pinchLast = 0.0
var rotating = false, twoA0 = 0.0, rotLast = 0.0
var samples: [(t: Double, dx: Double, dy: Double)] = []
var mN = 0, mC = CGPoint.zero, mR = 0.0, mFired = false
var mMax = 0, mTMax = 0.0, mCMax = CGPoint.zero, mMovedMax = false

func radius() -> Double {
    let c = centroid()
    return fingers.values.map { dist($0, c) }.reduce(0, +) / Double(max(fingers.count, 1))
}
func beginMulti() {
    mode = .multi; mFired = false; mN = fingers.count; mC = centroid(); mR = radius()
    mMax = fingers.count; mTMax = now(); mCMax = centroid(); mMovedMax = false
}
/// Fingers down and lifted again without sliding = a tap with the most fingers that were down (3, 4, or 5 and up).
func checkTap() {
    let n = fingers.count
    if n > mMax { mMax = n; mTMax = now(); mCMax = centroid(); mMovedMax = false }
    else if n == mMax && dist(centroid(), mCMax) > 40 { mMovedMax = true }
    if n < mMax && !mFired {
        mFired = true
        if !mMovedMax && now() - mTMax < 0.6 {
            perform(mMax >= 5 ? "five_finger_tap" : mMax == 4 ? "four_finger_tap" : "three_finger_tap", at: mCMax)
        }
    }
}
func updateMulti() {
    let n = fingers.count
    if mFired { return }
    if n != mN { mN = n; mC = centroid(); mR = radius(); return }   // finger count changed: start over
    let c = centroid()
    let dx = Double(c.x - mC.x), dy = Double(c.y - mC.y)
    if n == 3 {
        let ax = abs(dx), ay = abs(dy)
        if max(ax, ay) > 70 && max(ax, ay) > 1.5 * min(ax, ay) {
            mFired = true
            if ay > ax { perform(dy < 0 ? "three_finger_swipe_up" : "three_finger_swipe_down", at: c) }
            else { perform(dx < 0 ? "three_finger_swipe_left" : "three_finger_swipe_right", at: c) }
        }
    } else if n == 4 && mMax < 5 && mR > 1 {
        let ratio = radius() / mR
        if ratio < 0.78 { mFired = true; perform("four_finger_pinch", at: c) }
        else if ratio > 1.28 { mFired = true; perform("four_finger_spread", at: c) }
    }
}

func centroid() -> CGPoint {
    let v = Array(fingers.values)
    return CGPoint(x: v.map { Double($0.x) }.reduce(0, +) / Double(v.count),
                   y: v.map { Double($0.y) }.reduce(0, +) / Double(v.count))
}
func fingerDist() -> Double {
    let v = Array(fingers.values)
    return v.count >= 2 ? dist(v[0], v[1]) : 0
}
func fingerAngle() -> Double {
    let v = fingers.sorted { $0.key < $1.key }.map { $0.value }
    return v.count >= 2 ? atan2(Double(v[1].y - v[0].y), Double(v[1].x - v[0].x)) : 0
}
func angleDiff(_ a: Double, _ b: Double) -> Double {
    var d = a - b
    while d > .pi { d -= 2 * .pi }
    while d <= -.pi { d += 2 * .pi }
    return d
}
func beginTwo() {
    mode = .two; scrolling = false; pinching = false; rotating = false; samples = []
    twoStart = centroid(); twoLast = twoStart; twoT0 = now(); twoD0 = fingerDist(); twoA0 = fingerAngle()
}
func updateTwo() {
    let c = centroid(), d = fingerDist(), a = fingerAngle()
    if !scrolling && !pinching && !rotating {
        let dc = dist(c, twoStart), dd = abs(d - twoD0)
        let da = abs(angleDiff(a, twoA0))
        let arc = da * d / 2   // finger travel (points) caused by turning
        if rotateOn && da > 0.17 && arc > dd && arc > dc {          // about 10 degrees
            rotating = true; rotLast = twoA0
            post(.mouseMoved, c)
            rotate(0, phase: 1, at: c)
        } else if pinchZoom && dd > 14 && dd > dc {
            pinching = true; pinchLast = twoD0
            post(.mouseMoved, c)
            magnify(0, phase: 1, at: c)
        } else if dc > 8 {
            scrolling = true; twoLast = twoStart; accX = 0; accY = 0
            sendScroll(dx: 0, dy: 0, phase: 1, momentum: 0, at: c)
        }
    }
    if rotating {
        // screen y points down, so a clockwise turn increases the angle; macOS gesture events report counter-clockwise as positive
        let deg = -angleDiff(a, rotLast) * 180 / .pi * rotSign
        rotLast = a
        if deg != 0 { rotate(deg, phase: 2, at: c) }
    } else if pinching {
        let m = (d - pinchLast) / Double(bounds.width) * zoomGain
        pinchLast = d
        if m != 0 { magnify(m, phase: 2, at: c) }
    } else if scrolling {
        let dx = Double(c.x - twoLast.x) * gain * dirSign, dy = Double(c.y - twoLast.y) * gain * dirSign
        sendScroll(dx: dx, dy: dy, phase: 4, momentum: 0, at: c)
        samples.append((now(), dx, dy))
        twoLast = c
    }
}
func endTwo() {
    if rotating {
        rotate(0, phase: 4, at: twoStart)
    } else if pinching {
        magnify(0, phase: 4, at: twoStart)
    } else if scrolling {
        sendScroll(dx: 0, dy: 0, phase: 8, momentum: 0, at: twoLast)
        let cutoff = now() - 0.08
        let recent = samples.filter { $0.t > cutoff }
        let vx = recent.map { $0.dx }.reduce(0, +) / 0.08, vy = recent.map { $0.dy }.reduce(0, +) / 0.08
        if scrollCoasting && hypot(vx, vy) > 150 { startMomentum(vx: vx, vy: vy, at: twoLast) }
    } else if now() - twoT0 < 0.35 {
        perform("two_finger_tap", at: twoLast)
    }
}

func step() {
    let n = fingers.count
    switch mode {
    case .idle:
        if n == 1 {
            cancelMomentum(); mode = .pending; t0 = now(); startPt = fingers.first!.value; lastPt = startPt
        } else if n == 2 { cancelMomentum(); beginTwo() }
        else if n > 2 { cancelMomentum(); beginMulti() }
    case .pending:
        if n == 0 {
            click(.leftMouseDown, .leftMouseUp, startPt); mode = .idle
        } else if n == 1 {
            let p = fingers.first!.value; lastPt = p
            if dist(p, startPt) > 6 || now() - t0 > 0.12 {
                post(.mouseMoved, startPt); post(.leftMouseDown, startPt)
                if dist(p, startPt) > 0 { post(.leftMouseDragged, p) }
                mode = .drag
            }
        } else if n == 2 { beginTwo() } else { beginMulti() }
    case .drag:
        if n == 1 { lastPt = fingers.first!.value; post(.leftMouseDragged, lastPt) }
        else { post(.leftMouseUp, lastPt); mode = n == 0 ? .idle : .ignore }
    case .two:
        if n == 2 { updateTwo() }
        else if n >= 3 && !scrolling && !pinching && !rotating { beginMulti() }
        else { endTwo(); mode = n == 0 ? .idle : .ignore }
    case .multi:
        checkTap()
        if n >= 3 { updateMulti() } else { mode = n == 0 ? .idle : .ignore }
    case .ignore:
        if n == 0 { mode = .idle }
    }
}

func handle(_ r: UnsafePointer<UInt8>, _ len: Int) {
    guard len >= 8, r[0] == 2 else { return }
    let count = min(Int(r[1]), 10)
    var f: [UInt8: CGPoint] = [:]
    var i = 2
    for _ in 0..<count {
        guard i + 6 <= len else { break }
        if r[i + 1] & 1 == 1 {
            let x = Double(UInt16(r[i + 2]) | UInt16(r[i + 3]) << 8)
            let y = Double(UInt16(r[i + 4]) | UInt16(r[i + 5]) << 8)
            f[r[i]] = pt(x, y)
        }
        i += 6
    }
    fingers = f
    step()
}

let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: VID, kIOHIDProductIDKey: PID] as CFDictionary)
let cb: IOHIDReportCallback = { _, _, _, _, _, report, len in handle(report, len) }
var reportBuffers: [UnsafeMutableRawPointer: UnsafeMutablePointer<UInt8>] = [:]
let onAttach: IOHIDDeviceCallback = { _, _, _, dev in
    guard (IOHIDDeviceGetProperty(dev, kIOHIDPrimaryUsagePageKey as CFString) as? Int) == 13 else { return }
    let key = Unmanaged.passUnretained(dev).toOpaque()
    guard reportBuffers[key] == nil else { return }
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    reportBuffers[key] = buf
    IOHIDDeviceRegisterInputReportCallback(dev, buf, 64, cb, nil)
    print("touch device attached")
}
let onDetach: IOHIDDeviceCallback = { _, _, _, dev in
    guard (IOHIDDeviceGetProperty(dev, kIOHIDPrimaryUsagePageKey as CFString) as? Int) == 13 else { return }
    reportBuffers.removeValue(forKey: Unmanaged.passUnretained(dev).toOpaque())
    if mode == .drag { post(.leftMouseUp, lastPt) }
    cancelMomentum()
    fingers = [:]; mode = .idle
    print("touch device removed")
}
IOHIDManagerRegisterDeviceMatchingCallback(mgr, onAttach, nil)
IOHIDManagerRegisterDeviceRemovalCallback(mgr, onDetach, nil)
IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
watchSettings()
print("running", seconds > 0 ? "for \(Int(seconds)) s" : "(Ctrl-C to stop)")
fflush(stdout)
if seconds > 0 { CFRunLoopRunInMode(CFRunLoopMode.defaultMode, seconds, false) } else { CFRunLoopRun() }
cancelMomentum()
if mode == .drag { post(.leftMouseUp, lastPt) }
