import Cocoa

// Standalone menu-bar app: a CGEventTap watches key presses, feeds the current word to telex(),
// and replaces what was typed with backspaces + the Vietnamese text (same trick as EVKey).
// shortcut: Backspace just ends the word (no undo inside a word); upgrade if that annoys.

let marker: Int64 = 0x564E  // tags our own synthetic events so the tap ignores them
var enabled = true
var raw = "", shown = ""
var tap: CFMachPort?
let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

func reset() { raw = ""; shown = "" }
func refreshTitle() { status.button?.title = enabled ? "V" : "E" }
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
    if type != .keyDown { reset(); return pass }  // mouse click moves the caret: word is over

    let flags = event.flags
    if event.getIntegerValueField(.keyboardEventKeycode) == 49, flags.contains(.maskControl), flags.contains(.maskAlternate) {
        toggle(); return nil  // ⌃⌥Space
    }
    guard enabled else { return pass }
    if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty { reset(); return pass }

    var buf = [UniChar](repeating: 0, count: 4)
    var n = 0
    event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &buf)
    guard n == 1, let s = Unicode.Scalar(buf[0]), s.isASCII, Character(s).isLetter else { reset(); return pass }

    raw.append(Character(s))
    let new = telex(raw)
    if new == shown + String(Character(s)) { shown = new; return pass }  // nothing to rewrite
    send(backspaces: shown.count, text: new)
    shown = new
    return nil
}

final class Handler: NSObject { @objc func toggleItem() { toggle() } }
let handler = Handler()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let menu = NSMenu()
let toggleItem = NSMenuItem(title: "Bật/tắt tiếng Việt (⌃⌥Space)", action: #selector(Handler.toggleItem), keyEquivalent: "")
toggleItem.target = handler
menu.addItem(toggleItem)
menu.addItem(NSMenuItem(title: "Thoát", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
status.menu = menu
refreshTitle()

// Ask for Accessibility, then keep retrying until the user grants it (no relaunch needed).
_ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.rightMouseDown.rawValue)
Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
    guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                    eventsOfInterest: CGEventMask(mask), callback: callback, userInfo: nil) else { return }
    tap = t
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    timer.invalidate()
}
app.run()
