import AppKit
import Combine

final class KeyboardRecorder: ObservableObject {
    @Published private(set) var activeID: String?
    @Published private(set) var hint = ""

    private var monitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var state = KeyCaptureState()
    private var completion: ((KeyStroke) -> Void)?
    private var finishing = false

    func start(id: String, completion: @escaping (KeyStroke) -> Void) {
        stop()
        state = KeyCaptureState()
        self.completion = completion
        activeID = id
        hint = "请按下一个按键或组合键"
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            switch event.type {
            case .leftMouseDown, .rightMouseDown:
                self.stop()
                return event
            case .keyDown:
                guard !event.isARepeat else { return nil }
                if let stroke = KeyCapture.stroke(keyCode: event.keyCode, modifiers: Self.modifiers(event.modifierFlags)) {
                    self.finishAfterEventDispatch(stroke)
                } else {
                    self.state.unsupportedKeyDown(modifiers: Self.modifiers(event.modifierFlags))
                    self.hint = "此按键暂不支持录入，请尝试其他按键或从列表选择"
                }
                return nil
            case .flagsChanged:
                if let stroke = self.state.flagsChanged(keyCode: event.keyCode, modifiers: Self.modifiers(event.modifierFlags)) {
                    self.finishAfterEventDispatch(stroke)
                }
                return event
            default:
                return event
            }
        }
        resignObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.stop()
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        monitor = nil
        resignObserver = nil
        completion = nil
        finishing = false
        activeID = nil
        hint = ""
    }

    private func finish(_ stroke: KeyStroke) {
        let callback = completion
        stop()
        callback?(stroke)
    }

    private func finishAfterEventDispatch(_ stroke: KeyStroke) {
        guard !finishing, let id = activeID else { return }
        finishing = true
        // Let the monitor return nil for keyDown before removing it and
        // updating the SwiftUI binding.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.activeID == id, self.finishing else { return }
            self.finish(stroke)
        }
    }

    private static func modifiers(_ flags: NSEvent.ModifierFlags) -> CaptureModifiers {
        var result: CaptureModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.shift) { result.insert(.shift) }
        return result
    }

    deinit { stop() }
}
