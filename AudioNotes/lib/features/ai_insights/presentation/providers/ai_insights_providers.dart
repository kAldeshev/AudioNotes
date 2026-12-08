import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../data/datasources/conversation_local_datasource.dart';
import '../../data/repositories/ai_conversation_repository_impl.dart';
import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_settings.dart';
import '../../domain/repositories/ai_conversation_repository.dart';
import '../notifiers/ai_insights_notifier.dart';
import '../state/ai_insights_state.dart';

// ─── Settings notifier ────────────────────────────────────────────────────────

class AISettingsNotifier extends StateNotifier<AISettings> {
  AISettingsNotifier(this._prefs) : super(_load(_prefs));

  final SharedPreferences _prefs;

  static AISettings _load(SharedPreferences prefs) {
    final providerName = prefs.getString(AppConstants.aiProviderTypeKey);
    final providerType = providerName != null
        ? AIProviderType.values.firstWhere(
            (t) => t.name == providerName,
            orElse: () => AIProviderType.openai,
          )
        : AIProviderType.openai;

    final model =
        prefs.getString(AppConstants.aiModelKey) ?? _defaultModel(providerType);

    return AISettings(
      providerType: providerType,
      model: model,
      isEnabled: prefs.getBool(AppConstants.aiEnabledKey) ?? false,
      historyEnabled: prefs.getBool(AppConstants.aiHistoryEnabledKey) ?? true,
      apiKeyOverride: prefs.getString(AppConstants.aiApiKeyOverrideKey),
    );
  }

  static String _defaultModel(AIProviderType type) => switch (type) {
        AIProviderType.openai => 'gpt-4o-mini',
        AIProviderType.anthropic => 'claude-haiku-4-5-20251001',
        AIProviderType.nvidia => AppConstants.nvidiaDefaultModel,
        AIProviderType.mock => 'mock',
      };

  Future<void> update(AISettings updated) async {
    await _prefs.setString(
        AppConstants.aiProviderTypeKey, updated.providerType.name);
    await _prefs.setString(AppConstants.aiModelKey, updated.model);
    await _prefs.setBool(AppConstants.aiEnabledKey, updated.isEnabled);
    await _prefs.setBool(
        AppConstants.aiHistoryEnabledKey, updated.historyEnabled);
    if (updated.apiKeyOverride != null && updated.apiKeyOverride!.isNotEmpty) {
      await _prefs.setString(
          AppConstants.aiApiKeyOverrideKey, updated.apiKeyOverride!);
    } else {
      await _prefs.remove(AppConstants.aiApiKeyOverrideKey);
    }
    state = updated;
  }
}

final aiSettingsProvider =
    StateNotifierProvider<AISettingsNotifier, AISettings>((ref) {
  return AISettingsNotifier(ref.watch(sharedPreferencesProvider));
});

// ─── Conversation repository ──────────────────────────────────────────────────

final conversationLocalDatasourceProvider =
    Provider<ConversationLocalDatasource>(
  (_) => ConversationLocalDatasourceImpl(),
);

final aiConversationRepositoryProvider =
    Provider<AIConversationRepository>((ref) {
  return AIConversationRepositoryImpl(
    ref.watch(conversationLocalDatasourceProvider),
  );
});

final aiConversationsProvider =
    FutureProvider<List<AIConversation>>((ref) async {
  return ref.watch(aiConversationRepositoryProvider).list();
});

// ─── Chat notifier ────────────────────────────────────────────────────────────

final aiInsightsProvider =
    StateNotifierProvider<AIInsightsNotifier, AIInsightsState>((ref) {
  final settings = ref.watch(aiSettingsProvider);
  final notifier = AIInsightsNotifier(
    conversationRepo: ref.watch(aiConversationRepositoryProvider),
    initialSettings: settings,
    onHistoryChanged: () => ref.invalidate(aiConversationsProvider),
  );
  // Keep notifier settings in sync when aiSettingsProvider updates
  ref.listen<AISettings>(aiSettingsProvider, (_, next) {
    notifier.updateSettings(next);
  });
  return notifier;
});
