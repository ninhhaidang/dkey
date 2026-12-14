import Cocoa
import SwiftUI
import Sparkle

// Standalone native macOS menu-bar IME: a CGEventTap watches key presses, feeds the current word to the pure
// Vietnamese engine (Telex / VNI / Simple Telex 1 & 2 / Telex + VNI), and replaces text with per-app autocomplete
// workarounds (Spotlight AX, Chromium, Safari/Firefox/Rider, Excel).

let marker: Int64 = 0x564E  // tags our own synthetic events so the tap ignores them
var enabled = true
var raw = "", shown = ""
var tap: CFMachPort?
let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

// Hotkey binding: key -1 = modifier-only tap (e.g. ⌃⇧), key -2 = disabled.
struct HotkeyBinding: Equatable {
    var mods: UInt64
    var key: Int64
    var label: String
    var isEnabled: Bool { key != -2 }
    var isModOnly: Bool { key == -1 && mods != 0 }
}

let relevant: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
func loadHotkey(key: String, defaultBinding: HotkeyBinding) -> HotkeyBinding {
    if let d = UserDefaults.standard.dictionary(forKey: key), let m = d["mods"] as? Int, let k = d["key"] as? Int {
        return HotkeyBinding(mods: UInt64(m), key: Int64(k), label: d["label"] as? String ?? "")
    }
    return defaultBinding
}
func persistHotkey(_ b: HotkeyBinding, key: String) {
    UserDefaults.standard.set(["mods": Int(b.mods), "key": Int(b.key), "label": b.label], forKey: key)
}

var hotkey = loadHotkey(key: "hotkey", defaultBinding: HotkeyBinding(mods: CGEventFlags([.maskControl, .maskShift]).rawValue, key: -1, label: ""))
var restoreHotkey = loadHotkey(key: "restoreHotkey", defaultBinding: HotkeyBinding(mods: 0, key: 53, label: "Esc"))

enum RecordTarget { case toggle, restore }
var recordingTarget: RecordTarget? = nil

// EVKey-aligned defaults (UserDefaults.register only fills keys not already saved by the user).
UserDefaults.standard.register(defaults: [
    "inputMethod": InputMethod.telex.rawValue,
    "oldTone": false,             // EVKey default: kiểu mới (hoà, thuỷ)
    "freeMark": true,             // EVKey default: đặt dấu tự do
    "spellCheck": true,           // EVKey default: kiểm tra chính tả
    "allowFjwz": false,           // Cho phép f, j, w, z làm phụ âm đầu
    "bracketKeys": true,          // EVKey Telex default: [ -> ơ, ] -> ư
    "restoreWords": true,         // Tự khôi phục từ tiếng Anh sai chính tả
    "autoCapitalize": false,      // Tự viết hoa sau Enter, . ! ?
    "enableMacro": false,         // Bật gõ tắt
    "alwaysMacro": false,         // Cho phép gõ tắt ngay cả khi tắt tiếng Việt
    "fixAutocomplete": true,      // Sửa lỗi gợi ý tự điền theo từng app + Spotlight AX
    "chromeShiftLeft": false,     // false: U+202F (kiểu 2), true: Shift+Left (kiểu 1)
    "smartSwitch": true,          // Tự động nhớ Việt / Anh theo từng ứng dụng
    "excludeEnabled": false,      // Loại trừ ứng dụng theo danh sách
    "switchSound": false,         // Âm thanh khi chuyển Việt / Anh
])

func syncDefaultsToEngine() {
    let ud = UserDefaults.standard
    inputMethod = InputMethod(rawValue: ud.string(forKey: "inputMethod") ?? "") ?? .telex
    oldToneStyle = ud.bool(forKey: "oldTone")
    freeMark = ud.bool(forKey: "freeMark")
    spellCheck = ud.bool(forKey: "spellCheck")
    allowFjwz = ud.bool(forKey: "allowFjwz")
    bracketKeys = ud.bool(forKey: "bracketKeys")
    restoreWords = ud.bool(forKey: "restoreWords")
    autoCapitalize = ud.bool(forKey: "autoCapitalize")
    enableMacro = ud.bool(forKey: "enableMacro")
    alwaysMacro = ud.bool(forKey: "alwaysMacro")
    fixAutocomplete = ud.bool(forKey: "fixAutocomplete")
    chromeShiftLeft = ud.bool(forKey: "chromeShiftLeft")
    AppRules.shared.smartSwitch = ud.bool(forKey: "smartSwitch")
    AppRules.shared.excludeEnabled = ud.bool(forKey: "excludeEnabled")
    switchSound = ud.bool(forKey: "switchSound")
}

var restoreWords = true
var autoCapitalize = false
var enableMacro = false
var alwaysMacro = false
var fixAutocomplete = true
var chromeShiftLeft = false
var switchSound = false
syncDefaultsToEngine()

let endCodes: Set<Int64> = [49, 36, 76, 48, 53, 123, 124, 125, 126]  // space, return, enter, tab, esc, arrows
// Previous words separated by spaces/punctuation (up to 16): Backspace through the current word and across
// separators reopens earlier words (toan, ⌫⌫ s = toán; chao ban ⌫⌫⌫⌫ f = chào), including restored words.
struct WordEntry { var raw: String; var shown: String; var trail: Int; var sep: String }
var history: [WordEntry] = []
var keepRaw = false  // the reopened/restored word stays raw while it would still be restored
var sentenceEnded = false  // saw '.', '!', '?' for autoCapitalize
var capNext = false        // capitalize next lowercase ASCII letter

var settingsWindow: NSWindow?
var peak: UInt64 = 0, dirty = false  // recording: modifiers seen in the current press; dirty = a normal key was hit meanwhile
var modTap = ModTap()
var restoreModTap = ModTap()

func currentBundleID() -> String { NSWorkspace.shared.frontmostApplication?.bundleIdentifier?.lowercased() ?? "" }
var activeBundleID = currentBundleID()
var isCurrentAppExcluded: Bool { AppRules.shared.isExcluded(activeBundleID) && spotlightPID() == nil }
var isEffectiveVietnamese: Bool { enabled && !isCurrentAppExcluded }

func symbols(_ m: UInt64) -> String {
    let f = CGEventFlags(rawValue: m)
    return (f.contains(.maskControl) ? "⌃" : "") + (f.contains(.maskAlternate) ? "⌥" : "")
        + (f.contains(.maskShift) ? "⇧" : "") + (f.contains(.maskCommand) ? "⌘" : "")
}
func bindingText(_ b: HotkeyBinding) -> String {
    guard b.isEnabled else { return "Tắt" }
    return symbols(b.mods) + b.label
}
func saveHotkey(_ b: HotkeyBinding, for target: RecordTarget) {
    switch target {
    case .toggle:
        hotkey = b; persistHotkey(b, key: "hotkey")
    case .restore:
        restoreHotkey = b; persistHotkey(b, key: "restoreHotkey")
    }
    recordingTarget = nil
    SettingsModel.shared.refresh(); refreshTitle()
}

func reset() { raw = ""; shown = ""; keepRaw = false }
func clearContext() { reset(); history.removeAll(); sentenceEnded = false; capNext = false }
// The word on screen is no longer ours (tap was off, focus moved): forget it and any half-pressed hotkey. Modifiers still
// held stay known, so releasing them after ⌃⇧⌥-switching apps is not read as a ⌃⇧ tap.
func forget() {
    clearContext()
    let held = CGEventSource.flagsState(.combinedSessionState).rawValue & relevant.rawValue
    modTap = ModTap(prev: held)
    restoreModTap = ModTap(prev: held)
}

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
// Secure Input (a focused password field, or an app that never released it) hides every key from the tap: nothing can be
// converted, in any app. macOS only says which process holds it; the watchdog polls it.
var secureInputPID: pid_t?
func readSecureInputPID() -> pid_t? {
    (CGSessionCopyCurrentDictionary() as? [String: Any])?["kCGSSessionSecureInputPID"].flatMap { $0 as? Int }.map { pid_t($0) }
}
func secureInputHolderName() -> String {
    guard let pid = secureInputPID else { return "" }
    return NSRunningApplication(processIdentifier: pid)?.localizedName ?? "tiến trình \(pid)"
}

var blinkTimer: Timer?
func refreshTitle() {  // warning triangle = no permission yet; lock = Secure Input; V/E box blinks while waiting for a new hotkey
    guard let b = status.button else { return }
    let excluded = AppRules.shared.isExcluded(activeBundleID)
    let activeV = enabled && !excluded
    let locked = tap != nil && secureInputPID != nil
    let name = tap == nil ? "cần quyền Trợ năng" : locked ? "Secure Input đang bật" : excluded ? "Đã loại trừ ứng dụng" : activeV ? "Tiếng Việt" : "English"
    b.image = tap == nil ? NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        : locked ? NSImage(systemSymbolName: "lock.fill", accessibilityDescription: nil)
        : letterImage(activeV ? "V" : "E", filled: activeV, dot: pendingUpdate != nil)
    b.toolTip = locked ? "Secure Input đang bật (\(secureInputHolderName())): dKey không đọc được phím" : nil
    b.image?.isTemplate = true
    b.setAccessibilityLabel("dKey: " + name)
    if recordingTarget != nil, blinkTimer == nil {
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            status.button?.alphaValue = status.button?.alphaValue == 1 ? 0.25 : 1
        }
    } else if recordingTarget == nil { blinkTimer?.invalidate(); blinkTimer = nil; b.alphaValue = 1 }
}

func toggle() {
    if isCurrentAppExcluded { return }
    enabled.toggle()
    AppRules.shared.recordToggle(bundleID: activeBundleID, enabled: enabled)
    clearContext()
    if switchSound { NSSound(named: NSSound.Name(enabled ? "Tink" : "Pop"))?.play() }
    refreshTitle()
}

func handleAppSwitch(to bundleID: String) {
    forget()
    activeBundleID = bundleID
    if let remembered = AppRules.shared.stateForApp(bundleID), remembered != enabled {
        enabled = remembered
    }
    refreshTitle()
    SettingsModel.shared.refresh()
}

// Spotlight is an overlay panel, not frontmostApplication; detect via on-screen window list (cached 100ms).
var spotlightCache: (time: CFAbsoluteTime, pid: pid_t?) = (0, nil)
func spotlightPID() -> pid_t? {
    let now = CFAbsoluteTimeGetCurrent()
    if now - spotlightCache.time < 0.1 { return spotlightCache.pid }
    var pid: pid_t?
    if let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
        for w in list {
            guard (w[kCGWindowOwnerName as String] as? String) == "Spotlight",
                  let b = w[kCGWindowBounds as String] as? [String: Any],
                  let width = (b["Width"] as? NSNumber)?.doubleValue,
                  let height = (b["Height"] as? NSNumber)?.doubleValue,
                  width > 80, height > 20,
                  let p = (w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value else { continue }
            pid = p; break
        }
    }
    spotlightCache = (now, pid)
    return pid
}

let axSystemWide: AXUIElement = {
    let el = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(el, 0.05)
    return el
}()

func asciiFold(_ s: String) -> String {
    String(s.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.compactMap { u -> Character? in
        if u.value >= 0x61 && u.value <= 0x7A { return Character(u) }
        if u.value == 0x111 { return "d" }
        return nil
    })
}

enum SpotlightResult { case notFocused, replaced, fallback }
// Direct AX replacement for Spotlight: avoids fighting Spotlight's inline autocomplete with Backspaces.
// Retries briefly (<= 6ms) so preceding passed-through keystrokes settle in Spotlight's AXValue.
func trySpotlightAXReplace(pid spotPid: pid_t, oldSuffix: String, newSuffix: String) -> SpotlightResult {
    var focusedRef: CFTypeRef?
    guard AXUIElementCopyAttributeValue(axSystemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
          let focusedObj = focusedRef, CFGetTypeID(focusedObj) == AXUIElementGetTypeID() else { return .fallback }
    let focused = focusedObj as! AXUIElement
    var focusedPid: pid_t = 0
    if AXUIElementGetPid(focused, &focusedPid) == .success, focusedPid != spotPid { return .notFocused }
    let oldLen = oldSuffix.utf16.count
    guard oldLen > 0, oldLen <= 31 else { return .fallback }
    AXUIElementSetMessagingTimeout(focused, 0.05)
    let wantNFC = oldSuffix.precomposedStringWithCanonicalMapping
    let wantFold = asciiFold(wantNFC)
    for attempt in 0..<20 {
        if attempt > 0 { usleep(300) }
        var valRef: CFTypeRef?, rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused, kAXValueAttribute as CFString, &valRef) == .success,
              let val = valRef as? NSString,
              AXUIElementCopyAttributeValue(focused, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeObj = rangeRef, CFGetTypeID(rangeObj) == AXValueGetTypeID() else { continue }
        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(rangeObj as! AXValue, .cfRange, &range),
              range.location >= oldLen, range.location <= val.length else { continue }
        let start = range.location - oldLen
        let existing = val.substring(with: NSRange(location: start, length: oldLen))
        guard existing.precomposedStringWithCanonicalMapping == wantNFC
                || (!wantFold.isEmpty && asciiFold(existing) == wantFold) else { continue }
        let replaceLen = min(oldLen + max(0, range.length), val.length - start)
        let updated = val.replacingCharacters(in: NSRange(location: start, length: replaceLen), with: newSuffix)
        guard AXUIElementSetAttributeValue(focused, kAXValueAttribute as CFString, updated as CFString) == .success else { return .fallback }
        var newRange = CFRange(location: start + newSuffix.utf16.count, length: 0)
        if let newRangeVal = AXValueCreate(.cfRange, &newRange) {
            AXUIElementSetAttributeValue(focused, kAXSelectedTextRangeAttribute as CFString, newRangeVal)
        }
        return .replaced
    }
    return .fallback
}

// Posted through the tap proxy: inserted right after the key being handled, so a key typed fast and already queued
// (e.g. "p" right after the "s" of "tieesp") can't reach the app before our edit ("ttiế" bug).
// One source for the whole run: every new .privateState source maps memory macOS never frees (noted by xkey, ~70 MB/day).
let src = CGEventSource(stateID: .privateState)
func postEvent(_ proxy: CGEventTapProxy, _ e: CGEvent?) {
    e?.setIntegerValueField(.eventSourceUserData, value: marker)
    e?.tapPostEvent(proxy)
}
func typeUnicode(_ proxy: CGEventTapProxy, _ t: String) {
    // A CGEvent carries at most 20 UTF-16 units; longer text (a restored long word or macro) is cut off, so send in pieces.
    let all = Array(t.utf16)
    for start in stride(from: 0, to: all.count, by: 20) {
        let chars = Array(all[start..<min(start + 20, all.count)])
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
            e?.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: chars)
            postEvent(proxy, e)
        }
    }
}
func sendShiftLeft(_ proxy: CGEventTapProxy, count: Int) {
    for _ in 0..<count {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: 123, keyDown: down)
            e?.flags = .maskShift
            postEvent(proxy, e)
        }
    }
}
func send(_ proxy: CGEventTapProxy, backspaces: Int, text: String) {
    var n = backspaces
    if n > 0, fixAutocomplete {
        switch autocompleteFix(for: activeBundleID, chromeShiftLeft: chromeShiftLeft) {
        case .nbsp:
            typeUnicode(proxy, "\u{202F}"); n += 1  // Chromium address bar (mode 2)
        case .shiftLeft:
            sendShiftLeft(proxy, count: 1)  // Chromium address bar (mode 1): 1 selected + n Backspaces deletes n chars
        case .zwnj:
            typeUnicode(proxy, "\u{200C}"); n += 1  // Safari, Firefox, Zen, Orion, Opera, Rider
        case .quote:
            var q: [UniChar] = [0x27]  // Excel ignores zero-width/NBSP in cell autocomplete
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: src, virtualKey: 39, keyDown: down)
                e?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &q)
                postEvent(proxy, e)
            }
            n += 1
        case .none:
            break
        }
    }
    for _ in 0..<n { for down in [true, false] { postEvent(proxy, CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)) } }
    typeUnicode(proxy, text)
}
func sendSpotlightFallback(_ proxy: CGEventTapProxy, backspaces: Int, text: String) {
    sendShiftLeft(proxy, count: backspaces)
    if text.isEmpty {
        for down in [true, false] { postEvent(proxy, CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)) }
    } else {
        typeUnicode(proxy, text)
    }
}
func replace(_ proxy: CGEventTapProxy, from old: String, to new: String) {
    let a = Array(old), b = Array(new)
    var k = 0
    while k < a.count, k < b.count, a[k] == b[k] { k += 1 }
    let oldSuffix = String(a[k...]), newSuffix = String(b[k...])
    if fixAutocomplete, !oldSuffix.isEmpty, let spotPid = spotlightPID() {
        switch trySpotlightAXReplace(pid: spotPid, oldSuffix: oldSuffix, newSuffix: newSuffix) {
        case .replaced: return
        case .fallback: sendSpotlightFallback(proxy, backspaces: a.count - k, text: newSuffix); return
        case .notFocused: break
        }
    }
    send(proxy, backspaces: a.count - k, text: newSuffix)
}

// Manual word restore (EVKey RKey): reverts the current word (test -> tét -> test) or the word right before
// a trailing space/punctuation (tét  -> test ). Returns true if something was actually restored.
func tryManualRestore(_ proxy: CGEventTapProxy) -> Bool {
    if !raw.isEmpty, shown != raw {
        replace(proxy, from: shown, to: raw)
        shown = raw; keepRaw = true
        return true
    }
    if raw.isEmpty, let last = history.last, last.trail == 1, !last.sep.isEmpty, last.shown != last.raw {
        replace(proxy, from: last.shown + last.sep, to: last.raw + last.sep)
        history[history.count - 1].shown = last.raw
        return true
    }
    return false
}

func updateSentenceState(code: Int64, punctChar: Character?) {
    if code == 36 || code == 76 {  // Return / Enter
        capNext = autoCapitalize; sentenceEnded = false
    } else if let p = punctChar, ".!?".contains(p) {
        sentenceEnded = autoCapitalize; capNext = false
    } else if code == 49 {  // Space
        if sentenceEnded { capNext = autoCapitalize; sentenceEnded = false }
    } else {
        sentenceEnded = false; capNext = false
    }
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
        if recordingTarget == nil {
            if modTap.flags(mods, target: hotkey.isModOnly ? hotkey.mods : 0) { toggle() }
            if restoreModTap.flags(mods, target: restoreHotkey.isModOnly ? restoreHotkey.mods : 0), isEffectiveVietnamese {
                _ = tryManualRestore(proxy)
            }
        }
        if mods != 0 {  // recording: save the whole combo once every modifier is up
            if peak == 0 { dirty = false }
            peak |= mods
        } else {
            if peak != 0, !dirty, let target = recordingTarget {
                saveHotkey(HotkeyBinding(mods: peak, key: -1, label: ""), for: target)
            }
            peak = 0; dirty = false
        }
        return pass
    }
    // mouse click moves the caret: word is over; it also cancels a ⌃⇧ press in progress (⌃⇧-click is not the hotkey)
    if type != .keyDown { dirty = true; modTap.key(); restoreModTap.key(); clearContext(); return pass }
    dirty = true; modTap.key(); restoreModTap.key()

    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if let target = recordingTarget {
        if code == 53 { handler.cancelRecording() }  // Esc cancels
        else if mods != 0 || target == .restore {
            var l = [UniChar](repeating: 0, count: 4), n = 0
            event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &l)
            let label = code == 49 ? "Space" : code == 53 ? "Esc" : n > 0 ? String(utf16CodeUnits: l, count: n).uppercased() : "key\(code)"
            saveHotkey(HotkeyBinding(mods: mods, key: code, label: label), for: target)
        }
        return nil  // swallow everything while recording
    }
    if hotkey.isEnabled, !hotkey.isModOnly, code == hotkey.key, mods == hotkey.mods {  // holding the combo toggles once
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { toggle() }
        return nil
    }
    if restoreHotkey.isEnabled, !restoreHotkey.isModOnly, code == restoreHotkey.key, mods == restoreHotkey.mods, isEffectiveVietnamese {
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0, tryManualRestore(proxy) { return nil }
        if mods != 0 { return nil }  // dedicated modified shortcut stays swallowed; bare Esc passes through when nothing to restore
    }

    let vietnamese = isEffectiveVietnamese
    let macroOnlyMode = !vietnamese && enableMacro && alwaysMacro && !isCurrentAppExcluded
    guard vietnamese || macroOnlyMode else { return pass }

    if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty { clearContext(); return pass }
    // Holding a key down (autorepeat) should repeat cleanly without Telex transforms or Backspace flicker.
    if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { clearContext(); return pass }
    bracketCaps = flags.contains(.maskAlphaShift)

    var buf = [UniChar](repeating: 0, count: 4)
    var n = 0
    event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &n, unicodeString: &buf)

    // English-mode macro tracking (EVKey "Vẫn cho phép gõ tắt khi tắt tiếng Việt").
    if macroOnlyMode {
        if code == 51 {
            if !raw.isEmpty { raw.removeLast(); shown = raw }
            return pass
        }
        let punct = n == 1 && buf[0] > 32 && buf[0] < 127 && !Character(Unicode.Scalar(buf[0])!).isLetter
        if endCodes.contains(code) || punct {
            let triggersMacro = code == 49 || code == 36 || code == 76 || code == 48 || punct
            if triggersMacro, !raw.isEmpty, let expanded = MacroStore.shared.expand(raw: raw, shown: raw), let copy = event.copy() {
                replace(proxy, from: raw, to: expanded)
                copy.setIntegerValueField(.eventSourceUserData, value: marker)
                copy.tapPostEvent(proxy)
                reset(); return nil
            }
            reset(); return pass
        }
        if n == 1, let s = Unicode.Scalar(buf[0]), s.isASCII, Character(s).isLetter {
            raw.append(Character(s)); shown = raw
        } else { reset() }
        return pass
    }

    if code == 51 {
        sentenceEnded = false; capNext = false
        // shown == raw while keepRaw. Backspace never converts (text ␣ ⌫⌫ = tex, not tẽ); the next letter does (khoongd ⌫ g = không)
        if keepRaw, !raw.isEmpty {
            raw.removeLast(); shown = raw
            if raw.isEmpty { keepRaw = false }
            return pass
        }
        if !shown.isEmpty {  // rebuild raw from what is left so tone keys keep working
            let s = String(shown.dropLast()), r = rawKeys(s)
            if s.isEmpty { reset() }
            else if !r.isEmpty, telex(r) == s { raw = r; shown = s }
            else if let r = retone(s) {  // hoán ⌫ leaves hoá: show it as the engine would (hóa) so f gives hòa
                let t = telex(r)
                replace(proxy, from: shown, to: t)  // this Backspace is swallowed, so shown is still all on screen
                raw = r; shown = t
                return nil
            } else { reset(); history.removeAll() }
        } else if raw.isEmpty, !history.isEmpty {
            history[history.count - 1].trail -= 1
            if history[history.count - 1].trail == 0 {
                let w = history.removeLast()
                raw = w.raw; shown = w.shown; keepRaw = shown == raw && telex(raw) != raw
            }
            return pass
        } else { reset(); history.removeAll() }
        return pass
    }

    let isBracketKey = inputMethod.usesBrackets && n == 1 && "[]{}".utf16.contains(buf[0])
    let isVniDigit = inputMethod.usesVni && !raw.isEmpty && n == 1 && buf[0] >= 48 && buf[0] <= 57
    // any printed non-letter ends the word (window_size, user@mail, word1), except [ ] { } in Telex or 0-9 mid-word in VNI
    let punct = n == 1 && buf[0] > 32 && buf[0] < 127 && !Character(Unicode.Scalar(buf[0])!).isLetter && !isBracketKey && !isVniDigit
    if endCodes.contains(code) || punct {
        let punctChar: Character? = punct ? Character(Unicode.Scalar(buf[0])!) : nil
        let sepStr = code == 49 ? " " : punctChar.map { String($0) } ?? ""
        let triggersMacro = code == 49 || code == 36 || code == 76 || code == 48 || punct
        updateSentenceState(code: code, punctChar: punctChar)

        if enableMacro, triggersMacro, !raw.isEmpty, let expanded = MacroStore.shared.expand(raw: raw, shown: shown), let copy = event.copy() {
            replace(proxy, from: shown, to: expanded)
            copy.setIntegerValueField(.eventSourceUserData, value: marker)
            copy.tapPostEvent(proxy)
            history.removeAll()
            reset(); return nil
        }

        let restore = restoreWords && !raw.isEmpty && shouldRestore(raw)
        let prints = code == 49 || punct  // Return, Tab, Esc and arrows end the word for good
        if prints {
            if !raw.isEmpty {
                history.append(WordEntry(raw: raw, shown: restore ? raw : shown, trail: 1, sep: sepStr))
                if history.count > 16 { history.removeFirst() }
            } else if !history.isEmpty {
                history[history.count - 1].trail += 1
            }
        } else {
            history.removeAll()
        }
        if restore, let copy = event.copy() {
            replace(proxy, from: shown, to: raw)
            copy.setIntegerValueField(.eventSourceUserData, value: marker)
            copy.tapPostEvent(proxy)  // after the text, so the order is backspaces, raw, key
            reset(); return nil
        }
        reset(); return pass
    }

    guard n == 1, let s = Unicode.Scalar(buf[0]), s.isASCII,
          Character(s).isLetter || isBracketKey || isVniDigit else {
        clearContext(); return pass
    }

    let origChar = Character(s)
    var typedChar = origChar
    if raw.isEmpty, autoCapitalize, capNext, origChar.isLowercase {
        typedChar = Character(String(origChar).uppercased())
    }
    capNext = false; sentenceEnded = false

    raw.append(typedChar)
    if keepRaw, shouldRestore(raw) {
        shown = raw
        if typedChar != origChar { replace(proxy, from: String(shown.dropLast()), to: shown); return nil }
        return pass
    }
    keepRaw = false
    let new = telex(raw)
    if new == shown + String(origChar) { shown = new; return pass }  // nothing to rewrite
    replace(proxy, from: shown, to: new)
    shown = new
    return nil
}

var ctrlDown = false
final class Handler: NSObject, NSWindowDelegate {
    @objc func toggleItem() { toggle() }
    @objc func selectInputMethod(_ sender: NSMenuItem) {
        guard let rawVal = sender.representedObject as? String, let m = InputMethod(rawValue: rawVal) else { return }
        inputMethod = m
        UserDefaults.standard.set(m.rawValue, forKey: "inputMethod")
        clearContext()
        SettingsModel.shared.refresh()
    }
    @objc func toggleMacroItem() {
        enableMacro.toggle()
        UserDefaults.standard.set(enableMacro, forKey: "enableMacro")
        SettingsModel.shared.refresh()
    }
    @objc func toggleSmartSwitchItem() {
        AppRules.shared.smartSwitch.toggle()
        UserDefaults.standard.set(AppRules.shared.smartSwitch, forKey: "smartSwitch")
        SettingsModel.shared.refresh()
    }
    func recordHotkey(_ target: RecordTarget) {
        guard tap != nil else { return }
        recordingTarget = target; peak = 0; dirty = false
        refreshTitle(); SettingsModel.shared.refresh()
    }
    func cancelRecording() {
        guard recordingTarget != nil else { return }
        recordingTarget = nil; peak = 0; dirty = false
        refreshTitle(); SettingsModel.shared.refresh()
    }
    @objc func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = "Cài đặt dKey"
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 740, height: 520))
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            settingsWindow = w
        }
        SettingsModel.shared.refresh()
        NSApp.setActivationPolicy(.regular)  // Dock icon + ⌘Tab while Settings is open
        applySavedIcon()  // the policy switch resets the Dock tile to the bundle icon
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) {
        cancelRecording()
        if notification.object as? NSWindow === settingsWindow {
            settingsWindow = nil
            NSApp.setActivationPolicy(.accessory)
        }
    }
    @objc func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    // Left click toggles the language; right click opens the menu, rebuilt so state/hotkey/permission are current.
    @objc func statusClick() {
        let e = NSApp.currentEvent
        let ctrl = e?.modifierFlags.contains(.control) == true || (e?.type == .leftMouseUp && ctrlDown)
        ctrlDown = false
        if tap == nil || secureInputPID != nil || e?.type == .rightMouseUp || ctrl {  // ⌃-click is a right click; locked: explain instead of toggling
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
// Shown only while Settings makes dKey a regular app; also gives text fields ⌘C/⌘V/⌘Z.
app.mainMenu = {
    let bar = NSMenu()
    func sub(_ title: String, _ items: [NSMenuItem]) {
        let m = NSMenu(title: title); items.forEach(m.addItem)
        let i = NSMenuItem(); i.submenu = m; bar.addItem(i)
    }
    func key(_ title: String, _ action: Selector, _ k: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: k); i.keyEquivalentModifierMask = mods; return i
    }
    sub("dKey", [key("Ẩn dKey", #selector(NSApplication.hide(_:)), "h"), .separator(),
                 key("Thoát dKey", #selector(NSApplication.terminate(_:)), "q")])
    sub("Sửa", [key("Hoàn tác", Selector(("undo:")), "z"), key("Làm lại", Selector(("redo:")), "z", [.command, .shift]), .separator(),
                key("Cắt", #selector(NSText.cut(_:)), "x"), key("Sao chép", #selector(NSText.copy(_:)), "c"),
                key("Dán", #selector(NSText.paste(_:)), "v"), key("Chọn tất cả", #selector(NSText.selectAll(_:)), "a")])
    sub("Cửa sổ", [key("Đóng", #selector(NSWindow.performClose(_:)), "w")])
    return bar
}()

func item(_ title: String, _ action: Selector?, key: String = "", icon: String? = nil, target: AnyObject? = handler) -> NSMenuItem {
    let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
    i.target = target
    if let icon { i.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
    #if compiler(>=6.4)  // the macOS 27 SDK ships with Swift 6.4; CI's macos-26 image has an older SDK without this API
    if #available(macOS 27.0, *), icon != nil { i.preferredImageVisibility = .visible }  // macOS 27 hides menu symbol images by default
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
    } else if secureInputPID != nil {
        m.addItem(item("Secure Input đang bật bởi \(secureInputHolderName())", nil, icon: "lock.fill"))
        let note = NSMenuItem(title: "macOS giấu phím khỏi dKey nên chưa gõ được tiếng Việt. Rời ô mật khẩu hoặc thoát app đó.", action: nil, keyEquivalent: "")
        note.isEnabled = false
        note.attributedTitle = NSAttributedString(string: note.title, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        m.addItem(note)
        m.addItem(.separator())
    }
    let vi = item("Tiếng Việt", #selector(Handler.toggleItem), icon: "character.bubble")
    vi.state = isEffectiveVietnamese ? .on : .off
    if tap == nil || isCurrentAppExcluded { vi.action = nil }  // no action = greyed out
    // Display only: the tap swallows the hotkey before AppKit sees it, and an accessory app has no main menu to fire it.
    let k = hotkey.label == "Space" ? " " : hotkey.label.count == 1 ? hotkey.label.lowercased() : ""
    if hotkey.isEnabled, !hotkey.isModOnly, !k.isEmpty {
        let f = CGEventFlags(rawValue: hotkey.mods)
        vi.keyEquivalent = k
        vi.keyEquivalentModifierMask = [f.contains(.maskControl) ? .control : [], f.contains(.maskAlternate) ? .option : [],
                                        f.contains(.maskShift) ? .shift : [], f.contains(.maskCommand) ? .command : []]
    }
    m.addItem(vi)
    m.addItem(.separator())

    // Input method submenu (Telex, VNI, Simple Telex 1/2, Telex + VNI)
    let methodItem = item("Kiểu gõ: \(inputMethod.displayName)", nil, icon: "keyboard")
    let methodSub = NSMenu()
    for method in InputMethod.allCases {
        let mi = item(method.displayName, #selector(Handler.selectInputMethod(_:)))
        mi.representedObject = method.rawValue
        mi.state = inputMethod == method ? .on : .off
        methodSub.addItem(mi)
    }
    methodItem.submenu = methodSub
    m.addItem(methodItem)

    let macroItem = item("Gõ tắt", #selector(Handler.toggleMacroItem), icon: "text.badge.plus")
    macroItem.state = enableMacro ? .on : .off
    m.addItem(macroItem)

    let smartItem = item("Nhớ ngôn ngữ theo app", #selector(Handler.toggleSmartSwitchItem), icon: "app.badge.checkmark")
    smartItem.state = AppRules.shared.smartSwitch ? .on : .off
    m.addItem(smartItem)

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
    let sip = readSecureInputPID()
    if sip != secureInputPID { secureInputPID = sip; refreshTitle() }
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
ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
    let id = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier?.lowercased() ?? currentBundleID()
    handleAppSwitch(to: id)
}
for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
    ws.addObserver(forName: name, object: nil, queue: .main) { _ in handleAppSwitch(to: currentBundleID()) }
}
app.run()
