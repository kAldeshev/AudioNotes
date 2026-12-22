import 'package:audio_notes/core/constants/app_constants.dart';
import 'package:audio_notes/features/ai_insights/data/services/ai_key_store.dart';
import 'package:audio_notes/features/ai_insights/domain/entities/ai_message.dart';
import 'package:audio_notes/features/ai_insights/domain/entities/ai_settings.dart';
import 'package:audio_notes/features/ai_insights/presentation/notifiers/ai_insights_notifier.dart';
import 'package:audio_notes/features/ai_insights/presentation/providers/ai_insights_providers.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();

  test('the old key moves to secure storage, to its own provider', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      AppConstants.legacyAiApiKeyKey: 'sk-ant-1',
      AppConstants.aiProviderTypeKey: 'openai',
    });
    final prefs = await SharedPreferences.getInstance();
    final keys = AiKeyStore(storage);
    await keys.load(prefs);

    expect(keys['anthropic'], 'sk-ant-1');
    expect(keys['openai'], isNull);
    expect(prefs.containsKey(AppConstants.legacyAiApiKeyKey), isFalse);

    final again = AiKeyStore(storage);
    await again.load(prefs);
    expect(again['anthropic'], 'sk-ant-1');
  });

  test('switching the provider does not carry the key over', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final keys = AiKeyStore(storage);
    final settings =
        AISettingsNotifier(await SharedPreferences.getInstance(), keys);

    await settings.update(settings.state.copyWith(apiKeyOverride: 'sk-1'));
    await settings.update(
        settings.state.copyWith(providerType: AIProviderType.anthropic));
    expect(settings.state.apiKeyOverride, isNull);

    await settings.update(settings.state.copyWith(apiKeyOverride: 'sk-ant-2'));
    await settings
        .update(settings.state.copyWith(providerType: AIProviderType.openai));
    expect(settings.state.apiKeyOverride, 'sk-1');
    expect(keys['anthropic'], 'sk-ant-2');
  });

  test('the chat sends the latest messages, starting with the user', () {
    final messages = [
      for (var i = 0; i < 15; i++)
        AIMessage(
          id: '$i',
          role: i.isEven ? AIRole.user : AIRole.assistant,
          content: '$i',
          timestamp: DateTime(2026),
        ),
    ];
    final history = AIInsightsNotifier.recentHistory(messages);
    expect(history.first.content, '6');
    expect(history.last.content, '14');
  });
}
