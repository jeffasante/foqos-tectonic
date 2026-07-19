import FlutterMacOS
import Foundation
import FoqosTectonic

public final class FoqosTectonicPlugin: NSObject, FlutterPlugin {
    private let queue = DispatchQueue(
        label: "dev.foqos.tectonic_offline",
        qos: .userInitiated
    )

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "dev.foqos.tectonic_offline",
            binaryMessenger: registrar.messenger
        )
        registrar.addMethodCallDelegate(FoqosTectonicPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "compile":
            guard
                let arguments = call.arguments as? [String: Any],
                let source = arguments["source"] as? String,
                !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                result(FlutterError(
                    code: "invalid_source",
                    message: "The LaTeX source is empty.",
                    details: nil
                ))
                return
            }
            compile(source: source, result: result)
        case "version":
            result(String(cString: foqos_tectonic_bridge_version()))
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func compile(source: String, result: @escaping FlutterResult) {
        queue.async {
            do {
                let workURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("foqos-tectonic-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: workURL,
                    withIntermediateDirectories: true
                )
                defer { try? FileManager.default.removeItem(at: workURL) }

                let pdf = try Self.compileSynchronously(
                    source: source,
                    workingDirectory: workURL,
                    bundleURL: try Self.tectonicBundleURL()
                )
                DispatchQueue.main.async {
                    result(FlutterStandardTypedData(bytes: pdf))
                }
            } catch {
                DispatchQueue.main.async {
                    result(FlutterError(
                        code: "compile_failed",
                        message: error.localizedDescription,
                        details: nil
                    ))
                }
            }
        }
    }

    private static func tectonicBundleURL() throws -> URL {
        let marker = "packages/foqos_tectonic/assets/tectonic-bundle/SHA256SUM"
        let key = FlutterDartProject.lookupKey(forAsset: marker)
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent(key),
            Bundle.main.privateFrameworksURL?
                .appendingPathComponent("App.framework")
                .appendingPathComponent(key),
            Bundle.main.privateFrameworksURL?
                .appendingPathComponent("App.framework/Resources")
                .appendingPathComponent(key),
            Bundle.main.privateFrameworksURL?
                .appendingPathComponent("App.framework/flutter_assets")
                .appendingPathComponent(marker),
            Bundle.main.privateFrameworksURL?
                .appendingPathComponent("App.framework/Resources/flutter_assets")
                .appendingPathComponent(marker),
        ].compactMap { $0 }

        guard let hashURL = candidates.first(where: {
            FileManager.default.fileExists(atPath: $0.path)
        }) else {
            let searched = candidates.map(\.path).joined(separator: "\n")
            throw PluginError(
                "The offline Tectonic resource bundle is missing. Searched:\n\(searched)"
            )
        }
        return hashURL.deletingLastPathComponent()
    }

    private static func compileSynchronously(
        source: String,
        workingDirectory: URL,
        bundleURL: URL
    ) throws -> Data {
        var pdfPointer: UnsafeMutablePointer<UInt8>?
        var pdfLength = 0
        var errorPointer: UnsafeMutablePointer<CChar>?
        let bytes = Array(source.utf8)

        let code: Int32 = bytes.withUnsafeBufferPointer { buffer in
            workingDirectory.path.withCString { workPath in
                bundleURL.path.withCString { bundlePath in
                    foqos_tectonic_compile(
                        buffer.baseAddress,
                        buffer.count,
                        workPath,
                        bundlePath,
                        &pdfPointer,
                        &pdfLength,
                        &errorPointer
                    )
                }
            }
        }
        defer {
            if let errorPointer { foqos_tectonic_free_string(errorPointer) }
        }

        guard code == 0, let pdfPointer else {
            let message = errorPointer.map { String(cString: $0) }
                ?? "Tectonic failed with error code \(code)."
            throw PluginError(message)
        }
        let pdf = Data(bytes: pdfPointer, count: pdfLength)
        foqos_tectonic_free_bytes(pdfPointer, pdfLength)
        return pdf
    }
}

private struct PluginError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
