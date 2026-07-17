import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

class EncryptionService {
  static const _salt = 'AudioNotes_Backup_Salt_v1';
  static const _iterations = 100000;
  static const _keyLength = 32;

  Uint8List encrypt(Uint8List plaintext, String password) {
    final keyBytes = _deriveKey(password);
    final key = enc.Key(keyBytes);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(plaintext, iv: iv);

    final result = Uint8List(16 + encrypted.bytes.length);
    result.setAll(0, iv.bytes);
    result.setAll(16, encrypted.bytes);
    return result;
  }

  Uint8List decrypt(Uint8List data, String password) {
    if (data.length < 17) {
      throw const FormatException('Invalid encrypted data: too short');
    }
    final keyBytes = _deriveKey(password);
    final key = enc.Key(keyBytes);
    final iv = enc.IV(Uint8List.fromList(data.sublist(0, 16)));
    final ciphertext = enc.Encrypted(Uint8List.fromList(data.sublist(16)));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final decrypted = encrypter.decryptBytes(ciphertext, iv: iv);
    return Uint8List.fromList(decrypted);
  }

  Uint8List _deriveKey(String password) {
    return _pbkdf2HmacSha256(
      password.codeUnits,
      _salt.codeUnits,
      _iterations,
      _keyLength,
    );
  }

  Uint8List _pbkdf2HmacSha256(
    List<int> password,
    List<int> salt,
    int iterations,
    int keyLength,
  ) {
    final result = <int>[];
    var block = 1;

    while (result.length < keyLength) {
      final blockBytes = [
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ];
      var u = Hmac(sha256, password).convert([...salt, ...blockBytes]).bytes;
      final acc = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = Hmac(sha256, password).convert(u).bytes;
        for (var j = 0; j < acc.length; j++) {
          acc[j] ^= u[j];
        }
      }
      result.addAll(acc);
      block++;
    }

    return Uint8List.fromList(result.sublist(0, keyLength));
  }
}
