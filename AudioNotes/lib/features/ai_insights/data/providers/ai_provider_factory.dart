import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/ai_settings.dart';
import '../../domain/services/ai_provider.dart';
import 'anthropic_provider.dart';
import 'mock_provider.dart';
import 'openai_provider.dart';

class AIProviderFactory {
  static AIProvider create(AISettings settings) {
    final override = settings.apiKeyOverride;

    switch (settings.providerType) {
      case AIProviderType.openai:
        final key = (override != null && override.isNotEmpty)
            ? override
            : AppConstants.openAiApiKey;
        if (key.isEmpty) return const MockProvider();
        return OpenAIProvider(apiKey: key, model: settings.model);

      case AIProviderType.anthropic:
        final key = (override != null && override.isNotEmpty)
            ? override
            : AppConstants.anthropicApiKey;
        if (key.isEmpty) return const MockProvider();
        return AnthropicProvider(apiKey: key, model: settings.model);

      case AIProviderType.mock:
        return const MockProvider();
    }
  }
}
