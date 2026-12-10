import Foundation

// AppKit key codes describe physical key positions. The device uses Windows
// virtual-key codes, so translate explicitly instead of relying on text input
// (which may be consumed by an IME or changed by Option / Command).
struct CaptureModifiers: OptionSet {
    let rawValue: UInt8
    static let command = Self(rawValue: 1 << 0)
    static let option = Self(rawValue: 1 << 1)
    static let control = Self(rawValue: 1 << 2)
    static let shift = Self(rawValue: 1 << 3)
}

enum KeyCapture {
    static let keys: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
        12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
        30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "Enter", 37: "L", 38: "J", 39: "'",
        40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: " ", 50: "`",
        51: "Backspace", 53: "Escape",
        65: "NumpadDecimal", 67: "NumpadMultiply", 69: "NumpadAdd", 71: "NumLock", 75: "NumpadDivide", 76: "NumpadEnter",
        78: "NumpadSubtract", 81: "=", 82: "Numpad0", 83: "Numpad1", 84: "Numpad2", 85: "Numpad3", 86: "Numpad4",
        87: "Numpad5", 88: "Numpad6", 89: "Numpad7", 91: "Numpad8", 92: "Numpad9",
        96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11", 109: "F10", 111: "F12",
        114: "Insert", 115: "Home", 116: "PageUp", 117: "Delete", 118: "F4", 119: "End", 120: "F2", 121: "PageDown",
        122: "F1", 123: "ArrowLeft", 124: "ArrowRight", 125: "ArrowDown", 126: "ArrowUp"
    ]

    static let modifiers: [UInt16: (String, CaptureModifiers)] = [
        54: ("MetaRight", .command), 55: ("MetaLeft", .command),
        56: ("ShiftLeft", .shift), 60: ("ShiftRight", .shift),
        58: ("AltLeft", .option), 61: ("AltRight", .option),
        59: ("ControlLeft", .control), 62: ("ControlRight", .control)
    ]

    static func stroke(key: String, modifiers: CaptureModifiers) -> KeyStroke {
        var stroke = KeyStroke(key: key)
        stroke.command = modifiers.contains(.command)
        stroke.option = modifiers.contains(.option)
        stroke.control = modifiers.contains(.control)
        stroke.shift = modifiers.contains(.shift)
        return stroke
    }

    static func stroke(keyCode: UInt16, modifiers: CaptureModifiers) -> KeyStroke? {
        keys[keyCode].map { stroke(key: $0, modifiers: modifiers) }
    }
}

// A modifier is a valid key by itself, but only commit it when it is released;
// otherwise Command+C would be recorded as Command before C arrives.
struct KeyCaptureState {
    private var pressedModifiers: Set<UInt16> = []
    private var hadUnsupportedKey = false

    mutating func unsupportedKeyDown(modifiers: CaptureModifiers) { hadUnsupportedKey = !modifiers.isEmpty }

    mutating func flagsChanged(keyCode: UInt16, modifiers: CaptureModifiers) -> KeyStroke? {
        if keyCode == 57 { return KeyCapture.stroke(key: "CapsLock", modifiers: modifiers) }
        guard let (name, flag) = KeyCapture.modifiers[keyCode] else { return nil }
        let wasPressed = pressedModifiers.remove(keyCode) != nil
        if wasPressed || !modifiers.contains(flag) {
            if hadUnsupportedKey {
                if modifiers.isEmpty { hadUnsupportedKey = false }
                return nil
            }
            return KeyCapture.stroke(key: name, modifiers: modifiers.subtracting(flag))
        }
        pressedModifiers.insert(keyCode)
        return nil
    }
}
