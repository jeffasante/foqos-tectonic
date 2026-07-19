import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foqos_tectonic/foqos_tectonic.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.foqos.tectonic_offline');

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('returns native PDF bytes', () async {
    final expected = Uint8List.fromList(<int>[0x25, 0x50, 0x44, 0x46, 1]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'compile');
      expect((call.arguments as Map<Object?, Object?>)['source'],
          contains('documentclass'));
      return expected;
    });

    final result = await FoqosTectonic.compile(
      r'\documentclass{article}\begin{document}Hi\end{document}',
    );

    expect(result, expected);
  });

  test('rejects empty source before calling native code', () async {
    expect(
      () => FoqosTectonic.compile('   '),
      throwsA(isA<FoqosTectonicException>()),
    );
  });
}
