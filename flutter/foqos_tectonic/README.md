# Foqos Tectonic for Flutter

This Flutter plugin compiles complete LaTeX documents to PDF with a bundled Tectonic XeTeX engine. Compilation runs locally on iOS and macOS and does not download TeX packages at runtime.

<img src="https://raw.githubusercontent.com/jeffasante/foqos-tectonic/main/docs/flutter-ios-example.png" alt="Foqos Tectonic compiling an AMS math document in the Flutter iOS example" width="320" />

```dart
import 'package:foqos_tectonic/foqos_tectonic.dart';

final pdf = await FoqosTectonic.compile(r'''
\documentclass{article}
\usepackage{amsmath}
\begin{document}
\[
  E = mc^2
\]
\end{document}
''');
```

The returned value is a `Uint8List` containing a PDF. The package does not require a specific viewer. The included example uses the `printing` package to preview, print, and share the result.

Version 0.1.1 supports arm64 iOS devices, arm64 Apple Silicon simulators, and Apple Silicon macOS. See the repository root README for installation, architecture settings, supported TeX packages, native build instructions, limitations, licenses, and release guidance.
