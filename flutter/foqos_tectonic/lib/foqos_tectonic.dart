import 'dart:async';

import 'package:flutter/services.dart';

class FoqosTectonicException implements Exception {
  const FoqosTectonicException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Offline LaTeX compilation backed by the bundled Tectonic XeTeX engine.
abstract final class FoqosTectonic {
  static const MethodChannel _channel = MethodChannel(
    'dev.foqos.tectonic_offline',
  );

  /// Compiles a complete LaTeX document and returns its PDF bytes.
  ///
  /// The native work happens on a serial background queue. No network request
  /// is made; TeX files are resolved from the package asset bundle.
  static Future<Uint8List> compile(
    String source, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    if (source.trim().isEmpty) {
      throw const FoqosTectonicException('The LaTeX source is empty.');
    }

    try {
      final pdf =
          await _channel.invokeMethod<Uint8List>('compile', <String, Object?>{
        'source': source,
      }).timeout(timeout);
      if (pdf == null || !_hasPdfHeader(pdf)) {
        throw const FoqosTectonicException(
          'Tectonic finished without producing a valid PDF.',
        );
      }
      return pdf;
    } on PlatformException catch (error) {
      throw FoqosTectonicException(
        error.message ?? 'Tectonic compilation failed.',
        code: error.code,
      );
    } on TimeoutException {
      throw FoqosTectonicException(
        'Tectonic did not finish within ${timeout.inSeconds} seconds.',
        code: 'timeout',
      );
    }
  }

  static Future<String> get version async {
    try {
      return await _channel.invokeMethod<String>('version') ?? 'unknown';
    } on PlatformException catch (error) {
      throw FoqosTectonicException(
        error.message ?? 'Could not read the Tectonic version.',
        code: error.code,
      );
    }
  }

  static bool _hasPdfHeader(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46;
  }
}
