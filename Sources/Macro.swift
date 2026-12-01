import Foundation

// Text expansion (Gõ tắt / Macro), compatible with EVKey's macro table and evkmacro.txt format.
// Lookup prefers an exact-case trigger, then falls back to case-insensitive matching with smart casing:
// "kh" -> "không", typing "Kh" -> "Không", "KH" -> "KHÔNG".

struct MacroEntry: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var trigger: String
    var replacement: String
}

final class MacroStore {
    static let shared = MacroStore()
    static let storageKey = "macros"

    private(set) var entries: [MacroEntry] = []
    private var exactMap: [String: String] = [:]
    private var lowerMap: [String: String] = [:]

    init(loadSaved: Bool = true) {
        if loadSaved { load() }
    }

    func load() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([MacroEntry].self, from: data) {
            entries = decoded
        } else {
            entries = []
        }
        rebuildIndex()
    }

    func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        rebuildIndex()
    }

    func setEntries(_ list: [MacroEntry], persist: Bool = true) {
        entries = list
        if persist { save() } else { rebuildIndex() }
    }

    func upsert(trigger: String, replacement: String, persist: Bool = true) {
        let t = trigger.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !replacement.isEmpty else { return }
        if let i = entries.firstIndex(where: { $0.trigger == t }) {
            entries[i].replacement = replacement
        } else {
            entries.append(MacroEntry(trigger: t, replacement: replacement))
        }
        if persist { save() } else { rebuildIndex() }
    }

    func remove(id: UUID, persist: Bool = true) {
        entries.removeAll { $0.id == id }
        if persist { save() } else { rebuildIndex() }
    }

    private func rebuildIndex() {
        exactMap.removeAll(keepingCapacity: true)
        lowerMap.removeAll(keepingCapacity: true)
        for e in entries {
            exactMap[e.trigger] = e.replacement
            let low = e.trigger.lowercased()
            if lowerMap[low] == nil { lowerMap[low] = e.replacement }
        }
    }

    /// Expand a typed word (raw keys or shown text). Returns the expanded string, or nil if no macro matches.
    func expand(raw: String, shown: String) -> String? {
        for candidate in [raw, shown] where !candidate.isEmpty {
            if let exact = exactMap[candidate] { return exact }
            let low = candidate.lowercased()
            if let rep = lowerMap[low] {
                return applyCase(of: candidate, to: rep)
            }
        }
        return nil
    }

    private func applyCase(of typed: String, to replacement: String) -> String {
        let letters = typed.filter { $0.isLetter }
        guard !letters.isEmpty else { return replacement }
        // ALL CAPS typed (length >= 2, e.g. "KH" -> "KHÔNG", "VN" -> "VIỆT NAM") -> UPPERCASE
        if letters.count > 1, letters.allSatisfy({ $0.isUppercase }) {
            return replacement.uppercased()
        }
        // First letter uppercase (e.g. "K" or "Kh" -> "Không") -> capitalize first character
        if let first = letters.first, first.isUppercase, let rf = replacement.first {
            return String(rf).uppercased() + replacement.dropFirst()
        }
        return replacement
    }

    /// Parse EVKey / UniKey macro text file (`trigger:replacement` per line; skips `;...`, `#...`, `y<<<...>>>` headers).
    static func parseText(_ text: String) -> [MacroEntry] {
        var out: [MacroEntry] = []
        var seen: [String: Int] = [:]
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r\u{FEFF}"))
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix(";") || trimmed.hasPrefix("#") || trimmed.hasPrefix("y<<<") { continue }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let trigger = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let replacement = String(line[line.index(after: colon)...])
            guard !trigger.isEmpty, !replacement.isEmpty else { continue }
            if let idx = seen[trigger] {
                out[idx].replacement = replacement
            } else {
                seen[trigger] = out.count
                out.append(MacroEntry(trigger: trigger, replacement: replacement))
            }
        }
        return out
    }

    /// Serialize to EVKey-compatible UTF-8 macro text (`trigger:replacement` per line).
    static func exportText(_ entries: [MacroEntry]) -> String {
        let header = ";DO NOT DELETE THIS LINE*** version=1 ***"
        let body = entries.map { "\($0.trigger):\($0.replacement)" }
        return ([header] + body).joined(separator: "\n") + "\n"
    }
}
