import 'dart:io';

import 'package:audio_notes/core/l10n/l10n.dart';
import 'package:audio_notes/core/l10n/ru.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys of `tr('...')` calls with a literal key, joined across adjacent
/// literals as Dart does.
Set<String> _keysInCode() {
  const lit = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""";
  final call = RegExp('(?<![\\w.])tr\\(\\s*((?:$lit\\s*)+)[,)]');
  final part = RegExp(lit);
  final keys = <String>{};
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.contains('l10n'));
  for (final file in files) {
    for (final m in call.allMatches(file.readAsStringSync())) {
      keys.add(
        part.allMatches(m.group(1)!).map((p) {
          final body = p.group(0)!;
          return body
              .substring(1, body.length - 1)
              .replaceAll(r"\'", "'")
              .replaceAll(r'\"', '"')
              .replaceAll(r'\n', '\n')
              .replaceAll(r'\$', r'$');
        }).join(),
      );
    }
  }
  return keys;
}

Set<String> _placeholders(String s) =>
    RegExp(r'\{\d+\}').allMatches(s).map((m) => m.group(0)!).toSet();

void main() {
  tearDown(() => L10n.current = AppLocale.en);

  test('every interface string has a Russian translation', () {
    final missing = _keysInCode().where((k) => !ruStrings.containsKey(k));
    expect(missing, isEmpty);
  });

  test('translations use only the placeholders of their key', () {
    // A translation may drop one, like the English "st"/"nd" day suffix.
    for (final e in ruStrings.entries) {
      expect(
        _placeholders(e.key).containsAll(_placeholders(e.value)),
        isTrue,
        reason: e.key,
      );
    }
  });

  test('tr fills placeholders and falls back to English', () {
    expect(tr('Version {0} is available', {'0': '2.3.0'}),
        'Version 2.3.0 is available');
    L10n.current = AppLocale.ru;
    expect(tr('Version {0} is available', {'0': '2.3.0'}),
        'Доступна версия 2.3.0');
    expect(tr('Not translated anywhere'), 'Not translated anywhere');
  });

  test('Russian plurals', () {
    String times(int n) => trCount(n,
        one: 'time',
        other: 'times',
        ruOne: 'раз',
        ruFew: 'раза',
        ruMany: 'раз');
    expect(times(2), '2 times');
    L10n.current = AppLocale.ru;
    expect(
      [1, 2, 5, 11, 21, 22, 25].map(times),
      ['1 раз', '2 раза', '5 раз', '11 раз', '21 раз', '22 раза', '25 раз'],
    );
  });

  test('language codes', () {
    expect(AppLocale.fromCode('ru'), AppLocale.ru);
    expect(AppLocale.fromCode('kk'), AppLocale.en);
    expect(AppLocale.fromCode(null), AppLocale.en);
  });
}
