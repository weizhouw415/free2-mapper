import SwiftUI
import AppKit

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
    var symbol: String {
        switch self {
        case .mapping: return "keyboard"
        case .light: return "lightbulb.led"
        case .presets: return "slider.horizontal.3"
        }
    }
}

struct ContentView: View {
    private static let logo: NSImage? = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap { NSImage(contentsOf: $0) }
    @StateObject private var device = DeviceController()
    @State private var page: Page = .mapping
    @State private var slot = 1
    @State private var gesture: Gesture = .click
    @State private var preset = "keyboard_lr"

    private var mapping: Binding<Mapping> {
        Binding(get: { device.mapping(for: slot, gesture: gesture) },
                set: { device.mappings[device.mappingKey(slot: slot, gesture: gesture)] = $0 })
    }

    private var light: Binding<LightSetting> {
        Binding(get: { device.light(for: slot) },
                set: { device.lights[device.lightKey(slot: slot)] = $0 })
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        status
                        if device.hasBank { bankSelector }
                        switch page {
                        case .mapping: mappingPage
                        case .light: lightPage
                        case .presets: presetsPage
                        }
                    }
                    .frame(maxWidth: 760, alignment: .leading)
                    .padding(28)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
        }
        .frame(minWidth: 960, minHeight: 690)
        .onAppear { device.refresh() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                if let logo = Self.logo {
                    Image(nsImage: logo).resizable().interpolation(.high).frame(width: 42, height: 42)
                } else {
                    Image(systemName: "square.grid.2x1.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 11))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Free2 配置器").font(.headline)
                    Text("按自己的习惯使用").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.bottom, 28)
            ForEach(Page.allCases) { item in
                Button { page = item } label: {
                    Label(item.title, systemImage: item.symbol)
                        .font(.system(size: 14, weight: page == item ? .semibold : .regular))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(page == item ? Color.accentColor.opacity(0.13) : .clear,
                                    in: RoundedRectangle(cornerRadius: 9))
                        .foregroundStyle(page == item ? Color.accentColor : Color.primary)
                }.buttonStyle(.plain)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Circle().fill(device.connected ? Color.green : Color.secondary.opacity(0.45)).frame(width: 7, height: 7)
                    Text(device.connected ? "设备已连接" : "设备未连接").font(.callout.weight(.medium))
                }
                if device.connected {
                    Text("\(device.model)  ·  \(device.firmware)").font(.caption).foregroundStyle(.secondary)
                    Text("电量 \(device.battery == "未知" ? "未知" : device.battery + "%")")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("请使用 USB 数据线连接").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 11))
        }
        .padding(20)
        .frame(width: 220)
        .background(Color(nsColor: .underPageBackgroundColor).opacity(0.55))
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title).font(.system(size: 24, weight: .bold))
                Text("HanLinYue Free2 · USB 配置").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if !device.connected {
                if device.ports.count > 1 {
                    Picker("设备", selection: $device.selectedPath) {
                        Text("请选择设备").tag("")
                        ForEach(device.ports) { port in Text((port.path as NSString).lastPathComponent).tag(port.path) }
                    }.frame(width: 190)
                }
                Button("重新扫描") { device.refresh() }.disabled(device.busy)
                Button("连接设备") { device.connect() }
                    .buttonStyle(.borderedProminent)
                    .disabled(device.busy || device.selectedPath.isEmpty)
            } else {
                Button("断开连接") { device.disconnect() }.disabled(device.busy)
            }
        }.padding(.horizontal, 28).padding(.vertical, 22)
    }

    private var status: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: device.isError ? "exclamationmark.circle.fill" : "info.circle.fill")
                .foregroundStyle(device.isError ? Color.orange : Color.accentColor)
            Text(device.notice).font(.callout).textSelection(.enabled)
            Spacer(minLength: 0)
            if device.busy { ProgressView().controlSize(.small) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((device.isError ? Color.orange : Color.accentColor).opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private var bankSelector: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("物理拨档").font(.headline)
                Text("请选择设备侧边开关当前所处的档位。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("物理拨档", selection: $device.bank) {
                Text("R").tag("R"); Text("M").tag("M"); Text("P").tag("P")
            }.pickerStyle(.segmented).labelsHidden().frame(width: 180)
        }.card()
    }

    private var slotPicker: some View {
        HStack(spacing: 10) {
            ForEach(1...2, id: \.self) { number in
                Button { slot = number } label: {
                    HStack(spacing: 10) {
                        Text("0\(number)").font(.system(.body, design: .monospaced, weight: .bold))
                            .frame(width: 38, height: 38)
                            .background(slot == number ? Color.accentColor : Color.secondary.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(slot == number ? Color.white : Color.primary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("按键 \(number)").fontWeight(.semibold)
                            Text("K\(number)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(10).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(slot == number ? Color.accentColor.opacity(0.09) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(slot == number ? Color.accentColor : Color.secondary.opacity(0.15)))
            }
        }
    }

    private var mappingPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("选择要配置的按键").font(.headline)
            slotPicker
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("触发方式").font(.headline)
                    Spacer()
                    Picker("触发方式", selection: $gesture) {
                        ForEach(Gesture.allCases) { Text($0.label).tag($0) }
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 240)
                }
                if gesture != .click {
                    Text("双击和长按是否执行由固件决定；长按映射是触发动作，不代表持续按住键盘。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Divider()
                Picker("动作类型", selection: mapping.action) {
                    ForEach(ActionKind.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                switch mapping.wrappedValue.action {
                case .keyboard:
                    StrokeEditor(stroke: mapping.stroke)
                case .phone:
                    Picker("手机动作", selection: mapping.phoneAction) {
                        ForEach(Free2Protocol.phoneActions, id: \.id) { item in Text(item.label).tag(item.id) }
                    }.frame(maxWidth: 390)
                    Text("手机动作的效果取决于目标系统和应用。")
                        .font(.caption).foregroundStyle(.secondary)
                case .macro:
                    macroEditor
                }
                Divider()
                repeatEditor
            }.card()
            HStack {
                let key = device.mappingKey(slot: slot, gesture: gesture)
                Text(device.sentMappings[key] == nil ? "当前显示的是编辑草稿，并非设备读回值。" : "此位置显示本机最近发送的记录，不代表设备当前值。")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("写入按键 \(slot)") { device.sendMapping(slot: slot, gesture: gesture) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(!device.connected || device.busy)
            }
        }
    }

    private var macroEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("依次执行的按键").fontWeight(.semibold)
            ForEach(mapping.steps) { step in
                HStack(alignment: .top, spacing: 8) {
                    StrokeEditor(stroke: step)
                    Button(role: .destructive) {
                        mapping.wrappedValue.steps.removeAll { $0.id == step.wrappedValue.id }
                    } label: { Image(systemName: "trash") }
                    .help("移除此步骤")
                }
                Divider()
            }
            HStack {
                Button("添加步骤", systemImage: "plus") { mapping.wrappedValue.steps.append(KeyStroke()) }
                    .disabled(mapping.wrappedValue.steps.count >= 5)
                Spacer()
                Stepper("间隔 \(mapping.wrappedValue.waitMilliseconds) 毫秒", value: mapping.waitMilliseconds, in: 10...1000, step: 10)
                    .fixedSize()
            }
            Text("保守限制：每个宏最多包含 5 次按键，⌘ 等修饰键也计入。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var repeatEditor: some View {
        HStack(spacing: 20) {
            Toggle("无限循环", isOn: mapping.repeatForever)
            if !mapping.wrappedValue.repeatForever {
                Stepper("执行 \(mapping.wrappedValue.repeatCount) 次", value: mapping.repeatCount, in: 1...999)
                    .fixedSize()
            }
            Spacer()
        }
    }

    private var lightPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("选择要配置的按键灯").font(.headline)
            slotPicker
            VStack(alignment: .leading, spacing: 16) {
                Text("灯光效果").font(.headline)
                Picker("灯光效果", selection: light.mode) {
                    ForEach(LightMode.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                if light.wrappedValue.mode == .solid {
                    HStack {
                        ColorPicker("颜色", selection: colorBinding, supportsOpacity: false)
                        Spacer()
                        Text(String(format: "#%02X%02X%02X", light.wrappedValue.red, light.wrappedValue.green, light.wrappedValue.blue))
                            .font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("亮度").frame(width: 48, alignment: .leading)
                        Slider(value: Binding(get: { Double(light.wrappedValue.brightness) },
                                              set: { light.wrappedValue.brightness = Int($0.rounded()) }), in: 1...100)
                        Text("\(light.wrappedValue.brightness)%").monospacedDigit().frame(width: 45, alignment: .trailing)
                    }
                } else if light.wrappedValue.mode == .rainbow {
                    Text("彩虹动态是设备内置灯效；两颗按键灯可分别设置。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.card()
            HStack {
                Text("灯光值无法从设备读回；请观察实物确认效果。")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("写入按键 \(slot) 灯光") { device.sendLight(slot: slot) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(!device.connected || device.busy)
            }
        }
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
            VStack(alignment: .leading, spacing: 12) {
                Text("侧边四个模式指示灯").font(.headline)
                HStack(spacing: 24) {
                    ModeIndicator(symbol: "speaker.wave.2", label: "音量")
                    ModeIndicator(symbol: "arrow.left.arrow.right", label: "左右")
                    ModeIndicator(symbol: "arrow.up.arrow.down", label: "上下")
                    ModeIndicator(symbol: "music.note", label: "音乐")
                }.frame(maxWidth: .infinity, alignment: .leading)
                Text("以上是常见标识，具体含义取决于固件。这些灯用于指示设备工作模式，通常通过设备功能键切换。当前协议没有已确认的命令可读取、单独点亮或为四个灯分别写入配置。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.card()
            VStack(alignment: .leading, spacing: 14) {
                Text("设备预设").font(.headline)
                Text("预设会改变按键功能，与侧边四个指示灯不是一一对应的配置。")
                    .font(.callout).foregroundStyle(.secondary)
                Picker("预设方案", selection: $preset) {
                    ForEach(Free2Protocol.presets, id: \.id) { item in Text(item.name).tag(item.id) }
                }.frame(maxWidth: 400)
                HStack {
                    Text("应用预设可能覆盖已有按键映射。")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("应用预设") { device.sendPreset(preset) }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .disabled(!device.connected || device.busy)
                }
            }.card()
        }
    }
}

struct ModeIndicator: View {
    let symbol: String
    let label: String
    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 17)).frame(height: 22)
            Circle().fill(Color.secondary.opacity(0.3)).frame(width: 7, height: 7)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.frame(width: 52)
    }
}

struct StrokeEditor: View {
    @Binding var stroke: KeyStroke
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("按键", selection: $stroke.key) {
                ForEach(Free2Protocol.groups, id: \.self) { group in
                    Section(group) {
                        ForEach(Free2Protocol.keys.filter { $0.group == group }) { key in Text(key.label).tag(key.id) }
                    }
                }
            }.frame(maxWidth: 390)
            HStack(spacing: 12) {
                Text("修饰键").foregroundStyle(.secondary)
                Toggle("⌘ Command", isOn: $stroke.command)
                Toggle("⌥ Option", isOn: $stroke.option)
                Toggle("⌃ Control", isOn: $stroke.control)
                Toggle("⇧ Shift", isOn: $stroke.shift)
            }.toggleStyle(.checkbox)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    func card() -> some View {
        self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.secondary.opacity(0.12)))
    }
}

struct Free2App: App {
    var body: some Scene {
        WindowGroup("Free2 配置器") { ContentView() }
            .defaultSize(width: 1080, height: 760)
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
