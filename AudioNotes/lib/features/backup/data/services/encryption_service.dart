import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

/// Password encryption of backups.
///
/// Format 2: "ANB2", PBKDF2 iterations (4 bytes), salt (16), nonce (12), then
/// AES-256-GCM output. The bytes before it are authenticated too. Files
/// without the "ANB2" mark come from versions up to 2.4.4.
class EncryptionService {
  const EncryptionService({this.iterations = 200000});

  static const _magic = [0x41, 0x4e, 0x42, 0x32]; // ANB2
  static const _saltLength = 16;
  static const _nonceLength = 12;
  static const _headerLength = 4 + 4 + _saltLength + _nonceLength;
  static const _keyLength = 32;

  /// A damaged file must not keep the phone busy for hours.
  static const _maxIterations = 5000000;

  static const _legacySalt = 'AudioNotes_Backup_Salt_v1';
  static const _legacyIterations = 100000;

  final int iterations;

  /// Runs in the background: deriving the key takes a while.
  Future<Uint8List> encrypt(Uint8List plaintext, String password) {
    final rounds = iterations;
    return Isolate.run(() => _encrypt(plaintext, password, rounds));
  }

  Future<Uint8List> decrypt(Uint8List data, String password) =>
      Isolate.run(() => _decrypt(data, password));

  static Uint8List _encrypt(Uint8List plaintext, String password, int rounds) {
    final salt = enc.SecureRandom(_saltLength).bytes;
    final nonce = enc.SecureRandom(_nonceLength).bytes;
    final header = Uint8List(_headerLength)
      ..setAll(0, _magic)
      ..setAll(8, salt)
      ..setAll(8 + _saltLength, nonce);
    ByteData.sublistView(header).setUint32(4, rounds);

    final key = _pbkdf2(utf8.encode(password), salt, rounds);
    final encrypted = _gcm(key).encryptBytes(
      plaintext,
      iv: enc.IV(nonce),
      associatedData: header,
    );
    return Uint8List.fromList([...header, ...encrypted.bytes]);
  }

  static Uint8List _decrypt(Uint8List data, String password) {
    if (!_isFormat2(data)) return _decryptLegacy(data, password);
    if (data.length < _headerLength + 16) {
      throw const FormatException('Invalid encrypted data: too short');
    }
    final header = Uint8List.sublistView(data, 0, _headerLength);
    final rounds = ByteData.sublistView(header).getUint32(4);
    if (rounds < 1 || rounds > _maxIterations) {
      throw const FormatException(
          'Invalid backup format. The file may be corrupted.');
    }
    final salt = header.sublist(8, 8 + _saltLength);
    final nonce = header.sublist(8 + _saltLength);
    final key = _pbkdf2(utf8.encode(password), salt, rounds);
    return Uint8List.fromList(_gcm(key).decryptBytes(
      enc.Encrypted(data.sublist(_headerLength)),
      iv: enc.IV(nonce),
      associatedData: header,
    ));
  }

  static bool _isFormat2(Uint8List data) {
    if (data.length < _magic.length) return false;
    for (var i = 0; i < _magic.length; i++) {
      if (data[i] != _magic[i]) return false;
    }
    return true;
  }

  static Uint8List _decryptLegacy(Uint8List data, String password) {
    if (data.length < 17) {
      throw const FormatException('Invalid encrypted data: too short');
    }
    // codeUnits, not UTF-8: that is how those files were written.
    final key =
        _pbkdf2(password.codeUnits, _legacySalt.codeUnits, _legacyIterations);
    final encrypter =
        enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.cbc));
    return Uint8List.fromList(encrypter.decryptBytes(
      enc.Encrypted(data.sublist(16)),
      iv: enc.IV(data.sublist(0, 16)),
    ));
  }

  static enc.Encrypter _gcm(Uint8List key) =>
      enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.gcm));

  /// PBKDF2-HMAC-SHA256. One block is enough: the key is as long as the hash.
  static Uint8List _pbkdf2(List<int> password, List<int> salt, int rounds) {
    final hmac = Hmac(sha256, password);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final key = Uint8List.fromList(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < _keyLength; j++) {
        key[j] ^= u[j];
      }
    }
    return key;
  }
}
