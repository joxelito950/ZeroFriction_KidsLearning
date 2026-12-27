import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// HU-006 R11: la tienda falsa (Premium sin pagar) solo existe en depuración.
/// Si alguien la usa fuera de una expresión con `kDebugMode`, podría llegar al
/// release y regalar Premium a todo el mundo.
void main() {
  test('FakePremiumStore is only created behind kDebugMode', () {
    final List<File> sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart') && !file.path.endsWith('fake_premium_store.dart'))
        .toList();
    final List<String> offenders = [];
    for (final File file in sources) {
      final String source = file.readAsStringSync();
      for (final Match match in RegExp(r'FakePremiumStore\(').allMatches(source)) {
        // La sentencia completa en la que aparece: desde el ; o la llave anterior.
        final int start = source.lastIndexOf(RegExp(r'[;{}]'), match.start) + 1;
        final String statement = source.substring(start, match.start);
        if (!statement.contains('kDebugMode')) offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty, reason: 'FakePremiumStore outside kDebugMode');
  });

  test('the debug switch needs both a debug build and PREMIUM_DEBUG', () {
    final String main = File('lib/main.dart').readAsStringSync();
    expect(main, contains("bool.fromEnvironment('PREMIUM_DEBUG')"));
    expect(main, contains('if (kDebugMode && _premiumDebug) AccessPolicy.everythingFree = false;'));
  });

  test('the real-store test switch (HU-006 delivery 4) is debug-only too', () {
    final String main = File('lib/main.dart').readAsStringSync();
    expect(main, contains("bool.fromEnvironment('PREMIUM_PLAY_TEST')"));
    final List<String> offenders = [];
    for (final File file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final String source = file.readAsStringSync();
      for (final Match match in RegExp(r'foundersIgnored = true').allMatches(source)) {
        final int start = source.lastIndexOf(RegExp(r'if \('), match.start);
        if (start < 0 || !source.substring(start, match.start).contains('kDebugMode && _premiumPlayTest')) {
          offenders.add(file.path);
        }
      }
    }
    expect(offenders, isEmpty, reason: 'foundersIgnored set outside the debug switch');
    expect(main, contains('foundersIgnored = true'));
  });
}
