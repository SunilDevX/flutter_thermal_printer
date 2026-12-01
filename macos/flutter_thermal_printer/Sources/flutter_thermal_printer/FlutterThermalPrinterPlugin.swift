import ApplicationServices
import Cocoa
import FlutterMacOS

public class FlutterThermalPrinterPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "flutter_thermal_printer", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(FlutterThermalPrinterPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        let printerName = args?["name"] as? String ?? ""
        switch call.method {
        case "getPlatformVersion":
            result("macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
        case "getUsbDevicesList":
            result(getAllPrinters())
        case "connect", "isConnected":
            result(isReady(printerName: printerName))
        case "printText":
            let data = args?["data"] as? [Int] ?? []
            let path = args?["path"] as? String ?? ""
            printData(printerName: printerName, data: data, path: path) { success in
                result(success)
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Installed print queues, in the shape Dart's `Printer.fromJson` reads.
    func getAllPrinters() -> [[String: Any]] {
        let metadataByName = PrinterDiscovery.metadataByName()
        return NSPrinter.printerNames.enumerated().map { index, name in
            let metadata = metadataByName[name] ?? [:]
            // Keep queue identity separate from the actual device URI.
            let queueName = metadata["queueName"] ?? name
            var record: [String: Any] = [
                "name": name,
                // Queues have no USB IDs; these keep the old values for apps that stored them.
                "vendorId": Int(nameHash(name) % 65535),
                "productId": (index + 1) * 1000,
                "queueName": queueName,
                "address": queueName,
            ]
            record["deviceUri"] = metadata["deviceUri"]
            return record
        }
    }

    private func nameHash(_ string: String) -> UInt {
        var hash = 0
        for char in string.utf8 {
            hash = hash &* 31 &+ Int(char)
        }
        return hash.magnitude
    }

    func isReady(printerName: String) -> Bool {
        guard NSPrinter.printerNames.contains(printerName) else {
            return false
        }
        // A stopped queue (paused, or halted after an error) holds jobs instead of printing them.
        return PrinterDiscovery.metadataByName()[printerName]?["state"] != String(kPMPrinterStopped)
    }

    /// Calls [completion] on the main thread.
    func printData(printerName: String, data: [Int], path: String, completion: @escaping (Bool) -> Void) {
        guard let printer = NSPrinter(name: printerName) else {
            NSLog("flutter_thermal_printer: printer not found: \(printerName)")
            completion(false)
            return
        }
        // `path` carries the CUPS queue ID (Printer.address); lp -d needs it, not the display name.
        let queue = path.isEmpty ? printer.name.replacingOccurrences(of: " ", with: "_") : path

        // lp blocks until the job is spooled, so keep it off the main thread.
        DispatchQueue.global(qos: .userInitiated).async {
            let success = self.printRaw(queue: queue, data: Data(data.map { UInt8($0 & 0xFF) }))
            DispatchQueue.main.async {
                completion(success)
            }
        }
    }

    /// Hands [data] to the CUPS queue unchanged.
    private func printRaw(queue: String, data: Data) -> Bool {
        guard let lp = ["/usr/bin/lp", "/bin/lp", "/usr/local/bin/lp"]
            .first(where: { FileManager.default.fileExists(atPath: $0) }) else {
            NSLog("flutter_thermal_printer: lp not found")
            return false
        }
        let file = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("thermal_print_\(UUID().uuidString).bin")
        defer { try? FileManager.default.removeItem(at: file) }
        do {
            try data.write(to: file)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: lp)
            // With -o raw CUPS ignores page and media options, so none are passed.
            process.arguments = ["-d", queue, "-o", "raw", file.path]
            let errorPipe = Pipe()
            process.standardError = errorPipe
            process.standardOutput = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                let message = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                NSLog("flutter_thermal_printer: lp exited with \(process.terminationStatus): \(message)")
                return false
            }
            return true
        } catch {
            NSLog("flutter_thermal_printer: printing to \(queue) failed: \(error)")
            return false
        }
    }
}
