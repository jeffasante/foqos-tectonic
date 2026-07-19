# Contributing

Contributions should keep the runtime offline-first and preserve the public Swift and Dart APIs unless a versioned breaking change is planned.

## Development process

1. Create a branch from `main`.
2. Make a focused change.
3. Add or update tests.
4. Run `xcrun swift test` from the repository root.
5. Run `flutter analyze` and `flutter test` from `flutter/foqos_tectonic`.
6. Build the Swift and Flutter examples when changing native code, resources, build settings, or platform wrappers.
7. Explain platform, binary-size, bundle-size, and license effects in the pull request.

Do not add runtime network package fetching without a separate design discussion. Do not silently remove files from the TeX resource bundle. A bundle change must update its marker, package inventory, tests, and changelog.

Native changes should keep the C ABI small and explicit. Buffers allocated by Rust must always have matching release functions, and calls that can take significant time must remain off the main UI thread.
