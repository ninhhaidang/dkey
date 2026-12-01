import SwiftUI
import ServiceManagement
import Combine
import UniformTypeIdentifiers

// Native SwiftUI Settings window (macOS System Settings grouped style).
// Globals in main.swift / Telex.swift stay the source of truth for the event tap;
// @AppStorage + onChange + SettingsModel keep UI, engine, and UserDefaults in sync.
// Rule: no switch is ever greyed out. An option that only works under another one is shown only while its parent is on
// (a disabled switch that still read ON looked stuck).

final class SettingsModel: ObservableObject {
    static let shared = SettingsModel()
    @Published var recording: RecordTarget? = nil
    @Published var hotkeyText = ""
    @Published var restoreHotkeyText = ""
    @Published var restoreEnabled = true
    @Published var restoreIsEsc = true
    @Published var trusted = false
    @Published var vietnamese = true
    @Published var macros: [MacroEntry] = []
    @Published var excludedApps: [String] = []
    @Published var currentMethod: InputMethod = .telex

    // Called every second while the window is open: assign only what changed so pages don't re-render each tick.
    func refresh() {
        set(\.recording, recordingTarget)
        set(\.hotkeyText, bindingText(hotkey))
        set(\.restoreHotkeyText, bindingText(restoreHotkey))
        set(\.restoreEnabled, restoreHotkey.isEnabled)
        set(\.restoreIsEsc, restoreHotkey.mods == 0 && restoreHotkey.key == 53)
        set(\.trusted, tap != nil)
        set(\.vietnamese, isEffectiveVietnamese)
        set(\.macros, MacroStore.shared.entries)
        set(\.excludedApps, AppRules.shared.excludedApps)
        set(\.currentMethod, inputMethod)
    }
    private func set<T: Equatable>(_ k: ReferenceWritableKeyPath<SettingsModel, T>, _ v: T) { if self[keyPath: k] != v { self[keyPath: k] = v } }
}

enum Page: String, CaseIterable, Identifiable {
    case typing = "Gõ phím"
    case macro = "Gõ tắt"
    case apps = "Ứng dụng"
    case general = "Chung"
    case advanced = "Nâng cao"
    case about = "Giới thiệu"
    var id: String { rawValue }
}

func tile<C: View>(_ color: Color, @ViewBuilder _ content: () -> C) -> some View {
    RoundedRectangle(cornerRadius: 5).fill(color.gradient).frame(width: 20, height: 20).overlay(content().foregroundStyle(.white))
}
func sym(_ name: String, _ color: Color) -> some View { tile(color) { Image(systemName: name).font(.system(size: 11, weight: .semibold)) } }

/// Title + grey subtitle, the native grouped-form row label. `desc` is Markdown: **bold** marks what the user types.
@ViewBuilder func row(_ title: String, _ desc: LocalizedStringKey) -> some View { Text(title); Text(desc) }

func openAccessibilitySettings() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
}

let iconChoices = [("red", "Đỏ", "AppIcon"), ("graphite", "Than chì", "AppIcon-graphite"), ("white", "Trắng", "AppIcon-white")]
func iconImage(_ file: String) -> NSImage? { Bundle.main.url(forResource: file, withExtension: "icns").flatMap { NSImage(contentsOf: $0) } }
func applySavedIcon() {  // launch: only the in-process Dock/app icon, Finder's custom icon is already set
    let c = UserDefaults.standard.string(forKey: "appIcon") ?? "red"
    if let f = iconChoices.first(where: { $0.0 == c })?.2, let img = iconImage(f) { NSApp.applicationIconImage = img }
}

// MARK: - Shared controls

struct KeyCap: View {
    let text: String
    var active = false
    var body: some View {
        Text(text).font(.system(.callout, design: .rounded, weight: .semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .frame(minWidth: 28)
            .background(RoundedRectangle(cornerRadius: 5).fill(.background.secondary))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(active ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: active ? 1.5 : 0.5))
            .shadow(color: .black.opacity(0.12), radius: 0, y: 1)
    }
}

/// "Control Shift" for VoiceOver instead of "⌃⇧".
func spoken(_ s: String) -> String {
    let names: [Character: String] = ["⌃": "Control ", "⌥": "Option ", "⇧": "Shift ", "⌘": "Command "]
    return s.map { names[$0] ?? String($0) }.joined().trimmingCharacters(in: .whitespaces)
}

struct RecordingCap: View {
    var body: some View {
        HStack(spacing: 6) {
            KeyCap(text: "Nhấn phím…", active: true)
            Button("Huỷ") { handler.cancelRecording() }.controlSize(.small)
        }
    }
}

struct ToggleHotkeyControl: View {
    @ObservedObject var model = SettingsModel.shared
    var body: some View {
        if model.recording == .toggle { RecordingCap() }
        else {
            Button { handler.recordHotkey(.toggle) } label: { KeyCap(text: model.hotkeyText) }
                .buttonStyle(.plain)
                .disabled(!model.trusted)
                .help(model.trusted ? "Bấm để đổi phím" : "Cần cấp quyền Trợ năng trước")
                .accessibilityLabel("Phím chuyển Việt Anh: \(spoken(model.hotkeyText)). Bấm để đổi")
        }
    }
}

struct RestoreHotkeyControl: View {
    @ObservedObject var model = SettingsModel.shared
    var body: some View {
        if model.recording == .restore { RecordingCap() }
        else {
            Menu {
                Toggle("Esc (khuyên dùng)", isOn: Binding(get: { model.restoreIsEsc }, set: { _ in
                    saveHotkey(HotkeyBinding(mods: 0, key: 53, label: "Esc"), for: .restore) }))
                if model.restoreEnabled && !model.restoreIsEsc {
                    Toggle("Đang dùng: \(model.restoreHotkeyText)", isOn: .constant(true))
                }
                if model.trusted { Button("Phím khác…") { handler.recordHotkey(.restore) } }
                Divider()
                Toggle("Không dùng", isOn: Binding(get: { !model.restoreEnabled }, set: { _ in
                    saveHotkey(HotkeyBinding(mods: 0, key: -2, label: ""), for: .restore) }))
            } label: {
                HStack(spacing: 4) {
                    KeyCap(text: model.restoreEnabled ? model.restoreHotkeyText : "Không dùng")
                    Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Phím trả lại từ: \(model.restoreEnabled ? spoken(model.restoreHotkeyText) : "không dùng")")
        }
    }
}

struct TrustBanner: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield.fill").font(.title).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("dKey cần quyền Trợ năng").font(.headline)
                Text("Không có quyền này, dKey không gõ được tiếng Việt. Bật dKey trong Quyền riêng tư & Bảo mật › Trợ năng.")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Mở Cài đặt Hệ thống", action: openAccessibilitySettings).buttonStyle(.borderedProminent)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(.orange.opacity(0.12)))
    }
}

/// A footer note that disappears by itself after a few seconds.
struct Note: View {
    @Binding var text: String
    var body: some View {
        if !text.isEmpty {
            Label(text, systemImage: "checkmark.circle")
                .task(id: text) { do { try await Task.sleep(for: .seconds(4)); text = "" } catch {} }
        }
    }
}

// MARK: - Gõ phím

struct TypingPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("inputMethod") var methodRaw = InputMethod.telex.rawValue
    @AppStorage("oldTone") var oldTone = false
    @AppStorage("freeMark") var free = true
    @AppStorage("spellCheck") var spell = true
    @AppStorage("allowFjwz") var fjwz = false
    @AppStorage("bracketKeys") var bracket = true
    @AppStorage("restoreWords") var restore = true
    @AppStorage("autoCapitalize") var autoCap = false
    @State private var sample = ""

    private var method: InputMethod { InputMethod(rawValue: methodRaw) ?? .telex }
    private var supportsBrackets: Bool { method == .telex || method == .telexVni }

    var body: some View {
        Form {
            // Signature: a scratch field to try every change right away (keys go through dKey's own event tap).
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "character.cursor.ibeam").foregroundStyle(.secondary)
                    TextField("Gõ thử", text: $sample, prompt: Text(method == .vni ? "Gõ thử: Tie61ng Vie65t → Tiếng Việt" : "Gõ thử: Tieengs Vieejt → Tiếng Việt"))
                        .textFieldStyle(.plain).font(.title3).labelsHidden()
                    ModeCapsule(vietnamese: model.vietnamese)
                }
                .padding(.vertical, 6)
            } footer: {
                Text("Mọi thay đổi bên dưới có hiệu lực ngay, gõ thử luôn ở đây.")
            }

            Section {
                Picker(selection: $methodRaw) {
                    ForEach(InputMethod.allCases) { m in Text(name(m)).tag(m.rawValue) }
                } label: { Text("Kiểu gõ") }
                LabeledContent {
                    ToggleHotkeyControl()
                } label: { row("Phím chuyển Việt / Anh", "Bấm vào phím để đổi. Có thể dùng riêng phím bổ trợ, ví dụ nhấn rồi thả **⌃⇧**.") }
                if supportsBrackets {
                    Toggle(isOn: $bracket) { row("Gõ [ thành ơ, ] thành ư", "Gõ hai lần để ra dấu ngoặc: **[[** → [") }
                }
            } header: {
                Text("Kiểu gõ")
            } footer: {
                Text(methodHint(method))
            }

            Section("Cách gõ dấu") {
                Picker(selection: $oldTone) {
                    Text("hoà, thuỷ").tag(false)
                    Text("hòa, thủy").tag(true)
                } label: { row("Vị trí dấu thanh", "Kiểu mới (mặc định, như EVKey) hoặc kiểu cũ.") }
                    .pickerStyle(.segmented).fixedSize()
                Toggle(isOn: $free) { row("Gõ dấu mũ, móc, đ ở cuối từ", "**nhana** → nhân, **dayd** → đay") }
                Toggle(isOn: $autoCap) { row("Tự viết hoa đầu câu", "Sau dấu . ! ? hoặc Enter.") }
            }

            Section {
                Toggle(isOn: $spell) { row("Kiểm tra chính tả", "Chỉ bỏ dấu khi từ đúng chính tả tiếng Việt, nên gõ tiếng Anh ít bị dính dấu.") }
                if spell {
                    Toggle(isOn: $restore) { row("Tự khôi phục từ gõ sai", "Gõ **windows**, **google**… tự về đúng chữ khi nhấn dấu cách.") }
                        .padding(.leading, 16)
                    Toggle(isOn: $fjwz) { row("Cho phép f, j, w, z ở đầu từ", "Cho tên riêng, teencode: fá, jì, zậy, wá.") }
                        .padding(.leading, 16)
                }
                LabeledContent {
                    RestoreHotkeyControl()
                } label: { row("Phím trả lại từ vừa gõ", "Lỡ gõ **test** thành tét? Nhấn phím này ngay sau đó để lấy lại test. Nếu từ chưa bị đổi, phím vẫn dùng bình thường.") }
            } header: {
                Text("Chính tả")
            } footer: {
                if !spell { Text("Đang tắt: dKey bỏ dấu cho mọi chuỗi. Bật lại để dùng tự khôi phục từ gõ sai và f, j, w, z.") }
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: spell)
        .animation(.default, value: methodRaw)
        .onDisappear { handler.cancelRecording() }
        .onChange(of: methodRaw) { _, v in inputMethod = InputMethod(rawValue: v) ?? .telex; clearContext(); SettingsModel.shared.refresh() }
        .onChange(of: oldTone) { _, v in oldToneStyle = v }
        .onChange(of: free) { _, v in freeMark = v }
        .onChange(of: spell) { _, v in spellCheck = v }
        .onChange(of: fjwz) { _, v in allowFjwz = v }
        .onChange(of: bracket) { _, v in bracketKeys = v }
        .onChange(of: restore) { _, v in restoreWords = v }
        .onChange(of: autoCap) { _, v in autoCapitalize = v }
    }

    func name(_ m: InputMethod) -> String {
        switch m {
        case .telex: return "Telex"
        case .vni: return "VNI"
        case .simpleTelex1: return "Telex đơn giản 1"
        case .simpleTelex2: return "Telex đơn giản 2"
        case .telexVni: return "Telex + VNI"
        }
    }

    func methodHint(_ m: InputMethod) -> String {
        switch m {
        case .telex: return "aa â · aw ă · ee ê · oo ô · ow ơ · uw ư · dd đ · s f r x j: sắc huyền hỏi ngã nặng · z xoá dấu."
        case .vni: return "1–5: sắc huyền hỏi ngã nặng · 6 â ê ô · 7 ơ ư · 8 ă · 9 đ · 0 xoá dấu."
        case .simpleTelex1: return "Như Telex, nhưng w đứng riêng không thành ư."
        case .simpleTelex2: return "Như Telex, nhưng w ở đầu từ không thành ư (tw → tư vẫn được)."
        case .telexVni: return "Dùng được cả phím chữ Telex lẫn phím số VNI."
        }
    }
}

struct ModeCapsule: View {
    let vietnamese: Bool
    var body: some View {
        Text(vietnamese ? "V  Tiếng Việt" : "E  Tiếng Anh")
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundStyle(vietnamese ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .background { if vietnamese { Capsule().fill(Color.accentColor) } else { Capsule().strokeBorder(Color(nsColor: .separatorColor)) } }
            .fixedSize()
            .help("Đổi bằng phím chuyển Việt / Anh")
    }
}

// MARK: - Gõ tắt

struct MacroPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("enableMacro") var enabled = false
    @AppStorage("alwaysMacro") var always = false
    @State private var trigger = ""
    @State private var replacement = ""
    @State private var editing: MacroEntry? = nil
    @State private var query = ""
    @State private var note = ""
    @State private var error = ""

    private var t: String { trigger.trimmingCharacters(in: .whitespaces) }
    private var triggerHasSpace: Bool { t.contains(where: \.isWhitespace) }
    private var canSave: Bool { !t.isEmpty && !triggerHasSpace && !replacement.trimmingCharacters(in: .whitespaces).isEmpty }
    private var exists: Bool { model.macros.contains { $0.trigger == t && $0.id != editing?.id } }
    private var shown: [MacroEntry] {
        query.isEmpty || model.macros.count < 8 ? model.macros : model.macros.filter { $0.trigger.localizedCaseInsensitiveContains(query) || $0.replacement.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $enabled) { row("Bật gõ tắt", "Gõ **vn** rồi dấu cách → Việt Nam. Cũng mở rộng khi nhấn Enter hoặc dấu câu.") }
                if enabled {
                    Toggle(isOn: $always) { row("Dùng cả khi đang gõ tiếng Anh", "Gõ tắt vẫn chạy khi dKey ở chế độ tiếng Anh.") }
                        .padding(.leading, 16)
                }
            } footer: {
                if !enabled && !model.macros.isEmpty {
                    HStack(spacing: 4) {
                        Text("Gõ tắt đang tắt, bảng bên dưới chưa được dùng.")
                        Button("Bật") { enabled = true }.buttonStyle(.link)
                    }
                }
            }

            Section {
                HStack(spacing: 8) {
                    TextField("Viết tắt", text: $trigger, prompt: Text("vn")).labelsHidden().textFieldStyle(.roundedBorder)
                        .frame(width: 120).onSubmit(save)
                    Image(systemName: "arrow.right").foregroundStyle(.secondary)
                    TextField("Thay bằng", text: $replacement, prompt: Text("Việt Nam")).labelsHidden().textFieldStyle(.roundedBorder).onSubmit(save)
                    if editing != nil { Button("Huỷ") { clearForm() } }
                    Button(exists ? "Thay thế" : editing != nil ? "Lưu" : "Thêm", action: save)
                        .disabled(!canSave)
                }
            } header: {
                Text(editing.map { "Sửa “\($0.trigger)”" } ?? "Thêm từ gõ tắt")
            } footer: {
                if triggerHasSpace { Text("Từ viết tắt không được có dấu cách.") }
                else if exists { Text("“\(t)” đã có, lưu sẽ thay nội dung cũ.") }
                else { Text("Tự khớp hoa/thường: kh → không, Kh → Không, KH → KHÔNG.") }
            }

            Section {
                if model.macros.isEmpty {
                    ContentUnavailableView {
                        Label("Chưa có từ gõ tắt", systemImage: "text.badge.plus")
                    } description: {
                        Text("Thêm ở trên, hoặc nhập bảng từ EVKey, Unikey, OpenKey.")
                    } actions: {
                        Button("Nhập từ file…", action: importMacros)
                    }
                    .frame(minHeight: 140)
                } else {
                    if model.macros.count >= 8 {  // search only once the table is long enough to need it
                        TextField("Tìm", text: $query, prompt: Text("Tìm từ gõ tắt")).labelsHidden().textFieldStyle(.roundedBorder)
                    }
                    if shown.isEmpty { ContentUnavailableView.search(text: query) }
                    ForEach(shown) { entry in
                        HStack {
                            Text(entry.trigger).font(.system(.body, design: .monospaced, weight: .medium))
                                .frame(minWidth: 90, alignment: .leading)
                            Text("→").foregroundStyle(.secondary)
                            Text(entry.replacement).lineLimit(1).help(entry.replacement)
                            Spacer()
                            Button { edit(entry) } label: { Image(systemName: "pencil") }
                                .buttonStyle(.borderless).help("Sửa").accessibilityLabel("Sửa \(entry.trigger)")
                            Button(role: .destructive) { delete(entry) } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless).help("Xoá").accessibilityLabel("Xoá \(entry.trigger)")
                        }
                        .contextMenu {
                            Button("Sửa") { edit(entry) }
                            Button("Xoá", role: .destructive) { delete(entry) }
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Bảng gõ tắt (\(model.macros.count))")
                    Spacer()
                    if !model.macros.isEmpty {  // the empty state has its own import button
                        Button("Nhập từ file…", action: importMacros).controlSize(.small)
                        Button("Xuất ra file…", action: exportMacros).controlSize(.small)
                    }
                }
            } footer: {
                if !error.isEmpty { Label(error, systemImage: "exclamationmark.triangle") }
                Note(text: $note)
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: enabled)
        .onAppear { model.refresh() }
        .onChange(of: enabled) { _, v in enableMacro = v }
        .onChange(of: always) { _, v in alwaysMacro = v }
    }

    func edit(_ e: MacroEntry) { editing = e; trigger = e.trigger; replacement = e.replacement }
    func clearForm() { editing = nil; trigger = ""; replacement = "" }
    func delete(_ e: MacroEntry) {
        MacroStore.shared.remove(id: e.id)
        if editing?.id == e.id { clearForm() }
        model.refresh()
    }

    func save() {
        guard canSave else { return }
        if let e = editing, e.trigger != t { MacroStore.shared.remove(id: e.id, persist: false) }  // renaming: no duplicate under the old trigger
        MacroStore.shared.upsert(trigger: t, replacement: replacement)
        note = turnOn("Đã lưu “\(t)”.")
        error = ""
        clearForm()
        model.refresh()
    }

    /// Adding entries to a switched-off table would do nothing: switch it on and say so.
    func turnOn(_ msg: String) -> String {
        guard !enabled else { return msg }
        enabled = true
        return msg + " Đã bật gõ tắt."
    }

    func importMacros() {
        let p = NSOpenPanel()
        p.title = "Chọn bảng gõ tắt (EVKey, Unikey, OpenKey)"
        p.allowedContentTypes = [.plainText]
        p.allowsMultipleSelection = false
        guard p.runModal() == .OK, let url = p.url else { return }
        var enc = String.Encoding.utf8
        guard let content = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, usedEncoding: &enc)) else {
            error = "Không đọc được file này."; return
        }
        let parsed = MacroStore.parseText(content)
        guard !parsed.isEmpty else { error = "Không tìm thấy mục gõ tắt nào. Mỗi dòng cần dạng vn:Việt Nam."; return }
        for e in parsed { MacroStore.shared.upsert(trigger: e.trigger, replacement: e.replacement, persist: false) }
        MacroStore.shared.save()
        error = ""
        note = turnOn("Đã nhập \(parsed.count) mục từ \(url.lastPathComponent).")
        model.refresh()
    }

    func exportMacros() {
        let p = NSSavePanel()
        p.title = "Xuất bảng gõ tắt"
        p.nameFieldStringValue = "dkey-macros.txt"
        p.allowedContentTypes = [.plainText]
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            try MacroStore.exportText(MacroStore.shared.entries).write(to: url, atomically: true, encoding: .utf8)
            error = ""
            note = "Đã xuất \(MacroStore.shared.entries.count) mục ra \(url.lastPathComponent)."
        } catch {
            self.error = "Không lưu được file: \(error.localizedDescription)"
        }
    }
}

// MARK: - Ứng dụng

struct AppsPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("smartSwitch") var smart = true
    @AppStorage("excludeEnabled") var excludeOn = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $smart) { row("Nhớ Việt / Anh cho từng ứng dụng", "Quay lại ứng dụng nào, dKey tự về đúng chế độ đã dùng ở đó.") }
            }
            Section {
                Toggle(isOn: $excludeOn) { row("Luôn gõ tiếng Anh trong các ứng dụng dưới đây", "Hợp cho Terminal, trình soạn code, game.") }
                if model.excludedApps.isEmpty {
                    ContentUnavailableView {
                        Label("Chưa có ứng dụng nào", systemImage: "square.grid.2x2")
                    } description: {
                        Text("Thêm Terminal, trình soạn code… để luôn gõ tiếng Anh ở đó.")
                    } actions: {
                        addMenu
                    }
                    .frame(minHeight: 140)
                } else {
                    ForEach(model.excludedApps, id: \.self) { bid in
                        let name = appName(for: bid)
                        HStack(spacing: 10) {
                            Image(nsImage: appIcon(for: bid)).resizable().frame(width: 22, height: 22)
                            Text(name).help(bid)
                            Spacer()
                            Button(role: .destructive) { remove(bid) } label: { Image(systemName: "minus.circle") }
                                .buttonStyle(.borderless).help("Bỏ khỏi danh sách").accessibilityLabel("Bỏ \(name)")
                        }
                        .contextMenu { Button("Bỏ khỏi danh sách", role: .destructive) { remove(bid) } }
                    }
                }
            } header: {
                HStack {
                    Text("Luôn gõ tiếng Anh")
                    Spacer()
                    if !model.excludedApps.isEmpty { addMenu }
                }
            } footer: {
                if !excludeOn && !model.excludedApps.isEmpty {
                    HStack(spacing: 4) {
                        Text("Đang tạm tắt, danh sách chưa có tác dụng.")
                        Button("Bật") { excludeOn = true }.buttonStyle(.link)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { model.refresh() }
        .onChange(of: smart) { _, v in AppRules.shared.smartSwitch = v }
        .onChange(of: excludeOn) { _, v in AppRules.shared.excludeEnabled = v; refreshTitle() }
    }

    var addMenu: some View {
        Menu {
            Section("Đang mở") {
                ForEach(runningRegularApps(), id: \.bundleID) { a in
                    Button { add([a.bundleID]) } label: { Label { Text(a.name) } icon: { Image(nsImage: small(appIcon(for: a.bundleID))) } }
                }
            }
            Divider()
            Button("Chọn ứng dụng khác…", action: pickApp)
        } label: {
            Label("Thêm ứng dụng", systemImage: "plus")
        }
        .controlSize(.small).fixedSize()
    }

    func add(_ ids: [String]) {
        ids.forEach { AppRules.shared.addExcluded($0) }
        if !excludeOn { excludeOn = true }  // adding to a switched-off list would do nothing
        model.refresh(); refreshTitle()
    }
    func remove(_ bid: String) { AppRules.shared.removeExcluded(bid); model.refresh(); refreshTitle() }

    func runningRegularApps() -> [(name: String, bundleID: String)] {
        let me = Bundle.main.bundleIdentifier?.lowercased()
        let seen = Set(model.excludedApps)
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { a -> (String, String)? in
                guard let id = a.bundleIdentifier?.lowercased(), id != me, !seen.contains(id) else { return nil }
                return (a.localizedName ?? id, id)
            }
            .sorted { $0.0.localizedCaseInsensitiveCompare($1.0) == .orderedAscending }
    }

    func pickApp() {
        let p = NSOpenPanel()
        p.title = "Chọn ứng dụng luôn gõ tiếng Anh"
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        p.allowedContentTypes = [.applicationBundle]
        p.allowsMultipleSelection = true
        guard p.runModal() == .OK else { return }
        add(p.urls.compactMap { Bundle(url: $0)?.bundleIdentifier })
    }

    func appName(for bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    func appIcon(for bundleID: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }
    func small(_ img: NSImage) -> NSImage { let c = img.copy() as! NSImage; c.size = NSSize(width: 16, height: 16); return c }
}

// MARK: - Chung

struct GeneralPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("switchSound") var sound = false
    @AppStorage("appIcon") var choice = "red"
    @State private var login = [.enabled, .requiresApproval].contains(SMAppService.mainApp.status)
    @State private var needsApproval = SMAppService.mainApp.status == .requiresApproval
    @State private var error = ""
    @State private var autoUpdate = updater.updater.automaticallyChecksForUpdates
    @State private var changedIcon = false
    let timer = Timer.publish(every: 1, tolerance: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Hệ thống") {
                Toggle(isOn: Binding(get: { login }, set: { setLogin($0) })) { row("Mở dKey khi đăng nhập", "Bộ gõ sẵn sàng ngay khi bật máy.") }
                if needsApproval {
                    LabeledContent {
                        Button("Mở Mục đăng nhập…") { SMAppService.openSystemSettingsLoginItems() }
                    } label: { Text("macOS cần bạn cho phép dKey trong Mục đăng nhập.").foregroundStyle(.secondary) }
                }
                if !error.isEmpty { Label("Không bật được: \(error)", systemImage: "exclamationmark.triangle").foregroundStyle(.secondary) }
                Toggle(isOn: $autoUpdate) { row("Tự kiểm tra bản mới", "Mỗi ngày một lần, chỉ hỏi GitHub có bản mới không.") }
                    .onChange(of: autoUpdate) { _, v in updater.updater.automaticallyChecksForUpdates = v }
                LabeledContent {
                    Button("Kiểm tra ngay") { updater.checkForUpdates(nil) }
                } label: { Text("Đang dùng bản \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")") }
                Toggle(isOn: $sound) { row("Âm thanh khi chuyển Việt / Anh", "Tiếng nhẹ mỗi lần đổi.") }
                    .onChange(of: sound) { _, v in switchSound = v }
            }

            Section {
                HStack(spacing: 24) {
                    ForEach(iconChoices, id: \.0) { id, name, file in
                        Button { choose(id, file) } label: {
                            VStack(spacing: 6) {
                                Image(nsImage: iconImage(file) ?? NSImage()).resizable().frame(width: 56, height: 56)
                                    .padding(4)
                                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.accentColor, lineWidth: choice == id ? 2.5 : 0))
                                Text(name).font(.callout)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Biểu tượng \(name)")
                        .accessibilityAddTraits(choice == id ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            } header: {
                Text("Biểu tượng ứng dụng")
            } footer: {
                if changedIcon {
                    Label { Text("Nếu dKey ngừng gõ, hãy cấp lại quyền Trợ năng.") } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
            }

            if model.trusted {
                Section {
                    LabeledContent("Quyền Trợ năng") {
                        Label { Text("Đã cấp") } icon: { Image(systemName: "circle.fill").foregroundStyle(.green).font(.system(size: 8)) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { sync() }
        .onReceive(timer) { _ in sync() }
    }

    func sync() {
        let s = SMAppService.mainApp.status
        if needsApproval != (s == .requiresApproval) { needsApproval = s == .requiresApproval }
        let on = s == .enabled || s == .requiresApproval  // pending approval stays ON so switching off can unregister
        if login != on { login = on }
    }
    func setLogin(_ on: Bool) {
        error = ""
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { self.error = error.localizedDescription }
        sync()
    }
    func choose(_ id: String, _ file: String) {
        if id != choice { changedIcon = true }
        choice = id
        let img = iconImage(file)
        NSWorkspace.shared.setIcon(id == "red" ? nil : img, forFile: Bundle.main.bundlePath, options: [])
        if let img { NSApp.applicationIconImage = img }
    }
}

// MARK: - Nâng cao

struct AdvancedPage: View {
    @AppStorage("fixAutocomplete") var fix = true
    @AppStorage("chromeShiftLeft") var shiftLeft = false
    @State private var confirm = false
    @State private var note = ""

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $fix) { row("Chống lỗi dấu khi ô nhập tự gợi ý chữ", "Thanh địa chỉ Chrome, Safari, Spotlight, Excel… hay làm đúp chữ (dđ) hoặc mất dấu. Không ảnh hưởng Terminal và trình soạn code.") }
                if fix {
                    Picker("Cách sửa cho Chrome, Edge, Brave…", selection: $shiftLeft) {
                        Text("Chèn khoảng trắng ẩn (khuyên dùng)").tag(false)
                        Text("Giả lập phím ← (thử nếu vẫn đúp chữ)").tag(true)
                    }
                    .padding(.leading, 16)
                }
            } header: {
                Text("Trình duyệt & ô tìm kiếm")
            } footer: {
                Text(fix ? "Tương ứng “Sửa lỗi gợi ý 2 / 1” của EVKey. Chỉ đổi cách khi vẫn bị đúp chữ." : "Bật để chọn cách sửa riêng cho Chrome, Edge, Brave.")
            }

            Section {
                LabeledContent {
                    Button("Đặt lại…", role: .destructive) { confirm = true }
                } label: { row("Đặt lại cài đặt gõ phím", "Về mặc định giống EVKey. Không xoá gõ tắt, danh sách ứng dụng và phím chuyển.") }
            } header: {
                Text("Đặt lại")
            } footer: {
                Note(text: $note)
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: fix)
        .confirmationDialog("Đặt lại cài đặt gõ phím?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Đặt lại", role: .destructive, action: resetToEVKeyDefaults)
        } message: {
            Text("Telex, dấu kiểu mới (hoà), gõ dấu cuối từ, [ ] → ơ ư, kiểm tra chính tả, tự khôi phục từ gõ sai, chống lỗi gợi ý, nhớ theo ứng dụng, phím trả lại từ Esc.")
        }
        .onChange(of: fix) { _, v in fixAutocomplete = v }
        .onChange(of: shiftLeft) { _, v in chromeShiftLeft = v }
    }

    func resetToEVKeyDefaults() {
        let ud = UserDefaults.standard
        ud.set(InputMethod.telex.rawValue, forKey: "inputMethod")
        ud.set(false, forKey: "oldTone")
        ud.set(true, forKey: "freeMark")
        ud.set(true, forKey: "spellCheck")
        ud.set(false, forKey: "allowFjwz")
        ud.set(true, forKey: "bracketKeys")
        ud.set(true, forKey: "restoreWords")
        ud.set(false, forKey: "autoCapitalize")
        ud.set(true, forKey: "fixAutocomplete")
        ud.set(false, forKey: "chromeShiftLeft")
        ud.set(true, forKey: "smartSwitch")
        syncDefaultsToEngine()
        saveHotkey(HotkeyBinding(mods: 0, key: 53, label: "Esc"), for: .restore)
        note = "Đã đặt lại."
    }
}

// MARK: - Giới thiệu

struct AboutPage: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            Text("dKey").font(.title.bold())
            Text("Bộ gõ tiếng Việt cho macOS").foregroundStyle(.secondary)
            Text("Phiên bản \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            HStack(spacing: 10) {
                Button("Kiểm tra cập nhật") { updater.checkForUpdates(nil) }
                Link("Báo lỗi / Góp ý", destination: URL(string: "https://github.com/ninhhaidang/dkey/issues")!)
            }.padding(.top, 10)
            HStack(spacing: 10) {
                pill("Ủng hộ trên GitHub", "star.fill", .primary, Color(nsColor: .windowBackgroundColor), "https://github.com/ninhhaidang/dkey")
                pill("Buy me a coffee", "cup.and.saucer.fill", Color(red: 1, green: 0.867, blue: 0), .black, "https://buymeacoffee.com/ninhhaidang")
            }.padding(.top, 6)
            Spacer().frame(height: 18)
            Text("© 2026 ninhhaidang · Giấy phép MIT").font(.caption).foregroundStyle(.tertiary)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    func pill(_ title: String, _ symbol: String, _ bg: Color, _ fg: Color, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Label(title, systemImage: symbol).font(.callout.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(bg, in: Capsule()).foregroundStyle(fg)
        }.buttonStyle(.plain).help(url)
    }
}

// MARK: - Window

struct SettingsView: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("settingsPage") var page = Page.typing.rawValue
    @AppStorage("appIcon") var iconChoice = "red"
    let timer = Timer.publish(every: 1, tolerance: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        let current = Page(rawValue: page) ?? .general  // a page saved by an older version (Biểu tượng) lands on Chung
        NavigationSplitView {
            List(Page.allCases, selection: Binding(get: { current.rawValue }, set: { page = $0 ?? page })) { p in
                Label { Text(p.rawValue) } icon: { icon(p) }.tag(p.rawValue)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            VStack(spacing: 0) {
                // A plain stack, not .safeAreaInset: the inset pushed the whole split view's layout around.
                if !model.trusted { TrustBanner().padding([.horizontal, .top], 20) }
                switch current {
                case .typing: TypingPage()
                case .macro: MacroPage()
                case .apps: AppsPage()
                case .general: GeneralPage()
                case .advanced: AdvancedPage()
                case .about: AboutPage()
                }
            }
            .navigationTitle(current.rawValue)
        }
        .frame(width: 740, height: 520)
        .onAppear { model.refresh() }
        .onReceive(timer) { _ in model.refresh() }
    }

    @ViewBuilder func icon(_ p: Page) -> some View {
        switch p {
        case .typing: sym("keyboard.fill", .blue)
        case .macro: sym("text.badge.plus", .green)
        case .apps: sym("square.grid.2x2.fill", .purple)
        case .general: sym("gearshape.fill", .gray)
        case .advanced: sym("wrench.and.screwdriver.fill", .orange)
        case .about:
            if iconChoice == "white" {
                RoundedRectangle(cornerRadius: 5).fill(.white).frame(width: 20, height: 20)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
                    .overlay(Text("đ").font(.system(size: 13, weight: .bold)).foregroundStyle(.red))
            } else {
                tile(iconChoice == "graphite" ? .gray : .red) { Text("đ").font(.system(size: 13, weight: .bold)) }
            }
        }
    }
}
