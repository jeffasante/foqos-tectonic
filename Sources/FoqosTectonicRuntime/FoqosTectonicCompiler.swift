import Foundation
import FoqosTectonic

public struct FoqosTectonicError: LocalizedError, Sendable {
    public let code: Int32
    public let message: String

    public init(code: Int32, message: String) {
        self.code = code
        self.message = message
    }

    public var errorDescription: String? { message }
}

public enum FoqosTectonicCompiler {
    private static let compileQueue = DispatchQueue(
        label: "dev.foqos.tectonic.compile",
        qos: .userInitiated
    )

    /// Compiles a complete UTF-8 LaTeX document without network access.
    ///
    /// When no paths are supplied, the compiler uses the package's bundled
    /// TeX resources and a unique directory inside the app's temporary folder.
    public static func compile(
        input: String,
        workingDirectory: URL? = nil,
        bundleURL: URL? = nil
    ) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            compileQueue.async {
                continuation.resume(with: Result {
                    try compileSynchronously(
                        input: input,
                        workingDirectory: workingDirectory,
                        bundleURL: bundleURL
                    )
                })
            }
        }
    }

    /// Synchronous API for command-line tools and controlled background queues.
    /// UI applications should normally call the asynchronous `compile` method.
    public static func compileSynchronously(
        input: String,
        workingDirectory: URL? = nil,
        bundleURL: URL? = nil
    ) throws -> Data {
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw FoqosTectonicError(code: 1, message: "The LaTeX source is empty.")
        }

        let ownsWorkingDirectory = workingDirectory == nil
        let workURL = workingDirectory ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("foqos-tectonic-\(UUID().uuidString)", isDirectory: true)
        let resourcesURL = try bundleURL ?? packagedBundleURL()

        guard workURL.isFileURL, resourcesURL.isFileURL else {
            throw FoqosTectonicError(
                code: 1,
                message: "Working and resource bundle locations must be local file URLs."
            )
        }

        try FileManager.default.createDirectory(
            at: workURL,
            withIntermediateDirectories: true
        )
        defer {
            if ownsWorkingDirectory {
                try? FileManager.default.removeItem(at: workURL)
            }
        }

        var pdfPointer: UnsafeMutablePointer<UInt8>?
        var pdfLength = 0
        var errorPointer: UnsafeMutablePointer<CChar>?
        let source = Array(input.utf8)

        let result: Int32 = source.withUnsafeBufferPointer { sourceBuffer in
            workURL.path.withCString { workingPath in
                resourcesURL.path.withCString { bundlePath in
                    foqos_tectonic_compile(
                        sourceBuffer.baseAddress,
                        sourceBuffer.count,
                        workingPath,
                        bundlePath,
                        &pdfPointer,
                        &pdfLength,
                        &errorPointer
                    )
                }
            }
        }

        defer {
            if let errorPointer {
                foqos_tectonic_free_string(errorPointer)
            }
        }

        guard result == 0, let pdfPointer else {
            let message = errorPointer.map { String(cString: $0) }
                ?? "Tectonic failed with error code \(result)."
            throw FoqosTectonicError(code: result, message: message)
        }

        let pdf = Data(bytes: pdfPointer, count: pdfLength)
        foqos_tectonic_free_bytes(pdfPointer, pdfLength)
        return pdf
    }

    public static var version: String {
        String(cString: foqos_tectonic_bridge_version())
    }

    private static func packagedBundleURL() throws -> URL {
        guard let url = Bundle.module.url(
            forResource: "tectonic-bundle",
            withExtension: nil
        ) else {
            throw FoqosTectonicError(
                code: 1,
                message: "The offline Tectonic resource bundle is missing."
            )
        }
        return url
    }
}
