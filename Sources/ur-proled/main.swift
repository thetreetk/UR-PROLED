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
// Pinch and rotate are posted as undocumented gesture events (type 29). The pinch field recipe follows
// Touch-Up (https://github.com/shueber/Touch-Up, MIT).
//
// Usage: ur-proled [--version] [--list] [--dry] [--seconds N] [--display <id>] [--vendor <hex>]
//                       [--vid <hex>] [--pid <hex>] [--xmax N] [--ymax N]
//                       [--gain G] [--zoom Z] [--invert] [--flip-rotate]
//   --vid/--pid      USB ID of the touchscreen (default 284B:8301, LG Smart Monitor Swing 32U889SA)
//   --xmax/--ymax    logical X/Y range from the device's HID descriptor (default 19190 x 10790)
//   --vendor         display vendor ID (hex) of the touch monitor, used to find its screen (default 1E6D, LG)
//   --display        force a display ID instead of auto-detecting
//   --dry            print what would be posted, post nothing

let args = Array(CommandLine.arguments.dropFirst())
let VERSION = "1.1.0"
if args.contains("--version") { print("ur-proled \(VERSION)"); exit(0) }
func opt(_ n: String) -> String? { if let i = args.firstIndex(of: n), i + 1 < args.count { return args[i + 1] }; return nil }
func hexOpt(_ n: String) -> Int? { opt(n).flatMap { Int($0.replacingOccurrences(of: "0x", with: ""), radix: 16) } }
let VID = hexOpt("--vid") ?? 0x284B, PID = hexOpt("--pid") ?? 0x8301
let LG_VENDOR = UInt32(hexOpt("--vendor") ?? 0x1E6D)
let XMAX = Double(opt("--xmax") ?? "") ?? 19190.0, YMAX = Double(opt("--ymax") ?? "") ?? 10790.0
let dry = args.contains("--dry")
let seconds = Double(opt("--seconds") ?? "") ?? 0
let gain = Double(opt("--gain") ?? "") ?? 1.5
let zoomGain = Double(opt("--zoom") ?? "") ?? 4.0
let rotSign: Double = args.contains("--flip-rotate") ? -1 : 1
let dirSign: Double = args.contains("--invert") ? -1 : 1

setvbuf(stdout, nil, _IOLBF, 0)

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
if args.contains("--list") { exit(0) }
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

// Keyboard shortcuts macOS already has for these (see System Settings > Keyboard > Keyboard Shortcuts).
func key(_ code: CGKeyCode, _ flags: CGEventFlags, _ name: String) {
    if dry { print("  key \(name)"); return }
    let f = flags.union([.maskSecondaryFn, .maskNumericPad])
    DispatchQueue.global().async {
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)
        down?.flags = f; down?.post(tap: .cghidEventTap)
        usleep(50000)
        let up = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)
        up?.flags = f; up?.post(tap: .cghidEventTap)
    }
}
func openApps() {
    if dry { print("  open Apps"); return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-a", "Apps"]
    try? p.run()
}

// Five-finger tap: Option-Command-F5 toggles the Accessibility Keyboard directly when it is the only
// feature ticked in System Settings > Accessibility > Shortcut.
func toggleKeyboard() {
    if dry { print("  key Option-Command-F5 (keyboard)"); return }
    let f: CGEventFlags = [.maskCommand, .maskAlternate, .maskSecondaryFn]
    DispatchQueue.global().async {
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: 96, keyDown: true)
        down?.flags = f; down?.post(tap: .cghidEventTap)
        usleep(50000)
        let up = CGEvent(keyboardEventSource: src, virtualKey: 96, keyDown: false)
        up?.flags = f; up?.post(tap: .cghidEventTap)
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
var mMax = 0, mT5 = 0.0, mC5 = CGPoint.zero, mMoved5 = false

func radius() -> Double {
    let c = centroid()
    return fingers.values.map { dist($0, c) }.reduce(0, +) / Double(max(fingers.count, 1))
}
func beginMulti() {
    mode = .multi; mFired = false; mN = fingers.count; mC = centroid(); mR = radius()
    mMax = fingers.count; mMoved5 = false
    if mMax >= 5 { mT5 = now(); mC5 = centroid() }
}
/// Five fingers down and lifted again without sliding = tap.
func checkFive() {
    let n = fingers.count
    if n >= 5 {
        if mMax < 5 { mT5 = now(); mC5 = centroid() }
        else if dist(centroid(), mC5) > 40 { mMoved5 = true }
    }
    if n > mMax { mMax = n }
    if mMax >= 5 && n < mMax && !mFired {
        mFired = true
        if !mMoved5 && now() - mT5 < 0.6 { toggleKeyboard() }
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
            if ay > ax { dy < 0 ? key(126, [.maskControl, .maskSecondaryFn], "ctrl+up (Mission Control)")
                                : key(125, [.maskControl, .maskSecondaryFn], "ctrl+down (App Expose)") }
            else { dx < 0 ? key(124, [.maskControl, .maskSecondaryFn], "ctrl+right (next Space)")
                          : key(123, [.maskControl, .maskSecondaryFn], "ctrl+left (previous Space)") }
        }
    } else if n == 4 && mMax < 5 && mR > 1 {
        let ratio = radius() / mR
        if ratio < 0.78 { mFired = true; openApps() }
        else if ratio > 1.28 { mFired = true; key(103, [.maskSecondaryFn], "F11 (Show Desktop)") }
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
        if da > 0.17 && arc > dd && arc > dc {          // about 10 degrees
            rotating = true; rotLast = twoA0
            post(.mouseMoved, c)
            rotate(0, phase: 1, at: c)
        } else if dd > 14 && dd > dc {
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
        if hypot(vx, vy) > 150 { startMomentum(vx: vx, vy: vy, at: twoLast) }
    } else if now() - twoT0 < 0.35 {
        click(.rightMouseDown, .rightMouseUp, twoLast, .right)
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
        checkFive()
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
print("running", seconds > 0 ? "for \(Int(seconds)) s" : "(Ctrl-C to stop)")
fflush(stdout)
if seconds > 0 { CFRunLoopRunInMode(CFRunLoopMode.defaultMode, seconds, false) } else { CFRunLoopRun() }
cancelMomentum()
if mode == .drag { post(.leftMouseUp, lastPt) }
