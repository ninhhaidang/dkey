// Modifier-only hotkey (e.g. ⌃⇧): fires when a key of the exact combo is released right after the combo was pressed.
// So a quick ⌃⇧ fires once, and holding ⌃ while tapping ⇧ fires on every tap.
// A normal key (⌃⇧T) or an extra modifier (⌃⇧⌥) in between cancels that press.
struct ModTap {
    var prev: UInt64 = 0, armed = false
    mutating func flags(_ mods: UInt64, target: UInt64) -> Bool {
        if mods == prev { return false }  // caps lock / fn: not a relevant change
        defer { prev = mods }
        if mods & ~prev != 0 { armed = target != 0 && mods == target; return false }  // a modifier went down
        let fire = armed && prev == target
        armed = false
        return fire
    }
    mutating func key() { armed = false }
}
