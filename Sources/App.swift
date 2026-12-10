import SwiftUI
import AppKit

enum Studio {
    static let ink = Color(red: 0.15, green: 0.16, blue: 0.17)
    static let muted = Color(red: 0.46, green: 0.47, blue: 0.47)
    static let canvas = Color(red: 0.965, green: 0.961, blue: 0.949)
    static let paper = Color.white
    static let line = Color(red: 0.90, green: 0.90, blue: 0.88)
    static let accent = Color(red: 0.86, green: 0.30, blue: 0.19)
    static let accentSoft = Color(red: 0.99, green: 0.94, blue: 0.91)
    static let sidebar = Color(red: 0.13, green: 0.15, blue: 0.16)
    static let sidebarMuted = Color(red: 0.63, green: 0.66, blue: 0.65)
    static let green = Color(red: 0.30, green: 0.64, blue: 0.44)
}

enum Page: String, CaseIterable, Identifiable {
    case mapping, light, presets
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mapping: return "按键映射"
        case .light: return "按键灯光"
        case .presets: return "模式与预设"
        }
    }
    var subtitle: String {
        switch self {
        case .mapping: return "让每一次按下，都更顺手。"
        case .light: return "为两颗按键选一个喜欢的光。"
        case .presets: return "从现成方案开始，快速设置设备。"
        }
    }
    var symbol: String {
        switch self {
        case .mapping: return "keyboard"
        case .light: return "lightbulb"
        case .presets: return "square.grid.2x2"
        }
    }
}

struct ContentView: View {
    private static let logo: NSImage? = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap { NSImage(contentsOf: $0) }
    @StateObject private var device = DeviceController()
    @StateObject private var recorder = KeyboardRecorder()
    @State private var page: Page = .mapping
    @State private var slot = 1
    @State private var gesture: Gesture = .click
    @State private var preset = "keyboard_lr"
    @State private var showRepeat = false
    @State private var detectedStroke: KeyStroke?

    private var mapping: Binding<Mapping> {
        Binding(get: { device.mapping(for: slot, gesture: gesture) },
                set: { device.mappings[device.mappingKey(slot: slot, gesture: gesture)] = $0 })
    }

    private var light: Binding<LightSetting> {
        Binding(get: { device.light(for: slot) },
                set: { device.lights[device.lightKey(slot: slot)] = $0 })
    }

    private var pressCount: Int {
        let value = mapping.wrappedValue
        let strokes = value.action == .keyboard ? [value.stroke] : value.steps
        return strokes.reduce(0) { $0 + $1.pressCount }
    }

    private var mappingValid: Bool {
        mapping.wrappedValue.action != .macro || (!mapping.wrappedValue.steps.isEmpty && pressCount <= 5)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(spacing: 0) {
                header
                Rectangle().fill(Studio.line).frame(height: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        status
                        if device.hasBank { bankSelector }
                        switch page {
                        case .mapping: mappingPage
                        case .light: lightPage
                        case .presets: presetsPage
                        }
                    }
                    .frame(maxWidth: 1110, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.top, 22)
                    .padding(.bottom, 30)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
                .background(Studio.canvas)
            }
        }
        .foregroundColor(Studio.ink)
        .frame(minWidth: 960, minHeight: 690)
        .preferredColorScheme(.light)
        .onAppear { device.refresh() }
        .onDisappear { recorder.stop() }
        .onChange(of: page) { _ in recorder.stop() }
        .onChange(of: slot) { _ in recorder.stop() }
        .onChange(of: gesture) { _ in recorder.stop() }
        .onChange(of: device.bank) { _ in recorder.stop() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                if let logo = Self.logo {
                    Image(nsImage: logo).resizable().interpolation(.high).frame(width: 38, height: 38)
                } else {
                    Image(systemName: "square.grid.2x1.fill")
                        .foregroundColor(.white).frame(width: 38, height: 38)
                        .background(Studio.accent, in: RoundedRectangle(cornerRadius: 11))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("FREE2").font(.system(size: 15, weight: .bold, design: .rounded)).tracking(1.4).foregroundColor(.white)
                    Text("配置工作台").font(.system(size: 11)).foregroundColor(Studio.sidebarMuted)
                }
            }
            .padding(.bottom, 37)

            Text("工作区").font(.system(size: 10, weight: .semibold)).tracking(1.2)
                .foregroundColor(Studio.sidebarMuted).padding(.horizontal, 12).padding(.bottom, 11)
            VStack(spacing: 5) {
                ForEach(Page.allCases) { item in
                    Button { page = item } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.symbol).font(.system(size: 15, weight: .medium)).frame(width: 19)
                            Text(item.title).font(.system(size: 13, weight: page == item ? .semibold : .medium))
                            Spacer()
                            if page == item { Circle().fill(Studio.accent).frame(width: 6, height: 6) }
                        }
                        .foregroundColor(page == item ? .white : Studio.sidebarMuted)
                        .padding(.horizontal, 12).frame(height: 41)
                        .background(page == item ? Color.white.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Spacer(minLength: 24)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Circle().fill(device.connected ? Studio.green : Color.gray).frame(width: 7, height: 7)
                    Text(device.connected ? "设备已连接" : "设备未连接")
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                }
                Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)
                if device.connected {
                    Text(device.model).font(.system(size: 13, weight: .medium)).foregroundColor(.white.opacity(0.90))
                    HStack {
                        Text("固件 \(device.firmware)")
                        Spacer(minLength: 4)
                        Text(device.battery == "未知" ? "电量未知" : "\(device.battery)%")
                    }.font(.system(size: 11)).foregroundColor(Studio.sidebarMuted)
                } else {
                    Text("连接 USB 后开始配置")
                        .font(.system(size: 11)).foregroundColor(Studio.sidebarMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(.horizontal, 18).padding(.top, 25).padding(.bottom, 20)
        .frame(width: 210)
        .frame(maxHeight: .infinity)
        .background(Studio.sidebar)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Circle().fill(Studio.accent).frame(width: 6, height: 6)
                    Text("FREE2  /  CONTROL STUDIO").font(.system(size: 10, weight: .bold)).tracking(1.3).foregroundColor(Studio.muted)
                }
                Text(page.title).font(.system(size: 25, weight: .bold))
                Text(page.subtitle).font(.system(size: 12)).foregroundColor(Studio.muted)
            }
            Spacer(minLength: 12)
            if !device.connected {
                if device.ports.count > 1 {
                    Picker("设备", selection: $device.selectedPath) {
                        Text("选择设备").tag("")
                        ForEach(device.ports) { port in Text((port.path as NSString).lastPathComponent).tag(port.path) }
                    }.labelsHidden().frame(width: 165)
                }
                Button { device.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(QuietButtonStyle()).help("重新扫描设备").disabled(device.busy)
                Button("连接设备") { device.connect() }
                    .buttonStyle(PrimaryButtonStyle()).disabled(device.busy || device.selectedPath.isEmpty)
            } else {
                HStack(spacing: 7) {
                    Circle().fill(Studio.green).frame(width: 7, height: 7)
                    Text("USB 已连接").font(.system(size: 12, weight: .medium))
                }.foregroundColor(Studio.muted).padding(.trailing, 4)
                Button("断开连接") { device.disconnect() }
                    .buttonStyle(QuietButtonStyle()).disabled(device.busy)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 19)
        .background(Studio.paper)
    }

    private var status: some View {
        HStack(spacing: 9) {
            Image(systemName: device.isError ? "exclamationmark.circle.fill" : (device.connected ? "checkmark.circle.fill" : "cable.connector"))
                .foregroundColor(device.isError ? Studio.accent : (device.connected ? Studio.green : Studio.muted))
            Text(device.notice).font(.system(size: 12)).foregroundColor(device.isError ? Studio.accent : Studio.muted)
                .textSelection(.enabled)
            Spacer(minLength: 0)
            if device.busy { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .background(device.isError ? Studio.accentSoft : Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(device.isError ? Studio.accent.opacity(0.18) : Studio.line.opacity(0.7)))
    }

    private var bankSelector: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("物理拨档").font(.system(size: 13, weight: .semibold))
                Text("请选择设备侧边开关当前所处的档位。")
                    .font(.system(size: 11)).foregroundColor(Studio.muted)
            }
            Spacer()
            Picker("物理拨档", selection: $device.bank) {
                Text("R").tag("R"); Text("M").tag("M"); Text("P").tag("P")
            }.pickerStyle(.segmented).labelsHidden().frame(width: 170)
        }.studioCard()
    }

    private var mappingPage: some View {
        HStack(alignment: .top, spacing: 18) {
            keyPanel(forLights: false).frame(width: 235)
            mappingEditor.frame(maxWidth: .infinity)
        }
    }

    private func keyPanel(forLights: Bool) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .firstTextBaseline) {
                Text("设备按键").font(.system(size: 15, weight: .bold))
                Spacer()
                Text("2 KEYS").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(0.6).foregroundColor(Studio.muted)
            }
            Text(forLights ? "选择要调整的按键灯" : "选择一颗按键开始配置")
                .font(.system(size: 11)).foregroundColor(Studio.muted)
                .padding(.top, -8)
            ForEach(1...2, id: \.self) { number in
                let current = device.mapping(for: number, gesture: gesture)
                Button { slot = number } label: {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(slot == number ? Studio.accent : Color(red: 0.91, green: 0.91, blue: 0.89))
                                .frame(width: 43, height: 43)
                            Text("0\(number)").font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundColor(slot == number ? .white : Studio.ink)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("按键 \(number)").font(.system(size: 13, weight: .semibold)).foregroundColor(Studio.ink)
                            Text(forLights ? "K\(number) 灯光" : current.summary)
                                .font(.system(size: 11)).foregroundColor(Studio.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if slot == number { Image(systemName: "checkmark.circle.fill").foregroundColor(Studio.accent).font(.system(size: 13)) }
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(slot == number ? Studio.accentSoft : Studio.canvas.opacity(0.75), in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(slot == number ? Studio.accent.opacity(0.4) : Studio.line))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Rectangle().fill(Studio.line).frame(height: 1).padding(.vertical, 2)
            if !forLights {
                Button {
                    if recorder.activeID == "diagnostic" {
                        recorder.stop()
                    } else {
                        detectedStroke = nil
                        recorder.start(id: "diagnostic") { detectedStroke = $0 }
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "keyboard")
                        Text(recorder.activeID == "diagnostic" ? "等待按键…" : "检测按键输出")
                        Spacer(minLength: 0)
                        if recorder.activeID == "diagnostic" { Text("取消").foregroundColor(Studio.accent) }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Studio.ink)
                    .padding(10)
                    .background(recorder.activeID == "diagnostic" ? Studio.accentSoft : Studio.canvas, in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(recorder.activeID == "diagnostic" ? Studio.accent.opacity(0.5) : Studio.line))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                if let detectedStroke {
                    Text("收到：\(detectedStroke.summary)")
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(Studio.accent)
                } else if recorder.activeID == "diagnostic" {
                    Text(recorder.hint).font(.system(size: 10)).foregroundColor(Studio.muted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("按实体键查看输入，不修改映射。")
                        .font(.system(size: 10)).foregroundColor(Studio.muted)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle").font(.system(size: 12)).padding(.top, 1)
                Text(forLights ? "灯光无法从设备读回，请以实物效果为准。" : "这里显示草稿和本机记录。USB 按键可能仍是内置功能，请拔线连蓝牙验证自定义映射。")
                    .fixedSize(horizontal: false, vertical: true)
            }.font(.system(size: 11)).foregroundColor(Studio.muted)
        }.studioCard()
    }

    private var mappingEditor: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("按键 0\(slot)").font(.system(size: 18, weight: .bold))
                    Text("设置按下时执行的动作").font(.system(size: 11)).foregroundColor(Studio.muted)
                }
                Spacer()
                Text("K\(slot)").font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(Studio.accent).padding(.horizontal, 9).padding(.vertical, 5)
                    .background(Studio.accentSoft, in: Capsule())
            }
            Rectangle().fill(Studio.line).frame(height: 1)
            VStack(alignment: .leading, spacing: 9) {
                sectionLabel("触发方式", detail: nil)
                HStack(spacing: 7) {
                    ForEach(Gesture.allCases) { item in
                        Button { gesture = item } label: {
                            Text(item.label).frame(maxWidth: .infinity).frame(height: 33)
                        }.buttonStyle(ChoiceButtonStyle(selected: gesture == item))
                    }
                }
                if gesture != .click {
                    Text("双击和长按是否执行取决于固件；长按触发动作，不代表持续按住。")
                        .font(.system(size: 11)).foregroundColor(Studio.muted)
                }
            }
            VStack(alignment: .leading, spacing: 9) {
                sectionLabel("动作类型", detail: nil)
                HStack(spacing: 7) {
                    ForEach(ActionKind.allCases) { kind in
                        Button { recorder.stop(); mapping.wrappedValue.action = kind } label: {
                            HStack(spacing: 6) {
                                Image(systemName: kind.icon)
                                Text(kind.shortLabel)
                            }.frame(maxWidth: .infinity).frame(height: 35)
                        }.buttonStyle(ChoiceButtonStyle(selected: mapping.wrappedValue.action == kind))
                    }
                }
            }
            switch mapping.wrappedValue.action {
            case .keyboard:
                StrokeEditor(stroke: mapping.stroke, captureID: "main", recorder: recorder)
            case .phone:
                phoneEditor
            case .macro:
                macroEditor
            }
            repeatEditor
            Rectangle().fill(Studio.line).frame(height: 1)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(mappingState).font(.system(size: 11, weight: .semibold)).foregroundColor(Studio.muted)
                    Text("发送后拔掉 USB，连接蓝牙测试")
                        .font(.system(size: 10)).foregroundColor(Studio.muted)
                }
                Spacer(minLength: 8)
                Button("发送到按键 \(slot)") { recorder.stop(); device.sendMapping(slot: slot, gesture: gesture) }
                    .buttonStyle(PrimaryButtonStyle()).disabled(!device.connected || device.busy || !mappingValid || recorder.activeID != nil)
            }
        }.studioCard(padding: 20)
    }

    private var mappingState: String {
        let key = device.mappingKey(slot: slot, gesture: gesture)
        guard let sent = device.sentMappings[key] else {
            return device.mappings[key] == nil ? "尚无本机发送记录" : "有未发送的修改"
        }
        return sent == mapping.wrappedValue ? "本机最近已发送" : "有未发送的修改"
    }

    private var phoneEditor: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionLabel("手机动作", detail: "效果取决于目标系统和应用")
            Picker("手机动作", selection: mapping.phoneAction) {
                ForEach(Free2Protocol.phoneActions, id: \.id) { item in Text(item.label).tag(item.id) }
            }.labelsHidden().frame(maxWidth: 280, alignment: .leading)
        }
    }

    private var macroEditor: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionLabel("按顺序执行", detail: "\(pressCount) / 5 次按键")
            ForEach(mapping.wrappedValue.steps.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("步骤 \(index + 1)").font(.system(size: 11, weight: .semibold)).foregroundColor(Studio.muted)
                        Spacer()
                        Button { recorder.stop(); mapping.wrappedValue.steps.remove(at: index) } label: {
                            Image(systemName: "trash").font(.system(size: 11))
                        }.buttonStyle(.plain).foregroundColor(Studio.muted)
                            .help("移除步骤").disabled(mapping.wrappedValue.steps.count <= 1)
                    }
                    StrokeEditor(stroke: mapping.steps[index], captureID: "step-\(index)", recorder: recorder, compact: true)
                }
            }
            HStack(spacing: 12) {
                Button { mapping.wrappedValue.steps.append(KeyStroke()) } label: { Label("添加步骤", systemImage: "plus") }
                    .buttonStyle(QuietButtonStyle()).disabled(pressCount >= 5)
                Spacer()
                Stepper("间隔 \(mapping.wrappedValue.waitMilliseconds) 毫秒", value: mapping.waitMilliseconds, in: 10...1000, step: 10)
                    .font(.system(size: 11)).fixedSize()
            }
            Text(pressCount > 5 ? "超出设备容量，请减少按键或修饰键后再发送。" : "每个宏最多 5 次按键；Command 等修饰键也计入。")
                .font(.system(size: 11)).foregroundColor(pressCount > 5 ? Studio.accent : Studio.muted)
        }
    }

    private var repeatEditor: some View {
        DisclosureGroup(isExpanded: $showRepeat) {
            HStack(spacing: 18) {
                Toggle("无限循环", isOn: mapping.repeatForever).toggleStyle(.checkbox)
                if !mapping.wrappedValue.repeatForever {
                    Stepper("执行 \(mapping.wrappedValue.repeatCount) 次", value: mapping.repeatCount, in: 1...999).fixedSize()
                }
                Spacer(minLength: 0)
            }.font(.system(size: 12)).padding(.top, 10)
        } label: {
            HStack {
                Text("重复设置").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(mapping.wrappedValue.repeatForever ? "无限循环" : "执行 \(mapping.wrappedValue.repeatCount) 次")
                    .font(.system(size: 11)).foregroundColor(Studio.muted)
            }
        }.accentColor(Studio.muted)
    }

    private var lightPage: some View {
        HStack(alignment: .top, spacing: 18) {
            keyPanel(forLights: true).frame(width: 235)
            lightEditor.frame(maxWidth: .infinity)
        }
    }

    private var lightEditor: some View {
        VStack(alignment: .leading, spacing: 19) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("按键 0\(slot) 的灯光").font(.system(size: 18, weight: .bold))
                    Text("每颗按键灯都可以单独设置").font(.system(size: 11)).foregroundColor(Studio.muted)
                }
                Spacer()
                Image(systemName: "lightbulb.fill").font(.system(size: 19)).foregroundColor(Studio.accent)
                    .frame(width: 42, height: 42).background(Studio.accentSoft, in: RoundedRectangle(cornerRadius: 12))
            }
            Rectangle().fill(Studio.line).frame(height: 1)
            sectionLabel("灯光效果", detail: nil)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                ForEach(LightMode.allCases) { mode in
                    Button { light.wrappedValue.mode = mode } label: {
                        HStack(spacing: 10) {
                            Image(systemName: mode.icon).font(.system(size: 15)).frame(width: 24)
                            Text(mode.label).font(.system(size: 12, weight: .medium))
                            Spacer()
                            if light.wrappedValue.mode == mode { Image(systemName: "checkmark.circle.fill") }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
                    }.buttonStyle(OptionCardStyle(selected: light.wrappedValue.mode == mode))
                }
            }
            if light.wrappedValue.mode == .solid {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        ColorPicker("选择颜色", selection: colorBinding, supportsOpacity: false)
                        Spacer()
                        Text(String(format: "#%02X%02X%02X", light.wrappedValue.red, light.wrappedValue.green, light.wrappedValue.blue))
                            .font(.system(size: 12, design: .monospaced)).foregroundColor(Studio.muted)
                    }
                    HStack(spacing: 12) {
                        Text("亮度").font(.system(size: 12))
                        Slider(value: Binding(get: { Double(light.wrappedValue.brightness) },
                                              set: { light.wrappedValue.brightness = Int($0.rounded()) }), in: 1...100)
                            .accentColor(Studio.accent)
                        Text("\(light.wrappedValue.brightness)%").font(.system(size: 12, design: .monospaced)).frame(width: 42, alignment: .trailing)
                    }
                }.padding(14).background(Studio.canvas, in: RoundedRectangle(cornerRadius: 10))
            } else {
                Text(light.wrappedValue.mode == .rainbow ? "彩虹动态为设备内置灯效。" : "发送后请观察设备上的实际灯光效果。")
                    .font(.system(size: 11)).foregroundColor(Studio.muted)
            }
            Rectangle().fill(Studio.line).frame(height: 1)
            HStack {
                Text("灯光设置无法从设备读回")
                    .font(.system(size: 11)).foregroundColor(Studio.muted)
                Spacer()
                Button("发送灯光设置") { device.sendLight(slot: slot) }
                    .buttonStyle(PrimaryButtonStyle()).disabled(!device.connected || device.busy)
            }
        }.studioCard(padding: 20)
    }

    private var colorBinding: Binding<Color> {
        Binding(get: {
            Color(red: Double(light.wrappedValue.red) / 255,
                  green: Double(light.wrappedValue.green) / 255,
                  blue: Double(light.wrappedValue.blue) / 255)
        }, set: { color in
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            light.wrappedValue.red = Int((rgb.redComponent * 255).rounded())
            light.wrappedValue.green = Int((rgb.greenComponent * 255).rounded())
            light.wrappedValue.blue = Int((rgb.blueComponent * 255).rounded())
        })
    }

    private var presetsPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("选择一个预设").font(.system(size: 18, weight: .bold))
                        Text("选择后发送到设备，可作为自定义映射的起点。")
                            .font(.system(size: 11)).foregroundColor(Studio.muted)
                    }
                    Spacer()
                    Text("8 个方案").font(.system(size: 11)).foregroundColor(Studio.muted)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                    ForEach(Free2Protocol.presets, id: \.id) { item in
                        Button { preset = item.id } label: {
                            HStack(spacing: 11) {
                                Image(systemName: presetIcon(item.id)).font(.system(size: 15))
                                    .frame(width: 34, height: 34).background(Color.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 9))
                                Text(item.name).font(.system(size: 12, weight: .medium))
                                Spacer(minLength: 4)
                                if preset == item.id { Image(systemName: "checkmark.circle.fill") }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                        }.buttonStyle(OptionCardStyle(selected: preset == item.id))
                    }
                }
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle").foregroundColor(Studio.accent)
                    Text("应用预设可能覆盖已有按键映射。")
                        .font(.system(size: 11)).foregroundColor(Studio.muted)
                    Spacer()
                    Button("应用预设") { device.sendPreset(preset) }
                        .buttonStyle(PrimaryButtonStyle()).disabled(!device.connected || device.busy)
                }
            }.studioCard(padding: 20)
            VStack(alignment: .leading, spacing: 14) {
                Text("关于侧边模式灯").font(.system(size: 14, weight: .bold))
                HStack(spacing: 12) {
                    ModeIndicator(symbol: "speaker.wave.2", label: "音量")
                    ModeIndicator(symbol: "arrow.left.arrow.right", label: "左右")
                    ModeIndicator(symbol: "arrow.up.arrow.down", label: "上下")
                    ModeIndicator(symbol: "music.note", label: "音乐")
                }
                Text("这些是常见标识，具体含义取决于固件。模式灯通常通过设备功能键切换，当前无法读取或单独配置。")
                    .font(.system(size: 11)).foregroundColor(Studio.muted).fixedSize(horizontal: false, vertical: true)
            }.studioCard(padding: 20)
        }
    }

    private func presetIcon(_ id: String) -> String {
        switch id {
        case "pageturn_android": return "book"
        case "keyboard_lr": return "arrow.left.arrow.right"
        case "keyboard_pud": return "doc.text"
        case "keyboard_cv": return "doc.on.doc"
        case "mouse_1": return "play.rectangle"
        case "mouse_2": return "music.note"
        case "keyboard_ud": return "arrow.up.arrow.down"
        default: return "camera"
        }
    }
}

struct ModeIndicator: View {
    let symbol: String
    let label: String
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).foregroundColor(Studio.muted)
            Text(label).foregroundColor(Studio.muted)
        }.font(.system(size: 11)).padding(.horizontal, 11).padding(.vertical, 8)
            .background(Studio.canvas, in: Capsule())
    }
}

struct StrokeEditor: View {
    @Binding var stroke: KeyStroke
    let captureID: String
    @ObservedObject var recorder: KeyboardRecorder
    var compact = false

    private var recording: Bool { recorder.activeID == captureID }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if !compact { sectionLabel("按键组合", detail: "可直接录入组合键") }
            Button {
                if recording {
                    recorder.stop()
                } else {
                    recorder.start(id: captureID) { captured in
                        var value = captured
                        value.id = stroke.id
                        stroke = value
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: recording ? "keyboard.badge.ellipsis" : "keyboard")
                        .font(.system(size: 16, weight: .medium)).foregroundColor(Studio.accent)
                        .frame(width: 37, height: 37).background(.white, in: RoundedRectangle(cornerRadius: 9))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recording ? "正在录入…" : stroke.summary)
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Studio.ink).lineLimit(1)
                        Text(recording ? recorder.hint : "点击后按下按键或快捷键")
                            .font(.system(size: 10)).foregroundColor(recording ? Studio.accent : Studio.muted).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text(recording ? "取消" : "录入")
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(Studio.accent)
                }
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(recording ? Studio.accentSoft : Studio.canvas, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(recording ? Studio.accent : Studio.line))
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            HStack(spacing: 6) {
                Text("修饰键").font(.system(size: 10)).foregroundColor(Studio.muted).padding(.trailing, 2)
                modifierChip("⌘", name: "Command", binding: $stroke.command, disabled: stroke.key.hasPrefix("Meta"))
                modifierChip("⌥", name: "Option", binding: $stroke.option, disabled: stroke.key.hasPrefix("Alt"))
                modifierChip("⌃", name: "Control", binding: $stroke.control, disabled: stroke.key.hasPrefix("Control"))
                modifierChip("⇧", name: "Shift", binding: $stroke.shift, disabled: stroke.key.hasPrefix("Shift"))
                Spacer(minLength: 4)
                Menu {
                    ForEach(Free2Protocol.groups, id: \.self) { group in
                        Menu(group) {
                            ForEach(Free2Protocol.keys.filter { $0.group == group }) { key in
                                Button(key.label) { select(key.id) }
                            }
                        }
                    }
                } label: {
                    Text("从列表选择")
                }.menuStyle(.borderlessButton).fixedSize().font(.system(size: 11)).foregroundColor(Studio.muted)
            }
            if !compact {
                Text("支持 Esc、Tab 和单独的修饰键；媒体键可从列表选择。\n按标准美式物理键位识别；系统保留快捷键请用列表和修饰键配置。")
                    .font(.system(size: 10)).foregroundColor(Studio.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func modifierChip(_ title: String, name: String, binding: Binding<Bool>, disabled: Bool) -> some View {
        Button { binding.wrappedValue.toggle() } label: {
            Text(title).font(.system(size: 13, weight: .medium)).frame(width: 28, height: 25)
        }
        .buttonStyle(ChoiceButtonStyle(selected: binding.wrappedValue))
        .accessibilityLabel(name)
        .disabled(disabled)
    }

    private func select(_ key: String) {
        recorder.stop()
        stroke.key = key
        if key.hasPrefix("Meta") { stroke.command = false }
        if key.hasPrefix("Alt") { stroke.option = false }
        if key.hasPrefix("Control") { stroke.control = false }
        if key.hasPrefix("Shift") { stroke.shift = false }
    }
}

private func sectionLabel(_ title: String, detail: String?) -> some View {
    HStack {
        Text(title).font(.system(size: 12, weight: .semibold))
        Spacer()
        if let detail { Text(detail).font(.system(size: 10)).foregroundColor(Studio.muted) }
    }
}

extension KeyStroke {
    var pressCount: Int { 1 + (command ? 1 : 0) + (option ? 1 : 0) + (control ? 1 : 0) + (shift ? 1 : 0) }
    var summary: String {
        let modifiers = (control ? "⌃ " : "") + (option ? "⌥ " : "") + (shift ? "⇧ " : "") + (command ? "⌘ " : "")
        return modifiers + (Free2Protocol.keys.first(where: { $0.id == key })?.label ?? key)
    }
}

extension Mapping {
    var summary: String {
        switch action {
        case .keyboard: return stroke.summary
        case .phone: return Free2Protocol.phoneActions.first(where: { $0.id == phoneAction })?.label ?? "手机动作"
        case .macro: return "键盘宏 · \(steps.count) 步"
        }
    }
}

extension ActionKind {
    var shortLabel: String {
        switch self { case .keyboard: return "键盘快捷键"; case .phone: return "手机动作"; case .macro: return "键盘宏" }
    }
    var icon: String {
        switch self { case .keyboard: return "keyboard"; case .phone: return "hand.tap"; case .macro: return "list.number" }
    }
}

extension LightMode {
    var icon: String {
        switch self { case .off: return "lightbulb.slash"; case .lucky: return "sparkles"; case .rainbow: return "circle.lefthalf.filled"; case .solid: return "paintpalette" }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
            .padding(.horizontal, 16).frame(height: 34)
            .background(Studio.accent.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.38), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .medium)).foregroundColor(Studio.ink.opacity(enabled ? 1 : 0.4))
            .padding(.horizontal, 12).frame(height: 34)
            .background(configuration.isPressed ? Studio.line : Color.white, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Studio.line))
    }
}

struct ChoiceButtonStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: selected ? .semibold : .medium))
            .foregroundColor(selected ? Studio.accent : Studio.muted)
            .background(selected ? Studio.accentSoft : (configuration.isPressed ? Studio.line : Studio.canvas.opacity(0.8)), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Studio.accent.opacity(0.35) : Studio.line.opacity(0.75)))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct OptionCardStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundColor(selected ? Studio.accent : Studio.ink)
            .background(selected ? Studio.accentSoft : (configuration.isPressed ? Studio.line : Studio.canvas.opacity(0.65)), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Studio.accent.opacity(0.45) : Studio.line))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    func studioCard(padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Studio.paper, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Studio.line.opacity(0.8)))
    }
}

struct Free2App: App {
    var body: some Scene {
        WindowGroup("Free2 配置器") { ContentView() }
            .defaultSize(width: 1120, height: 800)
    }
}

@main
struct Entry {
    static func main() {
        if CommandLine.arguments.contains("--probe") {
            do {
                let ports = DeviceDiscovery.find()
                guard ports.count == 1 else {
                    fputs("需要恰好一台 Free2，当前发现 \(ports.count) 台。\n", stderr)
                    exit(1)
                }
                let device = try SerialDevice(path: ports[0].path)
                let model = try device.query("model")
                guard DeviceController.supports(model) else { throw SerialError.unsupportedModel(model) }
                let firmware = try device.query("firmware")
                let battery = try device.query("battery")
                let result = try JSONSerialization.data(withJSONObject: ["model": model, "firmware": firmware, "battery": battery], options: .sortedKeys)
                print(String(decoding: result, as: UTF8.self))
            } catch {
                fputs("\(error.localizedDescription)\n", stderr)
                exit(1)
            }
        } else {
            Free2App.main()
        }
    }
}
