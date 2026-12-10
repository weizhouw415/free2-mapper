import Foundation
import Combine

final class DeviceController: ObservableObject {
    @Published var ports: [DevicePort] = []
    @Published var selectedPath = ""
    @Published var connected = false
    @Published var busy = false
    @Published var model = ""
    @Published var firmware = ""
    @Published var battery = ""
    @Published var notice = "连接 USB 数据线后，点击“连接设备”。"
    @Published var isError = false
    @Published var bank = "R"
    @Published var mappings: [String: Mapping] = [:]
    @Published var lights: [String: LightSetting] = [:]
    @Published var sentMappings: [String: Mapping] = [:]
    @Published var sentLights: [String: LightSetting] = [:]

    private let worker = DispatchQueue(label: "free2.serial")
    private var serial: SerialDevice?
    private var connectedPort: DevicePort?
    private var defaultMappings: [String: Mapping] = [:]
    private var draftOwner: String?
    private var savedDrafts: [String: History] = [:]

    var hasBank: Bool { Self.normalize(model) == "free22026" }
    var activeBank: String? { hasBank ? bank : nil }

    static func normalize(_ model: String) -> String {
        model.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func supports(_ model: String) -> Bool {
        ["free2", "free22026"].contains(normalize(model))
    }

    func refresh() {
        let found = DeviceDiscovery.find()
        ports = found
        if !found.contains(where: { $0.path == selectedPath }) {
            selectedPath = found.count == 1 ? found[0].path : ""
        }
        if found.isEmpty && !connected {
            notice = "未发现 Free2。请检查 USB 数据线，并开启设备。"
            isError = false
        } else if !connected {
            notice = found.count == 1 ? "已发现 Free2，点击“连接设备”。" : "发现多台设备，请选择要连接的串口。"
            isError = false
        }
    }

    func connect() {
        guard !busy, !connected, let port = ports.first(where: { $0.path == selectedPath }) else { return }
        busy = true
        notice = "正在读取设备信息…"
        isError = false
        worker.async { [self] in
            do {
                let device = try SerialDevice(path: port.path)
                let model = try device.query("model")
                guard Self.supports(model) else { throw SerialError.unsupportedModel(model) }
                let firmware = (try? device.query("firmware")) ?? "未知"
                let battery = (try? device.query("battery")) ?? "未知"
                serial = device
                DispatchQueue.main.async { [self] in
                    connectedPort = port
                    self.model = model
                    self.firmware = firmware
                    self.battery = battery
                    loadHistory(port)
                    connected = true
                    busy = false
                    isError = false
                    notice = "已连接。无法读取设备配置，页面显示的是草稿或本机记录。"
                }
            } catch {
                DispatchQueue.main.async { [self] in
                    busy = false
                    isError = true
                    notice = error.localizedDescription
                }
            }
        }
    }

    func disconnect() {
        guard !busy else { return }
        busy = true
        worker.async { [self] in
            serial?.close()
            serial = nil
            DispatchQueue.main.async { [self] in
                connected = false
                connectedPort = nil
                busy = false
                notice = "已断开。拔掉 USB 后可使用蓝牙测试映射。"
                isError = false
                refresh()
            }
        }
    }

    func mappingKey(slot: Int, gesture: Gesture) -> String {
        "\(activeBank ?? "default"):\(slot):\(gesture.rawValue)"
    }

    func lightKey(slot: Int) -> String { "\(activeBank ?? "default"):\(slot)" }

    func mapping(for slot: Int, gesture: Gesture) -> Mapping {
        let id = mappingKey(slot: slot, gesture: gesture)
        if let mapping = mappings[id] { return mapping }
        if let mapping = defaultMappings[id] { return mapping }
        var mapping = Mapping()
        mapping.stroke.key = slot == 1 ? "ArrowUp" : "ArrowDown"
        mapping.steps[0].key = mapping.stroke.key
        defaultMappings[id] = mapping
        return mapping
    }

    func light(for slot: Int) -> LightSetting { lights[lightKey(slot: slot)] ?? LightSetting() }

    func sendMapping(slot: Int, gesture: Gesture) {
        let id = mappingKey(slot: slot, gesture: gesture)
        let mapping = mapping(for: slot, gesture: gesture)
        do {
            let data = try Free2Protocol.set(slot: slot, gesture: gesture, mapping: mapping, bank: activeBank)
            transmit(data) { [self] in
                sentMappings[id] = mapping
                mappings[id] = mapping
                saveHistory()
            }
        } catch { show(error) }
    }

    func sendLight(slot: Int) {
        let id = lightKey(slot: slot)
        let setting = light(for: slot)
        do {
            let data = try Free2Protocol.light(slot: slot, setting: setting, bank: activeBank)
            transmit(data) { [self] in
                sentLights[id] = setting
                lights[id] = setting
                saveHistory()
            }
        } catch { show(error) }
    }

    func sendPreset(_ preset: String) {
        let prefix = "\(activeBank ?? "default"):"
        do {
            let data = try Free2Protocol.preset(preset, bank: activeBank)
            transmit(data) { [self] in
                // A preset can overwrite mappings, so earlier history is no longer representative.
                sentMappings = sentMappings.filter { !$0.key.hasPrefix(prefix) }
                mappings = mappings.filter { !$0.key.hasPrefix(prefix) }
                saveHistory()
            }
        } catch { show(error) }
    }

    private func transmit(_ data: Data, onSent: @escaping () -> Void) {
        guard connected, !busy else { return }
        busy = true
        isError = false
        notice = "正在发送配置…"
        let expected = model
        worker.async { [self] in
            var startedSend = false
            do {
                guard let serial else { throw SerialError.disconnected }
                let current = try serial.query("model", attempts: 2)
                guard Self.normalize(current) == Self.normalize(expected) else { throw SerialError.unsupportedModel(current) }
                startedSend = true
                try serial.send(data)
                DispatchQueue.main.async { [self] in
                    onSent()
                    busy = false
                    isError = false
                    notice = "配置已发送（设备无写入回执）。USB 可能输出内置按键，请拔线并连接蓝牙验证。"
                }
            } catch {
                DispatchQueue.main.async { [self] in
                    busy = false
                    isError = true
                    notice = (startedSend ? "发送未完成，设备可能只收到部分配置。" : "未发送配置。") + " " + error.localizedDescription
                }
            }
        }
    }

    private func show(_ error: Error) { notice = error.localizedDescription; isError = true }

    private struct History: Codable {
        var mappings: [String: Mapping]
        var lights: [String: LightSetting]
    }

    private func storageKey(_ port: DevicePort) -> String { "Free2Mapper.sent.\(port.usbSerial)" }

    private func loadHistory(_ port: DevicePort) {
        let target = storageKey(port)
        let pending = History(
            mappings: mappings.filter { sentMappings[$0.key] != $0.value },
            lights: lights.filter { sentLights[$0.key] != $0.value }
        )
        if let draftOwner { savedDrafts[draftOwner] = pending }
        var drafts = savedDrafts[target] ?? (draftOwner == nil ? pending : History(mappings: [:], lights: [:]))
        // Drafts created before the first connection use the default bank. If
        // the first device has a physical bank switch, apply them to its chosen bank.
        if draftOwner == nil, let bank = activeBank {
            func moveToBank<T>(_ values: [String: T]) -> [String: T] {
                Dictionary(uniqueKeysWithValues: values.map { key, value in
                    (key.hasPrefix("default:") ? bank + ":" + key.dropFirst("default:".count) : key, value)
                })
            }
            drafts = History(mappings: moveToBank(drafts.mappings), lights: moveToBank(drafts.lights))
        }
        let data = UserDefaults.standard.data(forKey: target)
        let history = data.flatMap { try? JSONDecoder().decode(History.self, from: $0) }
        sentMappings = history?.mappings ?? [:]
        sentLights = history?.lights ?? [:]
        mappings = sentMappings.merging(drafts.mappings) { _, draft in draft }
        lights = sentLights.merging(drafts.lights) { _, draft in draft }
        draftOwner = target
    }

    private func saveHistory() {
        guard let port = connectedPort else { return }
        if let data = try? JSONEncoder().encode(History(mappings: sentMappings, lights: sentLights)) {
            UserDefaults.standard.set(data, forKey: storageKey(port))
        }
    }
}
