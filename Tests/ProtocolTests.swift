import Foundation

@main
struct ProtocolTests {
    static func main() throws {
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            guard condition() else { fatalError(message) }
        }
        func object(_ data: Data) throws -> [String: Any] {
            try JSONSerialization.jsonObject(with: data) as! [String: Any]
        }

        let selectableKeys = Set(Free2Protocol.keys.filter { $0.group != "媒体" }.map(\.id))
        let capturableKeys = Set(KeyCapture.keys.values)
            .union(KeyCapture.modifiers.values.map { $0.0 }).union(["CapsLock"])
        check(selectableKeys == capturableKeys, "every ordinary selectable key can be captured")
        check(Free2Protocol.keys.count == Set(Free2Protocol.keys.map(\.id)).count, "key identifiers are unique")
        check(KeyCapture.stroke(keyCode: 48, modifiers: [])?.key == "Tab", "capture Tab rather than moving focus")
        check(KeyCapture.stroke(keyCode: 53, modifiers: [])?.key == "Escape", "capture Escape rather than cancelling")
        check(KeyCapture.stroke(keyCode: 117, modifiers: [])?.key == "Delete", "capture forward Delete")
        check(KeyCapture.stroke(keyCode: 50, modifiers: [.shift])?.key == "`", "capture shifted punctuation by key position")
        check(KeyCapture.stroke(keyCode: 82, modifiers: [])?.key == "Numpad0", "capture numeric keypad distinctly")
        check(KeyCapture.stroke(keyCode: 122, modifiers: [])?.key == "F1", "capture delivered function keys")
        check(KeyCapture.stroke(keyCode: 105, modifiers: []) == nil, "unsupported special keys must not be guessed")

        let shortcut = KeyCapture.stroke(keyCode: 8, modifiers: [.command, .shift])!
        check(shortcut.key == "C" && shortcut.command && shortcut.shift && !shortcut.option, "capture shortcut modifiers")
        var capture = KeyCaptureState()
        check(capture.flagsChanged(keyCode: 54, modifiers: [.command]) == nil, "wait for a possible shortcut")
        let rightCommand = capture.flagsChanged(keyCode: 54, modifiers: [])
        check(rightCommand?.key == "MetaRight" && rightCommand?.command == false, "capture a standalone right modifier")
        check(capture.flagsChanged(keyCode: 57, modifiers: [])?.key == "CapsLock", "capture Caps Lock flags event")
        check(capture.flagsChanged(keyCode: 56, modifiers: [.shift]) == nil, "track modifier while held")
        capture.unsupportedKeyDown(modifiers: [.shift])
        check(capture.flagsChanged(keyCode: 56, modifiers: []) == nil, "unsupported chord must not become a modifier-only mapping")
        check(capture.flagsChanged(keyCode: 56, modifiers: [.shift]) == nil, "capture resumes after an unsupported chord")
        check(capture.flagsChanged(keyCode: 56, modifiers: [])?.key == "ShiftLeft", "capture standalone modifier after retry")

        var mapping = Mapping()
        mapping.stroke.key = "C"
        mapping.stroke.command = true
        mapping.stroke.shift = true
        let command = try Free2Protocol.set(slot: 1, gesture: .click, mapping: mapping, bank: nil)
        let body = try object(command)
        check(body["o"] as? String == "set", "mapping operation")
        check(body["m"] as? String == "keyboard", "mapping type")
        let events = body["v"] as! [[String: Any]]
        let keyEvents = events.filter { $0["k"] != nil }
        check(keyEvents.compactMap { $0["k"] as? String } == ["ShiftLeft", "MetaLeft", "C", "C", "MetaLeft", "ShiftLeft"], "modifier press/release order")
        check(keyEvents.compactMap { $0["t"] as? String } == ["down", "down", "down", "up", "up", "up"], "key event order")
        check(keyEvents.first?["c"] as? Int == 160, "virtual-key code")

        var recorded = Mapping()
        recorded.stroke = shortcut
        let recordedBody = try object(Free2Protocol.set(slot: 1, gesture: .click, mapping: recorded, bank: nil))
        let recordedEvents = (recordedBody["v"] as! [[String: Any]]).filter { $0["t"] as? String == "down" }
        check(recordedEvents.compactMap { $0["c"] as? Int } == [160, 91, 67], "captured shortcut encodes the intended device keys")
        for (slot, letter, keyCode) in [(1, "C", 67), (2, "V", 86)] {
            var copyPaste = Mapping()
            copyPaste.stroke = KeyStroke(key: letter, command: true)
            let payload = try object(Free2Protocol.set(slot: slot, gesture: .click, mapping: copyPaste, bank: nil))
            let events = (payload["v"] as! [[String: Any]]).filter { $0["k"] != nil }
            check(events.compactMap { $0["k"] as? String } == ["MetaLeft", letter, letter, "MetaLeft"], "Mac copy and paste use Command")
            check(events.compactMap { $0["c"] as? Int } == [91, keyCode, keyCode, 91], "Mac copy and paste virtual-key codes")
            check(events.compactMap { $0["t"] as? String } == ["down", "down", "up", "up"], "Mac copy and paste event order")
        }
        recorded.stroke = KeyCapture.stroke(keyCode: 82, modifiers: [])!
        let keypadBody = try object(Free2Protocol.set(slot: 1, gesture: .click, mapping: recorded, bank: nil))
        let keypadEvents = keypadBody["v"] as! [[String: Any]]
        check(keypadEvents.first?["k"] as? String == "Numpad0" && keypadEvents.first?["c"] as? Int == 96, "keypad virtual-key code")

        let frames = try Free2Protocol.frames(command, sequence: 7)
        check(frames.count > 1 && frames.allSatisfy { $0.count <= 64 }, "USB frame bounds")
        var reassembled = Data()
        for (index, frame) in frames.enumerated() {
            let header = Data("S7[\(index + 1)/\(frames.count)]".utf8)
            check(frame.starts(with: header), "frame sequence header")
            reassembled.append(frame.dropFirst(header.count))
        }
        check(reassembled == command, "frame reassembly")

        var stream = JSONStream()
        check(stream.feed(Data("noise{\"o\":\"getres".utf8)).isEmpty, "partial JSON retained")
        let replies = stream.feed(Data("ult\",\"t\":\"model\",\"v\":\"Free } 2\"}{\"o\":\"getresult\",\"t\":\"battery\",\"v\":\"100\"}".utf8))
        check(replies.count == 2, "fragmented and concatenated replies")
        check(replies[0]["v"] as? String == "Free } 2", "braces inside strings")
        check(replies[1]["t"] as? String == "battery", "second reply")

        var macro = Mapping()
        macro.action = .macro
        macro.steps = [KeyStroke(key: "A"), KeyStroke(key: "B")]
        macro.repeatCount = 3
        let macroBody = try object(Free2Protocol.set(slot: 2, gesture: .doubleclick, mapping: macro, bank: "P"))
        check(macroBody["s"] as? String == "P" && macroBody["r"] as? Int == 3, "bank and repeat")
        let macroEvents = macroBody["v"] as! [[String: Any]]
        check(macroEvents.compactMap { $0["k"] as? String } == ["A", "A", "B", "B"], "macro key order")
        macro.steps = Array(repeating: KeyStroke(key: "A"), count: 6)
        do {
            _ = try Free2Protocol.set(slot: 1, gesture: .click, mapping: macro, bank: nil)
            fatalError("oversized macro must be refused")
        } catch Free2ProtocolError.invalidMacro {}

        var light = LightSetting()
        light.mode = .rainbow
        let rainbow = try object(Free2Protocol.light(slot: 1, setting: light, bank: nil))
        let rainbowValue = rainbow["v"] as! [String: Any]
        check(rainbowValue["animate"] as? String == "2", "rainbow animation code")
        light.mode = .solid; light.red = 12; light.green = 34; light.blue = 56; light.brightness = 70
        let solid = try object(Free2Protocol.light(slot: 2, setting: light, bank: "R"))
        let solidValue = solid["v"] as! [String: Any]
        check(solidValue["rgb"] as? String == "12,34,56" && solidValue["bri"] as? Int == 70, "light color and brightness")
        check(solid["s"] as? String == "R", "light bank")
        let preset = try object(Free2Protocol.preset("keyboard_ud", bank: nil))
        check(preset["v"] as? String == "keyboard_ud", "preset payload")
        do {
            _ = try Free2Protocol.preset("unrecognized", bank: nil)
            fatalError("unknown preset must be refused")
        } catch Free2ProtocolError.unknownAction {}
        print("测试通过：按键录入、组合键、映射、宏、分帧、响应解析、灯光和预设。")
    }
}
