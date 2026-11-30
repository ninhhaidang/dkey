import Cocoa

// Standalone menu-bar app: a CGEventTap watches key presses, feeds the current word to telex(),
// and replaces what was typed with backspaces + the Vietnamese text (same trick as EVKey).
// shortcut: Backspace just ends the word (no undo inside a word); upgrade if that annoys.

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
    return (CGEventFlags([.maskControl, .maskAlternate]).rawValue, 49, "Space")
}()
var recording = false
UserDefaults.standard.register(defaults: ["oldTone": true])  // hòa, thủy unless the user chose otherwise
oldToneStyle = UserDefaults.standard.bool(forKey: "oldTone")
bracketKeys = UserDefaults.standard.bool(forKey: "bracketKeys")
var lastWord = "", afterSpace = false  // word just ended by a space: Backspace over that space reopens it
var settingsWindow: NSWindow?
var peak: UInt64 = 0, dirty = false  // modifiers seen in the current press; dirty = a normal key was hit meanwhile
let hotkeyLabel = NSTextField(labelWithString: ""), hotkeyButton = NSButton()

func symbols(_ m: UInt64) -> String {
    let f = CGEventFlags(rawValue: m)
    return (f.contains(.maskControl) ? "⌃" : "") + (f.contains(.maskAlternate) ? "⌥" : "")
        + (f.contains(.maskShift) ? "⇧" : "") + (f.contains(.maskCommand) ? "⌘" : "")
}
func refreshHotkeyItem() {
    hotkeyLabel.stringValue = symbols(hotkey.mods) + hotkey.label
    hotkeyButton.title = recording ? "Nhấn tổ hợp phím… (Esc để huỷ)" : "Đổi…"
}
func saveHotkey(mods: UInt64, key: Int64, label: String) {
    hotkey = (mods, key, label); recording = false
    UserDefaults.standard.set(["mods": Int(mods), "key": Int(key), "label": label], forKey: "hotkey")
    refreshHotkeyItem(); refreshTitle()
}

func reset() { raw = ""; shown = "" }
func refreshTitle() {  // "!" = no permission yet, "⌨" = waiting for a new hotkey
    status.button?.title = tap == nil ? "!" : recording ? "⌨" : (enabled ? "V" : "E")
}
func toggle() { enabled.toggle(); reset(); refreshTitle() }

func send(backspaces: Int, text: String) {
    let src = CGEventSource(stateID: .privateState)
    func post(_ e: CGEvent?) {
        e?.setIntegerValueField(.eventSourceUserData, value: marker)
        e?.post(tap: .cgSessionEventTap)
    }
    for _ in 0..<backspaces { for down in [true, false] { post(CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)) } }
    let chars = Array(text.utf16)
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
        e?.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: chars)
        post(e)
    }
}

let callback: CGEventTapCallBack = { _, type, event, _ in
    let pass = Unmanaged.passUnretained(event)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        return pass
    }
    if event.getIntegerValueField(.eventSourceUserData) == marker { return pass }
    let flags = event.flags
    let mods = flags.rawValue & relevant.rawValue

    if type == .flagsChanged {  // modifier-only hotkeys fire on release, if no other key was pressed meanwhile
        if mods != 0 {
            if peak == 0 { dirty = false }
            peak |= mods
        } else {
            if peak != 0, !dirty {
                if recording { saveHotkey(mods: peak, key: -1, label: "") }
                else if hotkey.key == -1, peak == hotkey.mods { toggle() }
            }
            peak = 0; dirty = false
        }
        return pass
    }
    if type != .keyDown { reset(); afterSpace = false; return pass }  // mouse click moves the caret: word is over
    dirty = true

    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if recording {
        if code == 53 { recording = false; refreshTitle(); refreshHotkeyItem() }  // Esc cancels
        else if mods != 0 {
            var l = [UniChar](repeating: 0, count: 4), n = 0
            event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &l)
            let label = code == 49 ? "Space" : n > 0 ? String(utf16CodeUnits: l, count: n).uppercased() : "key\(code)"
            saveHotkey(mods: mods, key: code, label: label)
        }
        return nil  // swallow everything while recording
    }
    if code == hotkey.key, mods == hotkey.mods { toggle(); return nil }
    guard enabled else { return pass }
    if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty { reset(); afterSpace = false; return pass }
    if code == 49 {
        if raw.isEmpty { afterSpace = false } else { lastWord = raw; afterSpace = true }
        reset(); return pass
    }
    if code == 51 {
        if raw.isEmpty, afterSpace { raw = lastWord; shown = telex(raw) } else { reset() }
        afterSpace = false; return pass
    }
    afterSpace = false

    var buf = [UniChar](repeating: 0, count: 4)
    var n = 0
    event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &buf)
    guard n == 1, let s = Unicode.Scalar(buf[0]), s.isASCII, Character(s).isLetter || (bracketKeys && "[]{}".contains(Character(s))) else { reset(); return pass }

    raw.append(Character(s))
    let new = telex(raw)
    if new == shown + String(Character(s)) { shown = new; return pass }  // nothing to rewrite
    send(backspaces: shown.count, text: new)
    shown = new
    return nil
}

final class Handler: NSObject {
    @objc func toggleItem() { toggle() }
    @objc func recordHotkey() { recording = true; peak = 0; dirty = false; refreshTitle(); refreshHotkeyItem() }
    @objc func setToneStyle(_ sender: NSButton) {
        oldToneStyle = sender.state == .on
        UserDefaults.standard.set(oldToneStyle, forKey: "oldTone")
    }
    @objc func setBracketKeys(_ sender: NSButton) {
        bracketKeys = sender.state == .on
        UserDefaults.standard.set(bracketKeys, forKey: "bracketKeys")
    }
    @objc func openSettings() {
        if settingsWindow == nil {
            hotkeyButton.bezelStyle = .rounded
            hotkeyButton.target = self
            hotkeyButton.action = #selector(recordHotkey)
            refreshHotkeyItem()
            let row = NSStackView(views: [NSTextField(labelWithString: "Phím chuyển ngôn ngữ:"), hotkeyLabel, hotkeyButton])
            row.spacing = 12
            let tone = NSButton(checkboxWithTitle: "Dấu kiểu cũ: hòa, thủy, ngụy (bỏ chọn để dùng kiểu mới: hoà, thuỷ, nguỵ)",
                                target: self, action: #selector(setToneStyle(_:)))
            tone.state = oldToneStyle ? .on : .off
            let bracket = NSButton(checkboxWithTitle: "Gõ [ thành ơ, ] thành ư",
                                   target: self, action: #selector(setBracketKeys(_:)))
            bracket.state = bracketKeys ? .on : .off
            let col = NSStackView(views: [row, tone, bracket])
            col.orientation = .vertical
            col.alignment = .leading
            col.spacing = 16
            col.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: col.fittingSize), styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
            w.title = "dKey – Cài đặt"
            w.contentView = col
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    // Left click toggles the language; right click opens the menu.
    @objc func statusClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            status.menu = menu
            status.button?.performClick(nil)  // pops the menu up under the icon
            status.menu = nil                 // so the next left click reaches statusClick again
        } else { toggle() }
    }
}
let handler = Handler()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let menu = NSMenu()
func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
    let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
    i.target = handler
    return i
}
menu.addItem(item("Chuyển ngôn ngữ", #selector(Handler.toggleItem)))

menu.addItem(item("Cài đặt…", #selector(Handler.openSettings)))

menu.addItem(.separator())
let quitItem = NSMenuItem(title: "Thoát", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
menu.addItem(quitItem)

status.button?.target = handler
status.button?.action = #selector(Handler.statusClick)
status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
refreshTitle()

// Ask for Accessibility, then keep retrying until the user grants it (no relaunch needed).
_ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
_ = CGRequestListenEventAccess()
let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.rightMouseDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
    guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                    eventsOfInterest: CGEventMask(mask), callback: callback, userInfo: nil) else { return }
    tap = t; refreshTitle()
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    timer.invalidate()
}
app.run()
