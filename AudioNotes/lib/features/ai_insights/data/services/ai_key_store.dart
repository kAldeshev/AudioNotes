import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';

/// The user's AI keys, one per provider, so that a key is never sent to
/// another company. Kept in secure storage, with a copy in memory because
/// they are needed synchronously.
class AiKeyStore {
  AiKeyStore(this._storage);

  static const _prefix = 'ai_api_key_';
  static const _providers = ['openai', 'anthropic', 'nvidia', 'mock'];

  final FlutterSecureStorage _storage;
  final _keys = <String, String>{};
  Future<void> _writes = Future.value();

  String? operator [](String provider) => _keys[provider];

  /// Reads the saved keys and moves in the one older versions kept in
  /// plain preferences.
  Future<void> load(SharedPreferences prefs) async {
    for (final provider in _providers) {
      try {
        final key = await _storage.read(key: '$_prefix$provider');
        if (key != null && key.isNotEmpty) _keys[provider] = key;
      } catch (_) {
        // Unreadable, e.g. restored on another phone: asked for again.
      }
    }

    final legacy = prefs.getString(AppConstants.legacyAiApiKeyKey);
    if (legacy == null) return;
    final provider = _providerOf(legacy) ??
        prefs.getString(AppConstants.aiProviderTypeKey) ??
        'openai';
    if (legacy.isNotEmpty && _keys[provider] == null) {
      try {
        await set(provider, legacy);
      } catch (_) {
        return; // Still in memory; moved at the next launch.
      }
    }
    await prefs.remove(AppConstants.legacyAiApiKeyKey);
  }

  /// The old single key may belong to a provider selected earlier.
  static String? _providerOf(String key) => switch (key.trim()) {
        final k when k.startsWith('sk-ant-') => 'anthropic',
        final k when k.startsWith('nvapi-') => 'nvidia',
        final k when k.startsWith('sk-') => 'openai',
        _ => null,
      };

  /// Saves [key], or forgets it when empty. Writes keep their order while
  /// the user is typing.
  Future<void> set(String provider, String? key) {
    final value = key?.trim() ?? '';
    if (value.isEmpty) {
      _keys.remove(provider);
    } else {
      _keys[provider] = value;
    }
    final write = _writes.then((_) => value.isEmpty
        ? _storage.delete(key: '$_prefix$provider')
        : _storage.write(key: '$_prefix$provider', value: value));
    _writes = write.catchError((_) {});
    return write;
  }
}
