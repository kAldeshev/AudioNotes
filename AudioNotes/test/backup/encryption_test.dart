import 'dart:convert';

import 'package:audio_notes/features/backup/data/services/encryption_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = EncryptionService(iterations: 10);
  final data = utf8.encode('tasks');

  test('decrypts what it encrypted', () async {
    final file = await service.encrypt(data, 'пароль');
    expect(await service.decrypt(file, 'пароль'), data);
  });

  test('the same data never encrypts to the same bytes', () async {
    expect(
      await service.encrypt(data, 'p'),
      isNot(await service.encrypt(data, 'p')),
    );
  });

  test('Cyrillic letters are not cut to one byte', () async {
    final file = await service.encrypt(data, 'пароль');
    final cut = String.fromCharCodes('пароль'.codeUnits.map((c) => c & 0xff));
    await expectLater(service.decrypt(file, cut), throwsA(anything));
  });

  test('a changed byte anywhere is noticed', () async {
    final file = await service.encrypt(data, 'p');
    for (final i in [8, 24, 36, file.length - 1]) {
      final broken = file.sublist(0)..[i] ^= 1;
      await expectLater(service.decrypt(broken, 'p'), throwsA(anything));
    }
  });

  test('opens files of versions up to 2.4.4', () async {
    final old = base64.decode(
      'znenih7Gl7TXTzVKZzm2P8WDCpp8fB+NoeOXly1MUhk=',
    );
    expect(utf8.decode(await service.decrypt(old, 'пароль')), 'old backup');
  });
}
