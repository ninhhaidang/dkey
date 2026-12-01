// Renders README screenshots of the settings window (light theme) and the app icons into docs/images.
// Run: scripts/screenshots.sh  (after ./build.sh). Captures only this process's own windows, so no screen-recording permission is needed.
import Cocoa
import SwiftUI

// Stubs for the globals Settings.swift reads from main.swift.
struct HotkeyBinding: Equatable {
    var mods: UInt64; var key: Int64; var label: String
    var isEnabled: Bool { key != -2 }
    var isModOnly: Bool { key == -1 && mods != 0 }
}
enum RecordTarget { case toggle, restore }
var tap: CFMachPort? = CFMachPortCreate(nil, { _, _, _, _ in }, nil, nil)  // non-nil: shows "Đã cấp"
var recordingTarget: RecordTarget? = nil
var isEffectiveVietnamese = true
var hotkey = HotkeyBinding(mods: CGEventFlags([.maskControl, .maskShift]).rawValue, key: -1, label: "")
var restoreHotkey = HotkeyBinding(mods: 0, key: 53, label: "Esc")
var restoreWords = true, autoCapitalize = false, enableMacro = false, alwaysMacro = false
var fixAutocomplete = true, chromeShiftLeft = false, switchSound = false
func symbols(_ m: UInt64) -> String { "⌃⇧" }
func bindingText(_ b: HotkeyBinding) -> String { b.isEnabled ? (b.mods != 0 ? "⌃⇧" : "") + b.label : "Tắt" }
func saveHotkey(_ b: HotkeyBinding, for target: RecordTarget) {}
func syncDefaultsToEngine() {}
func clearContext() {}
func refreshTitle() {}
final class H { func recordHotkey(_ target: RecordTarget) {}; func cancelRecording() {} }
final class FakeUpdater { var automaticallyChecksForUpdates = true }
struct FakeController { let updater = FakeUpdater(); func checkForUpdates(_ sender: Any?) {} }
let updater = FakeController()  // stands in for Sparkle's SPUStandardUpdaterController
let handler = H()

// CGWindowListCreateImage is unavailable to Swift in the macOS 15+ SDK but still exported.
typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage")!, to: Capture.self)

func save(_ img: CGImage, _ path: String) {
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

UserDefaults.standard.register(defaults: [
    "inputMethod": InputMethod.telex.rawValue, "oldTone": false, "freeMark": true, "spellCheck": true,
    "allowFjwz": false, "bracketKeys": true, "restoreWords": true, "autoCapitalize": false,
    "enableMacro": false, "alwaysMacro": false, "fixAutocomplete": true, "chromeShiftLeft": false,
    "smartSwitch": true, "excludeEnabled": false, "switchSound": false,
])
// Activation can be refused (macOS 14+ cooperative activation, e.g. when launched from a background shell),
// so the window claims key/main status itself: captures always show the active look (accent switches, sidebar).
final class ActiveApp: NSApplication { override var isActive: Bool { true } }  // switches/traffic lights check this
final class KeyWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}
let out = CommandLine.arguments[1]
let app = ActiveApp.shared  // first access: NSApp is this subclass
app.setActivationPolicy(.regular)  // an accessory app may be refused activation, and its windows then render inactive (grey)
DispatchQueue.main.async {
    for p in Page.allCases {
        UserDefaults.standard.set(p.rawValue, forKey: "settingsPage")
        let w = KeyWindow(contentViewController: NSHostingController(rootView: SettingsView().environment(\.controlActiveState, .key)))
        w.title = "Cài đặt dKey"
        w.styleMask = [.titled, .closable, .fullSizeContentView]
        w.setContentSize(NSSize(width: 740, height: 520))
        w.appearance = NSAppearance(named: .aqua)  // light only: easiest to read for most people
        w.center()
        NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil)
        // wait until the window really is key, then let the active look settle
        let deadline = Date().addingTimeInterval(5)
        while !(w.isKeyWindow && NSApp.isActive) && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
        RunLoop.main.run(until: Date().addingTimeInterval(1.2))
        if !NSApp.isActive { FileHandle.standardError.write("note: \(p) captured while dKey Shots was not the active app\n".data(using: .utf8)!) }
        // 8 = bestResolution; shadow included for a floating-window look.
        guard let img = capture(.null, 8, UInt32(w.windowNumber), 8)?.takeRetainedValue() else { print("capture failed"); exit(1) }
        save(img, "\(out)/settings-\(p)-light.png")
        w.close()
    }
    // App icons side by side, transparent background.
    let size = 256, gap = 48
    let files = iconChoices.map { $0.2 }
    let canvas = NSImage(size: NSSize(width: files.count * size + (files.count - 1) * gap, height: size))
    canvas.lockFocus()
    for (i, f) in files.enumerated() { iconImage(f)!.draw(in: NSRect(x: i * (size + gap), y: 0, width: size, height: size)) }
    canvas.unlockFocus()
    save(canvas.cgImage(forProposedRect: nil, context: nil, hints: nil)!, "\(out)/icons.png")
    let one = NSImage(size: NSSize(width: size, height: size))
    one.lockFocus(); iconImage("AppIcon")!.draw(in: NSRect(x: 0, y: 0, width: size, height: size)); one.unlockFocus()
    save(one.cgImage(forProposedRect: nil, context: nil, hints: nil)!, "\(out)/icon.png")
    exit(0)
}
app.run()
