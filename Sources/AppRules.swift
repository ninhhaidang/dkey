import Foundation

// Per-app rules (learned from EVKey):
// 1. Smart Switch: remembers Vietnamese/English state per bundle identifier.
// 2. Excluded Apps (Blacklist): disables Vietnamese typing in listed bundle identifiers.
// 3. Per-app autocomplete dismissal strategy (Chromium, Safari/Firefox/Rider, Excel, Spotlight).

enum AutocompleteFix: Equatable { case none, nbsp, shiftLeft, zwnj, quote }

private let nbspPrefixes = [
    "com.google.chrome", "com.microsoft.edge", "com.brave.browser", "company.thebrowser.",
    "com.vivaldi.", "com.operasoftware.operagx", "ru.yandex.desktop.yandex-browser", "org.chromium.chromium",
]
private let zwnjPrefixes = [
    "com.apple.safari", "org.mozilla.firefox", "app.zen-browser.", "com.kagi.kagimacos",
    "com.operasoftware.opera", "com.jetbrains.rider",
]

func autocompleteFix(for bundleID: String, chromeShiftLeft: Bool = false) -> AutocompleteFix {
    let id = bundleID.lowercased()
    if id == "com.microsoft.excel" { return .quote }
    if nbspPrefixes.contains(where: { id.hasPrefix($0) }) { return chromeShiftLeft ? .shiftLeft : .nbsp }
    if zwnjPrefixes.contains(where: { id.hasPrefix($0) }) { return .zwnj }
    return .none
}

final class AppRules {
    static let shared = AppRules()
    static let excludedKey = "excludedApps"
    static let appStatesKey = "smartAppStates"

    var smartSwitch = true
    var excludeEnabled = false
    private(set) var excludedApps: [String] = []
    private var excludedSet: Set<String> = []
    private(set) var appStates: [String: Bool] = [:]

    init(loadSaved: Bool = true) {
        if loadSaved { load() }
    }

    func load() {
        let ud = UserDefaults.standard
        excludedApps = (ud.stringArray(forKey: Self.excludedKey) ?? []).map { $0.lowercased() }
        excludedSet = Set(excludedApps)
        appStates = (ud.dictionary(forKey: Self.appStatesKey) as? [String: Bool]) ?? [:]
    }

    func saveExcluded() {
        UserDefaults.standard.set(excludedApps, forKey: Self.excludedKey)
        excludedSet = Set(excludedApps)
    }

    func saveStates() {
        UserDefaults.standard.set(appStates, forKey: Self.appStatesKey)
    }

    func isExcluded(_ bundleID: String) -> Bool {
        excludeEnabled && !bundleID.isEmpty && excludedSet.contains(bundleID.lowercased())
    }

    func addExcluded(_ bundleID: String, persist: Bool = true) {
        let id = bundleID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !id.isEmpty, !excludedSet.contains(id) else { return }
        excludedApps.append(id)
        excludedSet.insert(id)
        if persist { saveExcluded() }
    }

    func removeExcluded(_ bundleID: String, persist: Bool = true) {
        let id = bundleID.lowercased()
        excludedApps.removeAll { $0 == id }
        excludedSet.remove(id)
        if persist { saveExcluded() }
    }

    /// Record manual V/E toggle for the current app (ignored if excluded or empty).
    func recordToggle(bundleID: String, enabled: Bool, persist: Bool = true) {
        let id = bundleID.lowercased()
        guard smartSwitch, !id.isEmpty, !isExcluded(id) else { return }
        appStates[id] = enabled
        if persist { saveStates() }
    }

    /// Resolve whether Vietnamese typing should be enabled when switching to `bundleID`.
    /// Returns nil when `currentEnabled` should remain unchanged.
    func stateForApp(_ bundleID: String) -> Bool? {
        let id = bundleID.lowercased()
        guard smartSwitch, !id.isEmpty, !isExcluded(id) else { return nil }
        return appStates[id]
    }
}
