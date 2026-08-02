# Foqos Tectonic

Foqos Tectonic is an offline LaTeX-to-PDF compiler for iOS, iOS Simulator, and macOS. It packages the Rust-based [Tectonic](https://github.com/tectonic-typesetting/tectonic) typesetting engine as an Apple XCFramework and provides small APIs for Swift and Flutter applications.

The compiler runs inside the application process. It does not launch a command-line program, contact a server, or download TeX packages while the app is running. A frozen TeX resource bundle is included with the package so compilation works in an iOS sandbox and without an internet connection.

This repository is a practical example of cross-compiling a Rust project with native C dependencies for Apple platforms, exposing a stable C ABI, wrapping that ABI in Swift, and making the same compiler available through a Flutter plugin.

<img
  src="docs/flutter-ios-example.png"
  alt="Flutter example compiling an AMS math document on an iOS Simulator"
  width="320"
>

## What the project contains

| Part | Purpose |
| --- | --- |
| `Frameworks/FoqosTectonic.xcframework` | Static native compiler for iOS device, arm64 iOS Simulator, and Apple Silicon macOS |
| `Sources/FoqosTectonicRuntime` | Swift Package wrapper and bundled TeX resources |
| `flutter/foqos_tectonic` | Flutter plugin for iOS and macOS |
| `Examples/SwiftExample` | SwiftUI application that edits LaTeX and displays the resulting PDF |
| `flutter/foqos_tectonic/example` | Flutter application with an editor, compiler button, PDF preview, printing, and sharing |
| `Native/bridge` | Rust C-compatible bridge over Tectonic's library API |
| `Scripts` | Reproducible dependency and XCFramework build scripts |
| `LICENSES` | Licenses for the main native components included in the binary |

## Supported platforms

- iOS 13 or later on arm64 devices
- iOS 13 or later on arm64 Apple Silicon simulators
- macOS 11 or later on Apple Silicon
- Swift 5.9 or later for Swift Package Manager
- Flutter 3.19 or later and Dart 3.3 or later

Intel macOS and x86_64 iOS Simulator slices are not included in version 0.1.0. Android, Windows, Linux, and web are also not included. The Dart API reports an unsupported plugin error if it is used on a platform without a native implementation.

Because the simulator slice is arm64-only, applications must exclude `x86_64` from iOS Simulator builds. In Xcode, add this build setting to the application target:

```text
EXCLUDED_ARCHS[sdk=iphonesimulator*] = x86_64
```

For macOS applications, build the target for `arm64`. The included examples already contain these settings.

## How it works

The public API accepts a complete LaTeX document as a UTF-8 string and returns PDF bytes.

```text
Swift or Dart source string
        |
        v
Platform wrapper on a background queue
        |
        v
Stable C ABI with explicit buffer ownership
        |
        v
Rust Tectonic processing session
        |
        +---- local TeX resource bundle
        +---- sandbox temporary directory
        |
        v
PDF byte buffer or complete compiler error
```

The Rust layer writes the original source to a temporary working directory, loads TeX files only from the supplied local bundle, runs Tectonic with PDF output, reads the generated PDF, and returns ownership of the bytes to the caller. Separate free functions release PDF and error buffers allocated by Rust.

Network-backed bundle implementations are never created. Shell escape is disabled. Old output files are removed before every compilation so a failed build cannot return a stale PDF.

## Swift installation

In Xcode, choose **File > Add Package Dependencies** and enter the Git URL for this repository. Add the `FoqosTectonicRuntime` product to the application target.

For a local checkout, add this package path:

```text
/path/to/foqos-tectonic
```

Then import the runtime and compile from an asynchronous context:

```swift
import FoqosTectonicRuntime

let source = #"""
\documentclass{article}
\usepackage{amsmath}
\begin{document}
\[
  E = mc^2
\]
\end{document}
"""#

do {
    let pdfData = try await FoqosTectonicCompiler.compile(input: source)
    try pdfData.write(to: outputURL, options: .atomic)
} catch let error as FoqosTectonicError {
    print("Tectonic error \(error.code): \(error.message)")
}
```

The asynchronous API serializes compilation on a background queue. A synchronous API is also available for tests, command-line programs, and callers that already manage their own worker queue:

```swift
let pdfData = try FoqosTectonicCompiler.compileSynchronously(input: source)
```

Applications can supply their own sandbox directory and local bundle URL when they need to keep log files or use a different frozen bundle:

```swift
let pdfData = try await FoqosTectonicCompiler.compile(
    input: source,
    workingDirectory: workURL,
    bundleURL: bundleURL
)
```

Both URLs must be local file URLs. The package never accepts an HTTP bundle URL.

## Running the Swift example

The example uses XcodeGen so the project file can be recreated from readable source control files.

```bash
cd Examples/SwiftExample
xcodegen generate
open FoqosTectonicExample.xcodeproj
```

Select an arm64 iOS Simulator or a physical device, then run the `FoqosTectonicExample` scheme. The application starts with a complete AMS math document and displays the compiled PDF using PDFKit.

## Flutter installation

Until the plugin is published to pub.dev, reference this Git repository and the plugin subdirectory:

```yaml
dependencies:
  foqos_tectonic:
    git:
      url: https://github.com/jeffasante/foqos-tectonic.git
      ref: v0.1.0
      path: flutter/foqos_tectonic
```

The plugin pod applies the arm64 setting to its own target. If an existing Flutter application still attempts a universal simulator build, add the following inside its Podfile `post_install` target loop:

```ruby
target.build_configurations.each do |config|
  config.build_settings['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'i386 x86_64'
end
```

Compile a complete document with the Dart API:

```dart
import 'dart:typed_data';
import 'package:foqos_tectonic/foqos_tectonic.dart';

final Uint8List pdf = await FoqosTectonic.compile(r'''
\documentclass{article}
\usepackage{amsmath}
\begin{document}
\[
  E = mc^2
\]
\end{document}
''');
```

The returned `Uint8List` can be written to a file, displayed by a PDF widget, printed, or passed to a sharing package. Foqos Tectonic does not require a particular PDF viewer.

For example, with the `printing` package:

```dart
PdfPreview(
  build: (_) async => pdf,
  allowPrinting: true,
  allowSharing: true,
  pdfFileName: 'document.pdf',
)
```

## Running the Flutter example

```bash
cd flutter/foqos_tectonic/example
flutter pub get
flutter run -d ios
```

For macOS:

```bash
flutter run -d macos
```

The example includes source editing, offline compilation, error display, PDF preview, printing, and sharing.

## Offline TeX bundle

The package contains a frozen 47 MB bundle with 387 files. It includes the compiled LaTeX format, Latin Modern fonts, Unicode support files, and packages used by the examples and the original Foqos integration. Important included packages are:

- `article`
- `amsmath`, `amsfonts`, `amssymb`, and `amsthm`
- `mathtools`
- `geometry`
- `graphicx`
- `titlesec`
- `hyperref`
- `fontspec`
- `color` and `xcolor`
- `verbatim`

This is not a complete TeX Live installation. A document that requests a package outside the frozen bundle fails with a normal LaTeX missing-file error. The runtime does not download the missing package.

The bundle marker is `SHA256SUM`. Its recorded content hash is `36ebad1eba76cecaa8fbf5a4d7904f8f138de07cfb2eb2bdfcd07efe39d5eabb`, and it records 387 files. Treat changes to the TeX bundle as a versioned runtime change.

## Error handling

Native errors contain Tectonic's compiler output, including the first LaTeX error and source line when the engine provides them. Flutter reports these errors as `FoqosTectonicException`. Swift reports them as `FoqosTectonicError`.

Applications should parse or summarize the compiler log before presenting it as the primary user-facing message. Retaining the complete log behind a details view is useful for debugging missing packages, malformed source, and font errors.

## Building the XCFramework from source

The checked-in XCFramework is ready to use. Rebuilding it requires:

- macOS on Apple Silicon
- Xcode command-line tools
- Rust with `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `aarch64-apple-darwin` targets
- CMake and Ninja
- Python 3
- `pkg-config`
- Homebrew ICU headers from `icu4c@78`, or an `ICU_INCLUDE_DIR` override

Install the Rust targets:

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin
```

Fetch the pinned sources and build all slices:

```bash
./Scripts/setup-sources.sh
./Scripts/build-xcframework.sh
```

The setup script checks out Tectonic commit `5ee6cc2451ee6fd264beaf6d53ba6130ddd7925f`. It also downloads the pinned libpng, FreeType, Graphite2, and Fontconfig sources. The build script cross-compiles those C libraries with the Apple SDK sysroots, builds the Rust bridge as static libraries, and creates `Frameworks/FoqosTectonic.xcframework`.

The native dependency choices are deliberate:

| Dependency | Apple build strategy |
| --- | --- |
| Tectonic and its Rust crates | Cargo cross-compilation with network features disabled |
| libpng | Static CMake build for each Apple target |
| FreeType | Static CMake build using the target libpng and Apple zlib |
| Graphite2 | Static CMake build for each Apple target |
| Fontconfig | Static Meson build with a sandbox-local runtime configuration |
| Expat, zlib, and ICU runtime | Linked from Apple system libraries |

## Testing

Version 0.1.0 has been validated with the following checks:

| Check | Result |
| --- | --- |
| Swift Package end-to-end AMS math compilation | Passed; generated a valid PDF |
| Flutter Dart analysis and unit tests | Passed |
| SwiftUI iOS Simulator sample build | Passed |
| Flutter iOS Simulator sample build and runtime compile | Passed; generated and displayed an 11 KB PDF |
| Flutter macOS sample build and runtime compile | Passed; generated an 11 KB PDF |

Run the Swift package test:

```bash
xcrun swift test
```

Run the Flutter unit tests:

```bash
cd flutter/foqos_tectonic
flutter test
```

Build both sample applications before making a release:

```bash
cd Examples/SwiftExample
xcodegen generate
xcodebuild \
  -project FoqosTectonicExample.xcodeproj \
  -scheme FoqosTectonicExample \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build

cd ../../flutter/foqos_tectonic/example
flutter build ios --simulator --debug
flutter build macos --debug
```

## Distribution notes

The XCFramework is about 129 MB before compression and each contained static library is below GitHub's 100 MB per-file limit. For a long-lived public project, publish a zipped XCFramework as a versioned GitHub Release asset and change `Package.swift` to a remote binary target with a checksum. This keeps normal source checkouts smaller.

Create the release archive and print its Swift Package checksum with:

```bash
./Scripts/package-release.sh 0.1.0
```

The script writes the zipped XCFramework and a `.sha256` checksum file under
`.build/releases`.

GitHub Actions publishes these files automatically when a version tag is pushed.
For example:

```bash
git tag -a v0.1.0 -m "Foqos Tectonic 0.1.0"
git push origin v0.1.0
```

The release workflow runs the Swift and Flutter tests before creating the GitHub
Release. It uses the tag name as the package version and generates release notes
from the commits since the previous tag. A normal branch push runs CI but does not
publish a release.

The TeX resource bundle is intentionally kept separate from the binary because developers may need to audit, reduce, or replace it. Removing package files without rebuilding and testing the format can break compilation.

## Security and platform limits

- Shell escape is disabled.
- Runtime TeX package downloads are disabled.
- Compilation uses an application sandbox or temporary directory.
- User-provided LaTeX is still untrusted input to a large native typesetting engine. Apply timeouts at the application layer and avoid compiling many documents concurrently.
- This package currently serializes calls within each Swift or Flutter wrapper. Separate processes can still compile at the same time.
- The bundled fonts and packages determine which documents can compile offline.

## License

The wrapper code in this repository is available under the MIT License. Tectonic and its native dependencies retain their own licenses. See `LICENSES` and `THIRD_PARTY_NOTICES.md` before redistributing the binary or TeX resources.

This project is an independent integration and is not an official Tectonic release.
