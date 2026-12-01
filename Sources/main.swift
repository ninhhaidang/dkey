import Cocoa
import SwiftUI
import Sparkle

// Standalone menu-bar app: a CGEventTap watches key presses, feeds the current word to telex(),
// and replaces what was typed with backspaces + the Vietnamese text (same trick as EVKey).

let marker: Int64 = 0x564E  // tags our own synthetic events so the tap ignores them
var enabled = true
var raw = "", shown = ""
var tap: CFMachPort?
let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

// Toggle hotkey: modifiers + key code (key -1 = modifiers only, e.g. ⌃⇧). Saved in UserDefaults.
let relevant: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
var hotkey: (mods: UInt64, key: Int64, label: String) = {
    if let d = UserDefaults.standard.dictionary(forKey: "hotkey"), let m = d["mods"] as? Int, let k = d["key"] as? Int {
        return (UInt64(m), Int64(k), d["label"] as? String ?? "")
    }
    return (CGEventFlags([.maskControl, .maskShift]).rawValue, -1, "")
}()
var recording = false
UserDefaults.standard.register(defaults: ["oldTone": true, "restoreWords": true, "fixAutocomplete": true])  // hòa, thủy unless the user chose otherwise
oldToneStyle = UserDefaults.standard.bool(forKey: "oldTone")
bracketKeys = UserDefaults.standard.bool(forKey: "bracketKeys")
var restoreWords = UserDefaults.standard.bool(forKey: "restoreWords")
var fixAutocomplete = UserDefaults.standard.bool(forKey: "fixAutocomplete")
let endCodes: Set<Int64> = [49, 36, 76, 48, 53, 123, 124, 125, 126]  // space, return, enter, tab, esc, arrows
// The last word (its keys and what it shows) and how many spaces/punctuation were typed after it:
// Backspace over all of them reopens it (toan, ⌫⌫ s = toán), a restored word too (vieet ␣ ⌫ j = việt). trail 0: nothing to reopen.
var lastWord = "", lastShown = "", trail = 0
var keepRaw = false  // the reopened word was restored: it stays as typed while it would still be restored (window ⌫ s = windows)
var settingsWindow: NSWindow?
var peak: UInt64 = 0, dirty = false  // recording: modifiers seen in the current press; dirty = a normal key was hit meanwhile
var modTap = ModTap()

func symbols(_ m: UInt64) -> String {
    let f = CGEventFlags(rawValue: m)
    return (f.contains(.maskControl) ? "⌃" : "") + (f.contains(.maskAlternate) ? "⌥" : "")
        + (f.contains(.maskShift) ? "⇧" : "") + (f.contains(.maskCommand) ? "⌘" : "")
}
func saveHotkey(mods: UInt64, key: Int64, label: String) {
    hotkey = (mods, key, label); recording = false
    UserDefaults.standard.set(["mods": Int(mods), "key": Int(key), "label": label], forKey: "hotkey")
    SettingsModel.shared.refresh(); refreshTitle()
}

func reset() { raw = ""; shown = ""; keepRaw = false }
// The word on screen is no longer ours (tap was off, focus moved): forget it and any half-pressed hotkey. Modifiers still
// held stay known, so releasing them after ⌃⇧⌥-switching apps is not read as a ⌃⇧ tap.
func forget() { reset(); trail = 0; modTap = ModTap(prev: CGEventSource.flagsState(.combinedSessionState).rawValue & relevant.rawValue) }
func letterImage(_ letter: String, filled: Bool, dot: Bool = false) -> NSImage {
    let img = NSImage(size: NSSize(width: dot ? 25 : 20, height: 16), flipped: false) { _ in
        if dot { NSColor.black.setFill(); NSBezierPath(ovalIn: NSRect(x: 21, y: 11, width: 4, height: 4)).fill() }  // update available
        let r = NSRect(x: 0, y: 0, width: 20, height: 16)
        let font = NSFont.systemFont(ofSize: 12, weight: .bold)
        let str = NSAttributedString(string: letter, attributes: [.font: font, .foregroundColor: NSColor.black])
        let at = NSPoint(x: (r.width - str.size().width) / 2, y: (r.height - font.capHeight) / 2 + font.descender)  // cap height centered
        let box = NSBezierPath(roundedRect: filled ? r : r.insetBy(dx: 0.75, dy: 0.75), xRadius: 4, yRadius: 4)
        if filled { NSColor.black.setFill(); box.fill() } else { box.lineWidth = 1.5; NSColor.black.setStroke(); box.stroke() }
        NSGraphicsContext.current?.compositingOperation = filled ? .destinationOut : .sourceOver  // knock the V out of the fill
        str.draw(at: at)
        return true
    }
    img.isTemplate = true
    return img
}
var blinkTimer: Timer?
func refreshTitle() {  // warning triangle = no permission yet; V/E box blinks while waiting for a new hotkey
    guard let b = status.button else { return }
    let name = tap == nil ? "cần quyền Trợ năng" : enabled ? "Tiếng Việt" : "English"
    b.image = tap == nil ? NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        : letterImage(enabled ? "V" : "E", filled: enabled, dot: pendingUpdate != nil)
    b.image?.isTemplate = true
    b.setAccessibilityLabel("dKey: " + name)
    if recording, blinkTimer == nil {
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            status.button?.alphaValue = status.button?.alphaValue == 1 ? 0.25 : 1
        }
    } else if !recording { blinkTimer?.invalidate(); blinkTimer = nil; b.alphaValue = 1 }
}
func toggle() { enabled.toggle(); reset(); trail = 0; refreshTitle() }  // keys typed while off moved the caret past the last word

// Posted through the tap proxy: inserted right after the key being handled, so a key typed fast and already queued
// (e.g. "p" right after the "s" of "tieesp") can't reach the app before our edit ("ttiế" bug).
// One source for the whole run: every new .privateState source maps memory macOS never frees (noted by xkey, ~70 MB/day).
let src = CGEventSource(stateID: .privateState)
func send(_ proxy: CGEventTapProxy, backspaces: Int, text: String) {
    func post(_ e: CGEvent?) {
        e?.setIntegerValueField(.eventSourceUserData, value: marker)
        e?.tapPostEvent(proxy)
    }
    func type(_ t: String) {
        // A CGEvent carries at most 20 UTF-16 units; longer text (a restored long word) is cut off, so send it in pieces.
        let all = Array(t.utf16)
        for start in stride(from: 0, to: all.count, by: 20) {
            let chars = Array(all[start..<min(start + 20, all.count)])
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
                e?.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: chars)
                post(e)
            }
        }
    }
    var n = backspaces
    if n > 0, fixAutocomplete { type("\u{202F}"); n += 1 }  // drops the selected autocomplete suggestion before deleting
    for _ in 0..<n { for down in [true, false] { post(CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)) } }
    type(text)
}
func replace(_ proxy: CGEventTapProxy, from old: String, to new: String) {
    let a = Array(old), b = Array(new)
    var k = 0
    while k < a.count, k < b.count, a[k] == b[k] { k += 1 }
    send(proxy, backspaces: a.count - k, text: String(b[k...]))
}

let callback: CGEventTapCallBack = { proxy, type, event, _ in
    let pass = Unmanaged.passUnretained(event)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        // keys typed while disabled reached the app without us: the word on screen is no longer what we hold.
        // Without Accessibility the tap is dropped by the watchdog below instead (re-enabling it can block the keyboard).
        forget()
        if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
        return pass
    }
    if event.getIntegerValueField(.eventSourceUserData) == marker { return pass }
    let flags = event.flags
    let mods = flags.rawValue & relevant.rawValue

    if type == .flagsChanged {
        if modTap.flags(mods, target: hotkey.key == -1 ? hotkey.mods : 0), !recording { toggle() }
        if mods != 0 {  // recording: save the whole combo once every modifier is up
            if peak == 0 { dirty = false }
            peak |= mods
        } else {
            if peak != 0, !dirty {
                if recording { saveHotkey(mods: peak, key: -1, label: "") }
            }
            peak = 0; dirty = false
        }
        return pass
    }
    // mouse click moves the caret: word is over; it also cancels a ⌃⇧ press in progress (⌃⇧-click is not the hotkey)
    if type != .keyDown { dirty = true; modTap.key(); reset(); trail = 0; return pass }
    dirty = true; modTap.key()

    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if recording {
        if code == 53 { handler.cancelRecording() }  // Esc cancels
        else if mods != 0 {
            var l = [UniChar](repeating: 0, count: 4), n = 0
            event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &l)
            let label = code == 49 ? "Space" : n > 0 ? String(utf16CodeUnits: l, count: n).uppercased() : "key\(code)"
            saveHotkey(mods: mods, key: code, label: label)
        }
        return nil  // swallow everything while recording
    }
    if code == hotkey.key, mods == hotkey.mods {  // holding the combo toggles once, not on every repeat
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { toggle() }
        return nil
    }
    guard enabled else { return pass }
    if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty { reset(); trail = 0; return pass }
    var buf = [UniChar](repeating: 0, count: 4)
    var n = 0
    event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &buf)
    if code == 51 {
        // shown == raw while keepRaw. Backspace never converts (text ␣ ⌫⌫ = tex, not tẽ); the next letter does (khoongd ⌫ g = không)
        if keepRaw, !raw.isEmpty { raw.removeLast(); shown = raw; trail = 0; return pass }
        if !shown.isEmpty {  // rebuild raw from what is left so tone keys keep working
            let s = String(shown.dropLast()), r = rawKeys(s)
            if !s.isEmpty, !r.isEmpty, telex(r) == s { raw = r; shown = s }
            else if !s.isEmpty, let r = retone(s) {  // hoán ⌫ leaves hoá: show it as the engine would (hóa) so f gives hòa
                let t = telex(r)
                replace(proxy, from: shown, to: t)  // this Backspace is swallowed, so shown is still all on screen
                raw = r; shown = t; trail = 0
                return nil
            } else { reset() }
        } else if raw.isEmpty, trail > 0 {
            trail -= 1
            if trail == 0 { raw = lastWord; shown = lastShown; keepRaw = shown == raw && telex(raw) != raw }
            return pass
        } else { reset() }
        trail = 0; return pass
    }
    // any printed non-letter ends the word (window_size, user@mail, word1), except [ ] { } when they type ơ ư
    let punct = n == 1 && buf[0] > 32 && buf[0] < 127 && !Character(Unicode.Scalar(buf[0])!).isLetter
        && !(bracketKeys && "[]{}".utf16.contains(buf[0]))
    if endCodes.contains(code) || punct {
        let restore = restoreWords && !raw.isEmpty && shouldRestore(raw)
        let prints = code == 49 || punct  // Return, Tab, Esc and arrows end the word for good
        if !raw.isEmpty { lastWord = raw; lastShown = restore ? raw : shown; trail = prints ? 1 : 0 }
        else { trail = prints && trail > 0 ? trail + 1 : 0 }
        if restore, let copy = event.copy() {
            replace(proxy, from: shown, to: raw)
            copy.setIntegerValueField(.eventSourceUserData, value: marker)
            copy.tapPostEvent(proxy)  // after the text, so the order is backspaces, raw, key
            reset(); return nil
        }
        reset(); return pass
    }
    trail = 0

    guard n == 1, let s = Unicode.Scalar(buf[0]), s.isASCII, Character(s).isLetter || (bracketKeys && "[]{}".contains(Character(s))) else { reset(); return pass }

    raw.append(Character(s))
    if keepRaw, shouldRestore(raw) { shown = raw; return pass }
    keepRaw = false
    let new = telex(raw)
    if new == shown + String(Character(s)) { shown = new; return pass }  // nothing to rewrite
    replace(proxy, from: shown, to: new)
    shown = new
    return nil
}

var ctrlDown = false
final class Handler: NSObject, NSWindowDelegate {
    @objc func toggleItem() { toggle() }
    @objc func recordHotkey() { guard tap != nil else { return }; recording = true; peak = 0; dirty = false; refreshTitle(); SettingsModel.shared.refresh() }
    func cancelRecording() {
        guard recording else { return }
        recording = false; peak = 0; dirty = false; refreshTitle(); SettingsModel.shared.refresh()
    }
    @objc func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = "Cài đặt dKey"
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 700, height: 480))
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            settingsWindow = w
        }
        SettingsModel.shared.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) {
        cancelRecording()
        if notification.object as? NSWindow === settingsWindow { settingsWindow = nil }
    }
    @objc func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    // Left click toggles the language; right click opens the menu, rebuilt so state/hotkey/permission are current.
    @objc func statusClick() {
        let e = NSApp.currentEvent
        let ctrl = e?.modifierFlags.contains(.control) == true || (e?.type == .leftMouseUp && ctrlDown)
        ctrlDown = false
        if tap == nil || e?.type == .rightMouseUp || ctrl {  // ⌃-click is a right click
            status.menu = buildMenu()
            status.button?.performClick(nil)  // pops the menu up under the icon
            status.menu = nil                 // so the next left click reaches statusClick again
        } else { toggle() }
    }
}
let handler = Handler()

// Sparkle. Scheduled checks don't pop an alert (a menu-bar app's window would land behind others):
// a dot on the icon and a menu item instead, which opens the alert (gentle reminders).
var pendingUpdate: String?
final class UpdateDriver: NSObject, SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { immediateFocus }
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { pendingUpdate = update.displayVersionString; refreshTitle() }
    }
    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { pendingUpdate = nil; refreshTitle() }
    func standardUserDriverWillFinishUpdateSession() { pendingUpdate = nil; refreshTitle() }
}
// One copy at a time: two taps would both rewrite every word. The newest (just opened or updated) takes over; if two start
// together, the order (launch date, pid) picks one. A copy that does not quit (hung, modal) is force-quit.
if let id = Bundle.main.bundleIdentifier {
    let me = NSRunningApplication.current
    func order(_ a: NSRunningApplication) -> (Double, Int32) { (a.launchDate?.timeIntervalSince1970 ?? 0, a.processIdentifier) }
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter { $0 != me }
    if others.contains(where: { order($0) > order(me) }) { exit(0) }
    for other in others {
        other.terminate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if !other.isTerminated { other.forceTerminate() } }
    }
}
let updateDriver = UpdateDriver()
let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: updateDriver)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
applySavedIcon()

func item(_ title: String, _ action: Selector, key: String = "", icon: String, target: AnyObject? = handler) -> NSMenuItem {
    let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
    i.target = target
    i.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
    #if compiler(>=6.4)  // the macOS 27 SDK ships with Swift 6.4; CI's macos-26 image has an older SDK without this API
    if #available(macOS 27.0, *) { i.preferredImageVisibility = .visible }  // macOS 27 hides menu symbol images by default
    #endif
    return i
}
func buildMenu() -> NSMenu {
    let m = NSMenu()
    if tap == nil {
        m.addItem(item("Cấp quyền Trợ năng…", #selector(Handler.openAccessibility), icon: "hand.raised"))
        let note = NSMenuItem(title: "dKey cần quyền này để đọc phím bạn gõ.", action: nil, keyEquivalent: "")
        note.isEnabled = false
        note.attributedTitle = NSAttributedString(string: note.title, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        m.addItem(note)
        m.addItem(.separator())
    }
    let vi = item("Tiếng Việt", #selector(Handler.toggleItem), icon: "character.bubble")
    vi.state = enabled ? .on : .off
    if tap == nil { vi.action = nil }  // no action = greyed out
    // Display only: the tap swallows the hotkey before AppKit sees it, and an accessory app has no main menu to fire it.
    let k = hotkey.label == "Space" ? " " : hotkey.label.count == 1 ? hotkey.label.lowercased() : ""
    if hotkey.key != -1, !k.isEmpty {
        let f = CGEventFlags(rawValue: hotkey.mods)
        vi.keyEquivalent = k
        vi.keyEquivalentModifierMask = [f.contains(.maskControl) ? .control : [], f.contains(.maskAlternate) ? .option : [],
                                        f.contains(.maskShift) ? .shift : [], f.contains(.maskCommand) ? .command : []]
    }
    m.addItem(vi)
    m.addItem(.separator())
    m.addItem(item("Cài đặt…", #selector(Handler.openSettings), key: ",", icon: "gearshape"))
    m.addItem(item(pendingUpdate.map { "Có bản cập nhật \($0)…" } ?? "Kiểm tra cập nhật…",
                   #selector(SPUStandardUpdaterController.checkForUpdates(_:)), icon: "arrow.down.circle", target: updater))
    m.addItem(.separator())
    m.addItem(item("Thoát dKey", #selector(NSApplication.terminate(_:)), key: "q", icon: "power", target: NSApp))
    return m
}

status.button?.target = handler
status.button?.action = #selector(Handler.statusClick)
status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
// Remember ⌃ at mouseDown so releasing ⌃ before the mouse button still opens the menu.
_ = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { e in ctrlDown = e.modifierFlags.contains(.control); return e }
refreshTitle()

// Ask for Accessibility, then keep retrying until the user grants it (no relaunch needed).
_ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
_ = CGRequestListenEventAccess()
let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.rightMouseDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
// Watchdog, every second: create the tap once permission is granted, drop it when permission is taken away (the menu
// shows the warning again and it comes back by itself when re-granted), and re-enable it if macOS switched it off.
var tapSource: CFRunLoopSource?
let watchdog = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
    if let t = tap {
        if !CGEvent.tapIsEnabled(tap: t), CFMachPortIsValid(t), AXIsProcessTrusted() { forget(); CGEvent.tapEnable(tap: t, enable: true) }
        // no permission, or a port the system killed (re-enabling a dead port does nothing): tear down, recreate below
        guard !AXIsProcessTrusted() || !CFMachPortIsValid(t) || !CGEvent.tapIsEnabled(tap: t) else { return }
        CGEvent.tapEnable(tap: t, enable: false)
        if let src = tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes) }
        CFMachPortInvalidate(t)
        tap = nil; tapSource = nil; forget()
        handler.cancelRecording()  // without a tap nothing could finish or cancel the recording
        refreshTitle(); SettingsModel.shared.refresh()
        return
    }
    guard AXIsProcessTrusted(),  // else a tap made with Input Monitoring alone would be dropped again next second
          let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                    eventsOfInterest: CGEventMask(mask), callback: callback, userInfo: nil) else { return }
    tap = t; tapSource = CFMachPortCreateRunLoopSource(nil, t, 0); refreshTitle(); SettingsModel.shared.refresh()
    CFRunLoopAddSource(CFRunLoopGetMain(), tapSource, .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
}
watchdog.tolerance = 0.5  // lets macOS batch the wakeups

// The word being typed is over when another app takes focus without a click (swipe between Spaces, Mission Control,
// a dialog popping up), after sleep, or when this user session comes back: forget it, and any half-pressed hotkey.
let ws = NSWorkspace.shared.notificationCenter
for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
    ws.addObserver(forName: name, object: nil, queue: .main) { _ in forget() }
}
app.run()
