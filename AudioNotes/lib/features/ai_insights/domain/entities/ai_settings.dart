import 'package:equatable/equatable.dart';

enum AIProviderType { openai, anthropic, nvidia, mock }

class AISettings extends Equatable {
  const AISettings({
    this.providerType = AIProviderType.openai,
    this.model = 'gpt-4o-mini',
    this.isEnabled = false,
    this.historyEnabled = true,
    this.apiKeyOverride,
  });

  final AIProviderType providerType;
  final String model;
  final bool isEnabled;
  final bool historyEnabled;
  final String? apiKeyOverride;

  static const _keep = Object();

  AISettings copyWith({
    AIProviderType? providerType,
    String? model,
    bool? isEnabled,
    bool? historyEnabled,
    Object? apiKeyOverride = _keep,
  }) =>
      AISettings(
        providerType: providerType ?? this.providerType,
        model: model ?? this.model,
        isEnabled: isEnabled ?? this.isEnabled,
        historyEnabled: historyEnabled ?? this.historyEnabled,
        apiKeyOverride: apiKeyOverride == _keep
            ? this.apiKeyOverride
            : apiKeyOverride as String?,
      );

  @override
  List<Object?> get props =>
      [providerType, model, isEnabled, historyEnabled, apiKeyOverride];
}
