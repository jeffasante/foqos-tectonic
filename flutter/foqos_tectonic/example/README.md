# Flutter example

This application demonstrates the full Foqos Tectonic Flutter workflow:

1. Edit a complete LaTeX document.
2. Compile it locally with the bundled Tectonic XeTeX engine.
3. Display the returned PDF.
4. Print or share the PDF.

The sample compiles its default AMS math document automatically at startup.

```bash
flutter pub get
flutter run -d ios
```

Use `flutter run -d macos` for the macOS example. Version 0.1.0 requires Apple Silicon because the XCFramework does not yet contain Intel slices.
