import Foundation

// HanLinYue's configuration protocol uses Windows virtual-key codes, even on macOS.
struct KeyChoice: Identifiable, Hashable {
    let id: String
    let label: String
    let code: Int
    let group: String
}

enum Gesture: String, CaseIterable, Codable, Identifiable {
    case click, doubleclick, longpress
    var id: String { rawValue }
    var label: String {
        switch self {
        case .click: return "单击"
        case .doubleclick: return "双击"
        case .longpress: return "长按"
        }
    }
}

enum ActionKind: String, Codable, CaseIterable, Identifiable {
    case keyboard, phone, macro
    var id: String { rawValue }
    var label: String {
        switch self {
        case .keyboard: return "键盘 / 快捷键"
        case .phone: return "手机动作"
        case .macro: return "键盘宏"
        }
    }
}

struct KeyStroke: Codable, Equatable, Identifiable {
    var id = UUID()
    var key: String = "ArrowUp"
    var command = false
    var option = false
    var control = false
    var shift = false
}

struct Mapping: Codable, Equatable {
    var action: ActionKind = .keyboard
    var stroke = KeyStroke()
    var steps = [KeyStroke()]
    var phoneAction = "slideup"
    var waitMilliseconds = 30
    var repeatCount = 1
    var repeatForever = false
}

enum LightMode: String, Codable, CaseIterable, Identifiable {
    case off, lucky, rainbow, solid
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: return "关闭"
        case .lucky: return "幸运色"
        case .rainbow: return "彩虹动态"
        case .solid: return "自定义颜色"
        }
    }
}

struct LightSetting: Codable, Equatable {
    var mode: LightMode = .rainbow
    var red = 0
    var green = 180
    var blue = 210
    var brightness = 80
}

enum Free2ProtocolError: LocalizedError {
    case unknownKey, unknownAction, invalidSlot, oversizedCommand, invalidMacro
    var errorDescription: String? {
        switch self {
        case .unknownKey: return "请选择支持的键盘按键。"
        case .unknownAction: return "请选择支持的手机动作。"
        case .invalidSlot: return "按键编号无效。"
        case .oversizedCommand: return "配置数据过长。"
        case .invalidMacro: return "宏需要 1 至 5 次按键（含修饰键），延时为 1 至 5000 毫秒。"
        }
    }
}

enum Free2Protocol {
    static let baud: UInt = 460_800
    static let usbVendorID = 0x4c4a
    static let usbProductID = 0x4155
    static let phoneActions: [(id: String, label: String)] = [
        ("slideup", "向上滑动"), ("slidedown", "向下滑动"),
        ("slideleft", "向左滑动"), ("slideright", "向右滑动"),
        ("like", "点赞"), ("pause", "暂停 / 播放"),
        ("back", "返回"), ("home", "主屏幕"),
        ("lockscreen", "锁屏"), ("speed", "倍速")
    ]

    static let keys: [KeyChoice] = {
        var keys: [KeyChoice] = [
            .init(id: "ArrowUp", label: "↑ 向上", code: 38, group: "方向与翻页"),
            .init(id: "ArrowDown", label: "↓ 向下", code: 40, group: "方向与翻页"),
            .init(id: "ArrowLeft", label: "← 向左", code: 37, group: "方向与翻页"),
            .init(id: "ArrowRight", label: "→ 向右", code: 39, group: "方向与翻页"),
            .init(id: "PageUp", label: "Page Up", code: 33, group: "方向与翻页"),
            .init(id: "PageDown", label: "Page Down", code: 34, group: "方向与翻页"),
            .init(id: "Home", label: "Home", code: 36, group: "方向与翻页"),
            .init(id: "End", label: "End", code: 35, group: "方向与翻页"),
            .init(id: "Insert", label: "Insert", code: 45, group: "方向与翻页"),
            .init(id: " ", label: "空格 Space", code: 32, group: "常用按键"),
            .init(id: "Enter", label: "回车 Return", code: 13, group: "常用按键"),
            .init(id: "Tab", label: "Tab", code: 9, group: "常用按键"),
            .init(id: "Escape", label: "Esc", code: 27, group: "常用按键"),
            .init(id: "Backspace", label: "退格 Backspace", code: 8, group: "常用按键"),
            .init(id: "Delete", label: "前向删除 Delete", code: 46, group: "常用按键"),
            .init(id: "CapsLock", label: "Caps Lock", code: 20, group: "常用按键"),
        ]
        for scalar in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".unicodeScalars {
            let character = String(scalar)
            keys.append(.init(id: character, label: character, code: Int(scalar.value), group: "字母与数字"))
        }
        for number in 1...12 {
            keys.append(.init(id: "F\(number)", label: "F\(number)", code: 111 + number, group: "功能键"))
        }
        keys += [
            .init(id: "-", label: "-", code: 189, group: "符号"),
            .init(id: "=", label: "=", code: 187, group: "符号"),
            .init(id: "[", label: "[", code: 219, group: "符号"),
            .init(id: "]", label: "]", code: 221, group: "符号"),
            .init(id: "\\", label: "\\", code: 220, group: "符号"),
            .init(id: ";", label: ";", code: 186, group: "符号"),
            .init(id: "'", label: "'", code: 222, group: "符号"),
            .init(id: ",", label: ",", code: 188, group: "符号"),
            .init(id: ".", label: ".", code: 190, group: "符号"),
            .init(id: "/", label: "/", code: 191, group: "符号"),
            .init(id: "`", label: "`", code: 192, group: "符号"),
            .init(id: "ControlLeft", label: "左 Control", code: 162, group: "修饰键"),
            .init(id: "ControlRight", label: "右 Control", code: 163, group: "修饰键"),
            .init(id: "AltLeft", label: "左 Option", code: 164, group: "修饰键"),
            .init(id: "AltRight", label: "右 Option", code: 165, group: "修饰键"),
            .init(id: "ShiftLeft", label: "左 Shift", code: 160, group: "修饰键"),
            .init(id: "ShiftRight", label: "右 Shift", code: 161, group: "修饰键"),
            .init(id: "MetaLeft", label: "左 Command", code: 91, group: "修饰键"),
            .init(id: "MetaRight", label: "右 Command", code: 92, group: "修饰键"),
            .init(id: "AudioVolumeMute", label: "静音", code: 173, group: "媒体"),
            .init(id: "AudioVolumeDown", label: "音量减小", code: 174, group: "媒体"),
            .init(id: "AudioVolumeUp", label: "音量增大", code: 175, group: "媒体"),
            .init(id: "MediaTrackPrevious", label: "上一曲", code: 177, group: "媒体"),
            .init(id: "MediaStop", label: "媒体停止", code: 178, group: "媒体"),
            .init(id: "MediaTrackNext", label: "下一曲", code: 176, group: "媒体"),
        ]
        for number in 0...9 {
            keys.append(.init(id: "Numpad\(number)", label: "小键盘 \(number)", code: 96 + number, group: "数字小键盘"))
        }
        keys += [
            .init(id: "NumpadMultiply", label: "小键盘 ×", code: 106, group: "数字小键盘"),
            .init(id: "NumpadAdd", label: "小键盘 +", code: 107, group: "数字小键盘"),
            .init(id: "NumpadSubtract", label: "小键盘 −", code: 109, group: "数字小键盘"),
            .init(id: "NumpadDecimal", label: "小键盘 .", code: 110, group: "数字小键盘"),
            .init(id: "NumpadDivide", label: "小键盘 ÷", code: 111, group: "数字小键盘"),
            .init(id: "NumpadEnter", label: "小键盘 Enter", code: 13, group: "数字小键盘"),
            .init(id: "NumLock", label: "小键盘 Clear / Num Lock", code: 144, group: "数字小键盘"),
        ]
        return keys
    }()

    static let groups = ["方向与翻页", "常用按键", "字母与数字", "符号", "数字小键盘", "功能键", "修饰键", "媒体"]
    static let presets: [(id: String, name: String)] = [
        ("pageturn_android", "安卓阅读器翻页"), ("keyboard_lr", "键盘左右方向键"),
        ("keyboard_pud", "键盘 Page Up / Down"), ("keyboard_cv", "键盘复制 / 粘贴"),
        ("mouse_1", "手机短视频切换"), ("mouse_2", "手机音乐切换"),
        ("keyboard_ud", "键盘上下方向键"), ("mouse_3", "手机拍摄")
    ]

    static func get(_ topic: String) throws -> Data {
        try json(["o": "get", "t": topic])
    }

    static func set(slot: Int, gesture: Gesture, mapping: Mapping, bank: String?) throws -> Data {
        guard (1...2).contains(slot) else { throw Free2ProtocolError.invalidSlot }
        guard (1...999).contains(mapping.repeatCount) else { throw Free2ProtocolError.invalidMacro }
        var command: [String: Any] = ["o": "set", "k": slot, "e": gesture.rawValue,
                                      "r": mapping.repeatForever ? "forever" as Any : mapping.repeatCount as Any]
        if let bank { command["s"] = bank }
        switch mapping.action {
        case .phone:
            guard phoneActions.contains(where: { $0.id == mapping.phoneAction }) else { throw Free2ProtocolError.unknownAction }
            command["m"] = "mouse"
            command["v"] = mapping.phoneAction
        case .keyboard, .macro:
            let strokes = mapping.action == .keyboard ? [mapping.stroke] : mapping.steps
            let pressCount = strokes.reduce(0) { $0 + 1 + ($1.control ? 1 : 0) + ($1.option ? 1 : 0) + ($1.shift ? 1 : 0) + ($1.command ? 1 : 0) }
            guard !strokes.isEmpty, pressCount <= 5, (1...5000).contains(mapping.waitMilliseconds) else { throw Free2ProtocolError.invalidMacro }
            var events: [[String: Any]] = []
            func event(_ type: String, _ name: String, _ code: Int) -> [String: Any] {
                ["t": type, "k": name, "c": code]
            }
            for (index, stroke) in strokes.enumerated() {
                guard let key = keys.first(where: { $0.id == stroke.key }) else { throw Free2ProtocolError.unknownKey }
                var modifiers: [(String, Int)] = []
                if stroke.control { modifiers.append(("ControlLeft", 162)) }
                if stroke.option { modifiers.append(("AltLeft", 164)) }
                if stroke.shift { modifiers.append(("ShiftLeft", 160)) }
                if stroke.command { modifiers.append(("MetaLeft", 91)) }
                if index > 0 { events.append(["t": "wait", "ms": mapping.waitMilliseconds]) }
                for (name, code) in modifiers {
                    events.append(event("down", name, code))
                    events.append(["t": "wait", "ms": mapping.waitMilliseconds])
                }
                events.append(event("down", key.id, key.code))
                events.append(["t": "wait", "ms": mapping.waitMilliseconds])
                events.append(event("up", key.id, key.code))
                for (name, code) in modifiers.reversed() {
                    events.append(["t": "wait", "ms": mapping.waitMilliseconds])
                    events.append(event("up", name, code))
                }
            }
            command["m"] = "keyboard"
            command["v"] = events
        }
        return try json(command)
    }

    static func light(slot: Int, setting: LightSetting, bank: String?) throws -> Data {
        guard (1...2).contains(slot) else { throw Free2ProtocolError.invalidSlot }
        var value: [String: Any] = ["enable": setting.mode != .off]
        switch setting.mode {
        case .off: break
        case .lucky: value["animate"] = "1"
        case .rainbow: value["animate"] = "2"
        case .solid:
            let channels = [setting.red, setting.green, setting.blue]
            guard channels.allSatisfy({ (0...255).contains($0) }), (1...100).contains(setting.brightness) else { throw Free2ProtocolError.unknownAction }
            value["rgb"] = channels.map(String.init).joined(separator: ",")
            value["bri"] = setting.brightness
        }
        var command: [String: Any] = ["o": "set", "k": slot, "m": "light", "v": value]
        if let bank { command["s"] = bank }
        return try json(command)
    }

    static func preset(_ value: String, bank: String?) throws -> Data {
        guard presets.contains(where: { $0.id == value }) else { throw Free2ProtocolError.unknownAction }
        var command: [String: Any] = ["o": "set", "m": "preset", "v": value]
        if let bank { command["s"] = bank }
        return try json(command)
    }

    static func frames(_ data: Data, sequence: Int) throws -> [Data] {
        guard data.count > 64 else { return [data] }
        let bytes = [UInt8](data)
        let count = (bytes.count + 54) / 55
        guard count <= 99, (1...9).contains(sequence) else { throw Free2ProtocolError.oversizedCommand }
        return (0..<count).map { index in
            let start = index * 55
            let end = min(start + 55, bytes.count)
            var frame = Data("S\(sequence)[\(index + 1)/\(count)]".utf8)
            frame.append(contentsOf: bytes[start..<end])
            return frame
        }
    }

    private static func json(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .fragmentsAllowed])
    }
}

// Replies have no delimiter and can arrive fragmented or concatenated.
struct JSONStream {
    private var buffer = Data()

    mutating func feed(_ bytes: Data) -> [[String: Any]] {
        buffer.append(bytes)
        let input = [UInt8](buffer)
        var result: [[String: Any]] = []
        var start: Int?
        var depth = 0
        var inString = false
        var escape = false
        var consumed = 0
        for (index, byte) in input.enumerated() {
            if inString {
                if escape { escape = false }
                else if byte == 92 { escape = true }
                else if byte == 34 { inString = false }
            } else if byte == 34, depth > 0 {
                inString = true
            } else if byte == 123 {
                if depth == 0 { start = index }
                depth += 1
            } else if byte == 125, depth > 0 {
                depth -= 1
                if depth == 0, let start {
                    let value = Data(input[start...index])
                    if let object = try? JSONSerialization.jsonObject(with: value) as? [String: Any] { result.append(object) }
                    consumed = index + 1
                }
            } else if depth == 0 {
                consumed = index + 1
            }
        }
        if consumed > 0 { buffer.removeFirst(consumed) }
        if buffer.count > 65_536 { buffer.removeAll() }
        return result
    }
}
