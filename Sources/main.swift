import Cocoa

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
    return (CGEventFlags([.maskControl, .maskAlternate]).rawValue, 49, "Space")
}()
var recording = false
UserDefaults.standard.register(defaults: ["oldTone": true, "restoreWords": true, "fixAutocomplete": true])  // hòa, thủy unless the user chose otherwise
oldToneStyle = UserDefaults.standard.bool(forKey: "oldTone")
bracketKeys = UserDefaults.standard.bool(forKey: "bracketKeys")
var restoreWords = UserDefaults.standard.bool(forKey: "restoreWords")
var fixAutocomplete = UserDefaults.standard.bool(forKey: "fixAutocomplete")
let endCodes: Set<Int64> = [49, 36, 76, 48, 53, 123, 124, 125, 126]  // space, return, enter, tab, esc, arrows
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
func letterImage(_ letter: String, filled: Bool) -> NSImage {
    let img = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { r in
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
        : letterImage(enabled ? "V" : "E", filled: enabled)
    b.image?.isTemplate = true
    b.setAccessibilityLabel("dKey: " + name)
    if recording, blinkTimer == nil {
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            status.button?.alphaValue = status.button?.alphaValue == 1 ? 0.25 : 1
        }
    } else if !recording { blinkTimer?.invalidate(); blinkTimer = nil; b.alphaValue = 1 }
}
func toggle() { enabled.toggle(); reset(); refreshTitle() }

func send(backspaces: Int, text: String) {
    let src = CGEventSource(stateID: .privateState)
    func post(_ e: CGEvent?) {
        e?.setIntegerValueField(.eventSourceUserData, value: marker)
        e?.post(tap: .cgSessionEventTap)
    }
    func type(_ t: String) {
        let chars = Array(t.utf16)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
            e?.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: chars)
            post(e)
        }
    }
    var n = backspaces
    if n > 0, fixAutocomplete { type("\u{202F}"); n += 1 }  // drops the selected autocomplete suggestion before deleting
    for _ in 0..<n { for down in [true, false] { post(CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)) } }
    type(text)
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
    var buf = [UniChar](repeating: 0, count: 4)
    var n = 0
    event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &buf)
    if code == 51 {
        if !shown.isEmpty {  // rebuild raw from what is left so tone keys keep working
            let s = String(shown.dropLast()), r = rawKeys(s)
            if !s.isEmpty, !r.isEmpty, telex(r) == s { raw = r; shown = s } else { reset() }
        } else if raw.isEmpty, afterSpace { raw = lastWord; shown = telex(raw) } else { reset() }
        afterSpace = false; return pass
    }
    let punct = n == 1 && (".,;:!?'\"()/\\-=`".utf16.contains(buf[0]) || (!bracketKeys && "[]".utf16.contains(buf[0])))
    if endCodes.contains(code) || punct {
        let restore = restoreWords && !raw.isEmpty && shouldRestore(raw)
        afterSpace = code == 49 && !raw.isEmpty && !restore  // a restored word shows raw, so Backspace must not reopen it
        if afterSpace { lastWord = raw }
        if restore, let copy = event.copy() {
            send(backspaces: shown.count, text: raw)
            copy.setIntegerValueField(.eventSourceUserData, value: marker)
            copy.post(tap: .cgSessionEventTap)  // after the text, so the order is backspaces, raw, key
            reset(); return nil
        }
        reset(); return pass
    }
    afterSpace = false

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
    @objc func setRestoreWords(_ sender: NSButton) {
        restoreWords = sender.state == .on
        UserDefaults.standard.set(restoreWords, forKey: "restoreWords")
    }
    @objc func setFixAutocomplete(_ sender: NSButton) {
        fixAutocomplete = sender.state == .on
        UserDefaults.standard.set(fixAutocomplete, forKey: "fixAutocomplete")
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
            let restore = NSButton(checkboxWithTitle: "Tự khôi phục từ không phải tiếng Việt khi kết thúc từ (window, google)",
                                   target: self, action: #selector(setRestoreWords(_:)))
            restore.state = restoreWords ? .on : .off
            let auto = NSButton(checkboxWithTitle: "Sửa lỗi gợi ý tự điền (trình duyệt, Excel…)",
                                target: self, action: #selector(setFixAutocomplete(_:)))
            auto.state = fixAutocomplete ? .on : .off
            let col = NSStackView(views: [row, tone, bracket, restore, auto])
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
    @objc func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    // Left click toggles the language; right click opens the menu, rebuilt so state/hotkey/permission are current.
    @objc func statusClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            status.menu = buildMenu()
            status.button?.performClick(nil)  // pops the menu up under the icon
            status.menu = nil                 // so the next left click reaches statusClick again
        } else { toggle() }
    }
}
let handler = Handler()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

func item(_ title: String, _ action: Selector, key: String = "", target: AnyObject? = handler) -> NSMenuItem {
    let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
    i.target = target
    return i
}
func buildMenu() -> NSMenu {
    let m = NSMenu()
    if tap == nil {
        m.addItem(item("Cấp quyền Trợ năng…", #selector(Handler.openAccessibility)))
        let note = NSMenuItem(title: "dKey cần quyền này để đọc phím bạn gõ.", action: nil, keyEquivalent: "")
        note.isEnabled = false
        note.attributedTitle = NSAttributedString(string: note.title, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        m.addItem(note)
        m.addItem(.separator())
    }
    let vi = item("Tiếng Việt", #selector(Handler.toggleItem))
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
    m.addItem(item("Cài đặt…", #selector(Handler.openSettings), key: ","))
    m.addItem(.separator())
    m.addItem(item("Thoát dKey", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))
    return m
}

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
