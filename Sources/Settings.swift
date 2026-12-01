import SwiftUI
import ServiceManagement
import Combine

// SwiftUI settings window. Globals in main.swift stay the source of truth for the event tap;
// @AppStorage + onChange keep them and UserDefaults in sync.

final class SettingsModel: ObservableObject {
    static let shared = SettingsModel()
    @Published var isRecording = false
    @Published var hotkeyText = ""
    @Published var trusted = false
    func refresh() { isRecording = recording; hotkeyText = symbols(hotkey.mods) + hotkey.label; trusted = tap != nil }
}

enum Page: String, CaseIterable, Identifiable {
    case general = "Chung", typing = "Gõ phím", icon = "Biểu tượng", advanced = "Nâng cao", about = "Giới thiệu"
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
                        if model.isRecording { Text("Nhấn tổ hợp phím… (Esc để huỷ)").foregroundStyle(.secondary) }
                        else {
                            Text(model.hotkeyText).font(.system(.body, design: .rounded, weight: .medium))
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .background(.quaternary, in: Capsule())
                            Button("Đổi…") { handler.recordHotkey() }.disabled(!model.trusted)
                        }
                    }
                }
            } footer: { Text("Có thể dùng phím bổ trợ đơn thuần, ví dụ ⌃⇧.") }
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
    @AppStorage("oldTone") var oldTone = true
    @AppStorage("restoreWords") var restore = true
    @AppStorage("bracketKeys") var bracket = false
    var body: some View {
        Form {
            Toggle(isOn: $oldTone) { Row(title: "Đặt dấu kiểu cũ", desc: "hòa, thủy. Tắt để dùng kiểu mới: hoà, thuỷ.") }
            Toggle(isOn: $restore) { Row(title: "Tự khôi phục từ tiếng Anh", desc: "window, google giữ nguyên khi gõ xong từ.") }
            Toggle(isOn: $bracket) { Row(title: "Gõ [ thành ơ, ] thành ư", desc: "Như Unikey. Gõ hai lần để ra chính dấu ngoặc.") }
        }
        .formStyle(.grouped)
        .onChange(of: oldTone) { _, v in oldToneStyle = v }
        .onChange(of: restore) { _, v in restoreWords = v }
        .onChange(of: bracket) { _, v in bracketKeys = v }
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
    var body: some View {
        Form { Toggle(isOn: $fix) { Row(title: "Sửa lỗi gợi ý tự điền", desc: "Thanh địa chỉ trình duyệt, Excel… Tắt nếu thấy ký tự lạ.") } }
            .formStyle(.grouped).onChange(of: fix) { _, v in fixAutocomplete = v }
    }
}

struct AboutPage: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            Text("dKey").font(.title.bold())
            Text("Bộ gõ Telex cho macOS").foregroundStyle(.secondary)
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
                case .icon: IconPage()
                case .advanced: AdvancedPage()
                case .about: AboutPage()
                }
            }
        }
        .frame(width: 700, height: 480)
    }
    @ViewBuilder func icon(_ p: Page) -> some View {
        switch p {
        case .general: sym("gearshape.fill", .gray)
        case .typing: sym("keyboard.fill", .blue)
        case .icon: tile(.red) { Text("đ").font(.system(size: 13, weight: .bold)) }
        case .advanced: sym("slider.horizontal.3", .gray)
        case .about: sym("info.circle.fill", .indigo)
        }
    }
}
