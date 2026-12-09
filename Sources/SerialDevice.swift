import Foundation
import Darwin
import IOKit
import IOKit.serial

struct DevicePort: Identifiable, Equatable {
    let path: String
    let usbSerial: String
    var id: String { path }
}

enum SerialError: LocalizedError {
    case system(String, Int32)
    case timeout(String)
    case disconnected
    case partialWrite
    case unsupportedModel(String)

    var errorDescription: String? {
        switch self {
        case let .system(operation, code): return "\(operation)失败：\(String(cString: strerror(code)))"
        case let .timeout(topic): return "设备没有回复“\(topic)”查询。请确认设备已开机，并退出其他配置软件后重试。"
        case .disconnected: return "设备已断开，请重新连接。"
        case .partialWrite: return "数据未完整发送；设备配置可能只收到部分内容，请重新连接后检查。"
        case let .unsupportedModel(model): return "设备报告的型号“\(model)”不是此工具支持的 Free 2。"
        }
    }
}

enum DeviceDiscovery {
    static func find() -> [DevicePort] {
        guard let matching = IOServiceMatching(kIOSerialBSDServiceValue) else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var results: [DevicePort] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            func property(_ key: String) -> Any? {
                IORegistryEntrySearchCFProperty(entry, kIOServicePlane, key as CFString, kCFAllocatorDefault,
                    IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents))
            }
            guard let path = property(kIOCalloutDeviceKey) as? String,
                  (property("idVendor") as? NSNumber)?.intValue == Free2Protocol.usbVendorID,
                  (property("idProduct") as? NSNumber)?.intValue == Free2Protocol.usbProductID,
                  let name = (property("USB Product Name") ?? property("kUSBProductString")) as? String,
                  name.lowercased().contains("hanlinyue free2") else { continue }
            let serial = (property("USB Serial Number") ?? property("kUSBSerialNumberString")) as? String ?? path
            results.append(DevicePort(path: path, usbSerial: serial))
        }
        return results.sorted { $0.path < $1.path }
    }
}

// All operations on a SerialDevice must be performed by the same serial queue.
final class SerialDevice {
    private let fd: Int32
    private var parser = JSONStream()
    private var sequence = 1
    private var closed = false

    init(path: String) throws {
        let descriptor = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard descriptor >= 0 else { throw SerialError.system("打开串口", errno) }
        fd = descriptor
        do {
            var attributes = termios()
            guard tcgetattr(fd, &attributes) == 0 else { throw SerialError.system("读取串口设置", errno) }
            cfmakeraw(&attributes)
            attributes.c_cflag |= tcflag_t(CLOCAL | CREAD)
            guard cfsetspeed(&attributes, speed_t(B9600)) == 0,
                  tcsetattr(fd, TCSANOW, &attributes) == 0 else { throw SerialError.system("设置串口", errno) }
            var speed = speed_t(Free2Protocol.baud)
            // IOSSIOSPEED is needed for non-standard baud rates on macOS.
            guard ioctl(fd, UInt(0x80045402), &speed) == 0 else { throw SerialError.system("设置波特率", errno) }
            usleep(500_000)
        } catch {
            Darwin.close(fd)
            throw error
        }
    }

    deinit { close() }

    func close() {
        guard !closed else { return }
        closed = true
        Darwin.close(fd)
    }

    func query(_ topic: String, attempts: Int = 3) throws -> String {
        for _ in 0..<attempts {
            try send(Free2Protocol.get(topic))
            let deadline = Date().addingTimeInterval(1.1)
            while Date() < deadline {
                var pollEntry = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                let milliseconds = max(1, Int32(deadline.timeIntervalSinceNow * 1000))
                let ready = Darwin.poll(&pollEntry, 1, milliseconds)
                if ready < 0 {
                    if errno == EINTR { continue }
                    throw SerialError.system("读取串口", errno)
                }
                if ready == 0 { break }
                if pollEntry.revents & Int16(POLLERR | POLLHUP | POLLNVAL) != 0 { throw SerialError.disconnected }
                var bytes = [UInt8](repeating: 0, count: 1024)
                let count = Darwin.read(fd, &bytes, bytes.count)
                if count < 0 {
                    if errno == EAGAIN || errno == EINTR { continue }
                    throw SerialError.system("读取串口", errno)
                }
                if count > 0 {
                    for object in parser.feed(Data(bytes.prefix(count))) {
                        if object["o"] as? String == "getresult", object["t"] as? String == topic,
                           let value = object["v"] { return String(describing: value) }
                    }
                }
            }
            usleep(150_000)
        }
        throw SerialError.timeout(topic)
    }

    func send(_ data: Data) throws {
        guard !closed else { throw SerialError.disconnected }
        let segments = try Free2Protocol.frames(data, sequence: sequence)
        sequence = sequence % 9 + 1
        for segment in segments {
            var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            guard Darwin.poll(&pfd, 1, 1_000) > 0,
                  pfd.revents & Int16(POLLERR | POLLHUP | POLLNVAL) == 0 else { throw SerialError.disconnected }
            let written = segment.withUnsafeBytes { ptr in Darwin.write(fd, ptr.baseAddress!, ptr.count) }
            if written < 0 { throw SerialError.system("发送配置", errno) }
            guard written == segment.count else { throw SerialError.partialWrite }
            // Each segment must reach the USB device as a separate packet.
            usleep(20_000)
        }
        usleep(50_000)
    }
}
