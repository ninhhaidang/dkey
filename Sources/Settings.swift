import SwiftUI
import ServiceManagement
import Combine
import UniformTypeIdentifiers

// Native SwiftUI Settings window (macOS System Settings grouped style).
// Globals in main.swift / Telex.swift stay the source of truth for the event tap;
// @AppStorage + onChange + SettingsModel keep UI, engine, and UserDefaults in sync.

final class SettingsModel: ObservableObject {
    static let shared = SettingsModel()
    @Published var recording: RecordTarget? = nil
    @Published var hotkeyText = ""
    @Published var restoreHotkeyText = ""
    @Published var restoreEnabled = true
    @Published var restoreIsEsc = true
    @Published var trusted = false
    @Published var macros: [MacroEntry] = []
    @Published var excludedApps: [String] = []
    @Published var currentMethod: InputMethod = .telex

    func refresh() {
        recording = recordingTarget
        hotkeyText = bindingText(hotkey)
        restoreHotkeyText = bindingText(restoreHotkey)
        restoreEnabled = restoreHotkey.isEnabled
        restoreIsEsc = restoreHotkey.mods == 0 && restoreHotkey.key == 53
        trusted = tap != nil
        macros = MacroStore.shared.entries
        excludedApps = AppRules.shared.excludedApps
        currentMethod = inputMethod
    }
}

enum Page: String, CaseIterable, Identifiable {
    case general = "Chung"
    case typing = "Gõ phím"
    case macro = "Gõ tắt"
    case apps = "Ứng dụng"
    case icon = "Biểu tượng"
    case advanced = "Nâng cao"
    case about = "Giới thiệu"
    var id: String { rawValue }
}

func tile<C: View>(_ color: Color, @ViewBuilder _ content: () -> C) -> some View {
    RoundedRectangle(cornerRadius: 5).fill(color).frame(width: 20, height: 20).overlay(content().foregroundStyle(.white))
}
func sym(_ name: String, _ color: Color) -> some View { tile(color) { Image(systemName: name).font(.system(size: 11, weight: .semibold)) } }

struct Row: View {
    let title: String, desc: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) { Text(title); Text(desc).font(.caption).foregroundStyle(.secondary) }
    }
}

let iconChoices = [("red", "Đỏ", "AppIcon"), ("graphite", "Than chì", "AppIcon-graphite"), ("white", "Trắng", "AppIcon-white")]
func iconImage(_ file: String) -> NSImage? { Bundle.main.url(forResource: file, withExtension: "icns").flatMap { NSImage(contentsOf: $0) } }
func applySavedIcon() {  // launch: only the in-process Dock/app icon, Finder's custom icon is already set
    let c = UserDefaults.standard.string(forKey: "appIcon") ?? "red"
    if let f = iconChoices.first(where: { $0.0 == c })?.2, let img = iconImage(f) { NSApp.applicationIconImage = img }
}

struct GeneralPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("switchSound") var sound = false
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var needsApproval = SMAppService.mainApp.status == .requiresApproval
    @State private var error = ""
    @State private var autoUpdate = updater.updater.automaticallyChecksForUpdates
    let timer = Timer.publish(every: 1, tolerance: 0.5, on: .main, in: .common).autoconnect()
    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(get: { login }, set: { setLogin($0) })) { Row(title: "Khởi động cùng máy", desc: "Tự mở dKey khi đăng nhập.") }
                if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
                if needsApproval { Button("Mở Cài đặt Mục đăng nhập…") { SMAppService.openSystemSettingsLoginItems() } }
                Toggle(isOn: $autoUpdate) { Row(title: "Tự động kiểm tra cập nhật", desc: "Mỗi ngày một lần, chỉ hỏi GitHub có bản mới không.") }
                    .onChange(of: autoUpdate) { _, v in updater.updater.automaticallyChecksForUpdates = v }
                Toggle(isOn: $sound) { Row(title: "Âm thanh chuyển Việt / Anh", desc: "Phát tiếng nhẹ khi đổi chế độ gõ.") }
                    .onChange(of: sound) { _, v in switchSound = v }
            }
            Section {
                LabeledContent("Quyền Trợ năng") {
                    HStack {
                        Circle().fill(model.trusted ? .green : .orange).frame(width: 8, height: 8)
                        Text(model.trusted ? "Đã cấp" : "Chưa cấp")
                        if !model.trusted {
                            Button("Mở cài đặt…") {
                                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                            }
                        }
                    }
                }
            }
            Section {
                LabeledContent("Phím chuyển Việt / Anh") {
                    HStack {
                        if model.recording == .toggle { Text("Nhấn tổ hợp phím… (Esc để huỷ)").foregroundStyle(.secondary) }
                        else {
                            Text(model.hotkeyText).font(.system(.body, design: .rounded, weight: .medium))
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .background(.quaternary, in: Capsule())
                            Button("Đổi…") { handler.recordHotkey(.toggle) }.disabled(!model.trusted)
                        }
                    }
                }
                LabeledContent("Phím phục hồi từ") {
                    HStack(spacing: 6) {
                        if model.recording == .restore { Text("Nhấn phím… (Esc để huỷ)").foregroundStyle(.secondary) }
                        else {
                            Text(model.restoreHotkeyText).font(.system(.body, design: .rounded, weight: .medium))
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .background(.quaternary, in: Capsule())
                            Button("Đổi…") { handler.recordHotkey(.restore) }.disabled(!model.trusted)
                            if !model.restoreIsEsc {
                                Button("Esc") { saveHotkey(HotkeyBinding(mods: 0, key: 53, label: "Esc"), for: .restore) }
                            }
                            if model.restoreEnabled {
                                Button("Tắt") { saveHotkey(HotkeyBinding(mods: 0, key: -2, label: ""), for: .restore) }
                            }
                        }
                    }
                }
            } footer: {
                Text("Phím chuyển hỗ trợ bổ trợ đơn thuần (vd ⌃⇧). Phím phục hồi hoàn nhanh từ bị đổi sai (vd test → tét); khi dùng Esc và từ không đổi, Esc vẫn hoạt động bình thường.")
            }
        }
        .formStyle(.grouped)
        .onAppear { sync() }
        .onDisappear { handler.cancelRecording() }
        .onReceive(timer) { _ in sync() }
    }
    func sync() { model.refresh(); needsApproval = SMAppService.mainApp.status == .requiresApproval; login = SMAppService.mainApp.status == .enabled || needsApproval }
    func setLogin(_ on: Bool) {
        error = ""
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { self.error = error.localizedDescription }
        sync()
    }
}

struct TypingPage: View {
    @AppStorage("inputMethod") var methodRaw = InputMethod.telex.rawValue
    @AppStorage("oldTone") var oldTone = false
    @AppStorage("freeMark") var free = true
    @AppStorage("spellCheck") var spell = true
    @AppStorage("allowFjwz") var fjwz = false
    @AppStorage("bracketKeys") var bracket = true
    @AppStorage("restoreWords") var restore = true
    @AppStorage("autoCapitalize") var autoCap = false

    private var method: InputMethod { InputMethod(rawValue: methodRaw) ?? .telex }
    private var supportsBrackets: Bool { method == .telex || method == .telexVni }

    var body: some View {
        Form {
            Section {
                Picker("Kiểu gõ", selection: $methodRaw) {
                    ForEach(InputMethod.allCases) { m in Text(m.displayName).tag(m.rawValue) }
                }
            } footer: {
                Text(methodHint(method))
            }
            Section("Bỏ dấu") {
                Toggle(isOn: $oldTone) { Row(title: "Đặt dấu kiểu cũ", desc: "hòa, thủy. Tắt để dùng kiểu mới như EVKey: hoà, thuỷ.") }
                Toggle(isOn: $free) { Row(title: "Đặt dấu tự do", desc: "Bỏ dấu mũ/móc/đ ở cuối từ (nhana → nhân, dayd → đay).") }
                if supportsBrackets {
                    Toggle(isOn: $bracket) { Row(title: "Gõ [ thành ơ, ] thành ư", desc: "Giống EVKey / Unikey. Gõ đúp để ra dấu ngoặc.") }
                }
            }
            // Options that only work with spell check sit under it and appear only while it is on (a greyed-out ON switch read as stuck).
            Section {
                Toggle(isOn: $spell) { Row(title: "Kiểm tra chính tả", desc: "Chặn bỏ dấu ở từ sai chính tả. Tắt để bỏ dấu tự do mọi chuỗi.") }
                if spell {
                    Toggle(isOn: $restore) { Row(title: "Tự khôi phục từ tiếng Anh", desc: "window, google giữ nguyên khi gõ xong từ.") }
                    Toggle(isOn: $fjwz) { Row(title: "Cho phép f, j, w, z làm phụ âm đầu", desc: "Gõ được fá, jì, zậy, wá.") }
                }
            } header: {
                Text("Chính tả")
            } footer: {
                if !spell { Text("Bật Kiểm tra chính tả để dùng thêm: tự khôi phục từ tiếng Anh, cho phép f, j, w, z làm phụ âm đầu.") }
            }
            Section("Tự động") {
                Toggle(isOn: $autoCap) { Row(title: "Tự viết hoa đầu câu", desc: "Viết hoa chữ cái đầu sau Enter và dấu . ! ? kèm dấu cách.") }
            }
        }
        .animation(.default, value: spell)
        .animation(.default, value: methodRaw)
        .formStyle(.grouped)
        .onChange(of: methodRaw) { _, v in inputMethod = InputMethod(rawValue: v) ?? .telex; clearContext(); SettingsModel.shared.refresh() }
        .onChange(of: oldTone) { _, v in oldToneStyle = v }
        .onChange(of: free) { _, v in freeMark = v }
        .onChange(of: spell) { _, v in spellCheck = v }
        .onChange(of: fjwz) { _, v in allowFjwz = v }
        .onChange(of: bracket) { _, v in bracketKeys = v }
        .onChange(of: restore) { _, v in restoreWords = v }
        .onChange(of: autoCap) { _, v in autoCapitalize = v }
    }

    func methodHint(_ m: InputMethod) -> String {
        switch m {
        case .telex: return "Telex đầy đủ: aa, ee, oo, dd, w → ư/ă/ơ, s/f/r/x/j/z, [ → ơ, ] → ư."
        case .vni: return "VNI: 1-5 dấu thanh, 6 mũ, 7 móc, 8 trăng, 9 đ, 0 xoá dấu."
        case .simpleTelex1: return "Telex bỏ [ ] và không đổi w đứng lẻ thành ư."
        case .simpleTelex2: return "Telex bỏ [ ] và không đổi w ở đầu từ thành ư (vẫn hỗ trợ tw → tư)."
        case .telexVni: return "Kết hợp đồng thời cả phím Telex và phím số VNI."
        }
    }
}

struct MacroPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("enableMacro") var enabled = false
    @AppStorage("alwaysMacro") var always = false
    @State private var trigger = ""
    @State private var replacement = ""
    @State private var statusNote = ""

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $enabled) { Row(title: "Bật gõ tắt", desc: "Tự mở rộng từ viết tắt khi gõ dấu cách, Enter hoặc dấu câu.") }
                Toggle(isOn: $always) { Row(title: "Cho phép gõ tắt khi tắt tiếng Việt", desc: "Gõ tắt vẫn hoạt động ngay cả ở chế độ English (E).") }
                    .disabled(!enabled)
            }
            Section("Thêm / sửa từ gõ tắt") {
                HStack(spacing: 8) {
                    TextField("Viết tắt (vd: vn)", text: $trigger)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                    Image(systemName: "arrow.right").foregroundStyle(.secondary)
                    TextField("Thay bằng (vd: Việt Nam)", text: $replacement)
                        .textFieldStyle(.roundedBorder)
                    Button("Lưu") { addMacro() }
                        .disabled(trigger.trimmingCharacters(in: .whitespaces).isEmpty || replacement.isEmpty)
                }
            }
            Section {
                if model.macros.isEmpty {
                    Text("Chưa có từ gõ tắt nào. Bạn có thể thêm ở trên hoặc nhập trực tiếp file bảng gõ tắt từ EVKey.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    ForEach(model.macros) { entry in
                        HStack {
                            Text(entry.trigger).font(.system(.body, design: .monospaced, weight: .medium))
                                .frame(minWidth: 90, alignment: .leading)
                            Text("→").foregroundStyle(.secondary)
                            Text(entry.replacement).lineLimit(1)
                            Spacer()
                            Button {
                                trigger = entry.trigger; replacement = entry.replacement
                            } label: { Image(systemName: "pencil") }.buttonStyle(.borderless).help("Sửa")
                            Button(role: .destructive) {
                                MacroStore.shared.remove(id: entry.id)
                                model.refresh()
                            } label: { Image(systemName: "trash") }.buttonStyle(.borderless).help("Xoá")
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Bảng gõ tắt (\(model.macros.count))")
                    Spacer()
                    Button("Nhập file EVKey…") { importMacros() }.controlSize(.small)
                    Button("Xuất file…") { exportMacros() }.controlSize(.small).disabled(model.macros.isEmpty)
                }
            } footer: {
                if !statusNote.isEmpty { Text(statusNote) }
                else { Text("Tự khớp chữ hoa/thường thông minh: kh → không, Kh → Không, KH → KHÔNG.") }
            }
        }
        .formStyle(.grouped)
        .onAppear { model.refresh() }
        .onChange(of: enabled) { _, v in enableMacro = v }
        .onChange(of: always) { _, v in alwaysMacro = v }
    }

    func addMacro() {
        MacroStore.shared.upsert(trigger: trigger, replacement: replacement)
        trigger = ""; replacement = ""; statusNote = ""
        model.refresh()
    }

    func importMacros() {
        let p = NSOpenPanel()
        p.title = "Chọn file bảng gõ tắt EVKey / UniKey"
        p.allowedContentTypes = [.plainText]
        p.allowsMultipleSelection = false
        guard p.runModal() == .OK, let url = p.url, let content = try? String(contentsOf: url, encoding: .utf8) else { return }
        let parsed = MacroStore.parseText(content)
        for e in parsed { MacroStore.shared.upsert(trigger: e.trigger, replacement: e.replacement, persist: false) }
        MacroStore.shared.save()
        statusNote = "Đã nhập \(parsed.count) mục gõ tắt từ \(url.lastPathComponent)."
        model.refresh()
    }

    func exportMacros() {
        let p = NSSavePanel()
        p.title = "Xuất bảng gõ tắt"
        p.nameFieldStringValue = "dkey-macros.txt"
        p.allowedContentTypes = [.plainText]
        guard p.runModal() == .OK, let url = p.url else { return }
        let text = MacroStore.exportText(MacroStore.shared.entries)
        try? text.write(to: url, atomically: true, encoding: .utf8)
        statusNote = "Đã xuất \(MacroStore.shared.entries.count) mục ra \(url.lastPathComponent)."
    }
}

struct AppsPage: View {
    @ObservedObject var model = SettingsModel.shared
    @AppStorage("smartSwitch") var smart = true
    @AppStorage("excludeEnabled") var excludeOn = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $smart) { Row(title: "Nhớ Việt / Anh theo từng ứng dụng", desc: "Tự khôi phục trạng thái V/E khi chuyển qua lại giữa các ứng dụng (như EVKey).") }
                Toggle(isOn: $excludeOn) { Row(title: "Loại trừ ứng dụng", desc: "Tự động tắt tiếng Việt trong các ứng dụng thuộc danh sách bên dưới.") }
            }
            Section {
                if model.excludedApps.isEmpty {
                    Text("Chưa loại trừ ứng dụng nào.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    ForEach(model.excludedApps, id: \.self) { bid in
                        HStack(spacing: 10) {
                            Image(nsImage: appIcon(for: bid)).resizable().frame(width: 22, height: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(appName(for: bid))
                                Text(bid).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                AppRules.shared.removeExcluded(bid)
                                model.refresh(); refreshTitle()
                            } label: { Image(systemName: "minus.circle") }.buttonStyle(.borderless).help("Bỏ loại trừ")
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Ứng dụng loại trừ (\(model.excludedApps.count))")
                    Spacer()
                    Menu("+ Đang chạy") {
                        ForEach(runningRegularApps(), id: \.bundleID) { a in
                            Button(a.name) {
                                AppRules.shared.addExcluded(a.bundleID)
                                model.refresh(); refreshTitle()
                            }
                        }
                    }.controlSize(.small)
                    Button("Chọn .app…") { pickApp() }.controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { model.refresh() }
        .onChange(of: smart) { _, v in AppRules.shared.smartSwitch = v }
        .onChange(of: excludeOn) { _, v in AppRules.shared.excludeEnabled = v; refreshTitle() }
    }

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
        p.title = "Chọn ứng dụng muốn loại trừ"
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        p.allowedContentTypes = [.applicationBundle]
        p.allowsMultipleSelection = true
        guard p.runModal() == .OK else { return }
        for url in p.urls {
            if let bid = Bundle(url: url)?.bundleIdentifier {
                AppRules.shared.addExcluded(bid)
            }
        }
        model.refresh(); refreshTitle()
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
}

struct IconPage: View {
    @AppStorage("appIcon") var choice = "red"
    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    ForEach(iconChoices, id: \.0) { id, name, file in
                        Button { choose(id, file) } label: {
                            VStack(spacing: 6) {
                                Image(nsImage: iconImage(file) ?? NSImage()).resizable().frame(width: 76, height: 76)
                                Text(name)
                            }
                            .padding(10)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.accentColor, lineWidth: choice == id ? 3 : 0))
                        }.buttonStyle(.plain)
                    }
                }.frame(maxWidth: .infinity)
            }
            Section {
                Label("Đổi icon có thể khiến macOS hỏi lại quyền Trợ năng. Nếu biểu tượng trên thanh menu chuyển sang cảnh báo, hãy cấp lại quyền.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
            }
        }.formStyle(.grouped)
    }
    func choose(_ id: String, _ file: String) {
        choice = id
        let img = iconImage(file)
        NSWorkspace.shared.setIcon(id == "red" ? nil : img, forFile: Bundle.main.bundlePath, options: [])
        if let img { NSApp.applicationIconImage = img }
    }
}

struct AdvancedPage: View {
    @AppStorage("fixAutocomplete") var fix = true
    @AppStorage("chromeShiftLeft") var shiftLeft = false
    @State private var resetNote = false

    var body: some View {
        Form {
            Section("Sửa lỗi gợi ý tự điền") {
                Toggle(isOn: $fix) { Row(title: "Sửa lỗi gợi ý tự điền theo từng ứng dụng", desc: "Spotlight (AX), thanh địa chỉ trình duyệt, Excel… Không chèn ký tự phụ vào Terminal/editor.") }
                Picker("Chế độ trình duyệt Chromium", selection: $shiftLeft) {
                    Text("U+202F (EVKey kiểu 2 — khuyến nghị)").tag(false)
                    Text("Shift+Left (EVKey kiểu 1)").tag(true)
                }
                .disabled(!fix)
            }
            Section("Thiết lập mặc định") {
                HStack {
                    Row(title: "Khôi phục mặc định kiểu EVKey", desc: "Telex, kiểu dấu mới (oà uý), đặt dấu tự do, [ → ơ / ] → ư, phục hồi từ bằng Esc, nhớ theo app.")
                    Spacer()
                    Button("Khôi phục") { resetToEVKeyDefaults() }
                }
                if resetNote {
                    Text("Đã khôi phục thiết lập mặc định kiểu EVKey.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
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
        resetNote = true
    }
}

struct AboutPage: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            Text("dKey").font(.title.bold())
            Text("Bộ gõ tiếng Việt native cho macOS").foregroundStyle(.secondary)
            Text("Phiên bản \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                pill("Star trên GitHub", "star.fill", .primary, Color(nsColor: .windowBackgroundColor), "https://github.com/ninhhaidang/dkey")
                pill("Buy me a coffee", "cup.and.saucer.fill", Color(red: 1, green: 0.867, blue: 0), .black, "https://buymeacoffee.com/ninhhaidang")
            }.padding(.top, 12)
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

struct SettingsView: View {
    @AppStorage("settingsPage") var page = Page.general.rawValue
    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: Binding(get: { page }, set: { page = $0 ?? page })) { p in
                Label { Text(p.rawValue) } icon: { icon(p) }.tag(p.rawValue)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Group {
                switch Page(rawValue: page) ?? .general {
                case .general: GeneralPage()
                case .typing: TypingPage()
                case .macro: MacroPage()
                case .apps: AppsPage()
                case .icon: IconPage()
                case .advanced: AdvancedPage()
                case .about: AboutPage()
                }
            }
        }
        .frame(width: 740, height: 520)
    }
    @ViewBuilder func icon(_ p: Page) -> some View {
        switch p {
        case .general: sym("gearshape.fill", .gray)
        case .typing: sym("keyboard.fill", .blue)
        case .macro: sym("text.badge.plus", .green)
        case .apps: sym("app.badge.checkmark.fill", .purple)
        case .icon: tile(.red) { Text("đ").font(.system(size: 13, weight: .bold)) }
        case .advanced: sym("slider.horizontal.3", .gray)
        case .about: sym("info.circle.fill", .indigo)
        }
    }
}
