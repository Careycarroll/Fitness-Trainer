import '../secure_secret_store.dart';

/// Optional BYOK AI provider choices (`#278`).
enum AiProviderKind {
  none,
  gemini,
  openai,
  anthropic,
  ollama;

  String get id => name;

  String get label => switch (this) {
        AiProviderKind.none => 'Off',
        AiProviderKind.gemini => 'Gemini',
        AiProviderKind.openai => 'OpenAI',
        AiProviderKind.anthropic => 'Anthropic',
        AiProviderKind.ollama => 'Local Ollama',
      };

  String get defaultModel => switch (this) {
        AiProviderKind.none => '',
        AiProviderKind.gemini => 'gemini-2.5-flash',
        AiProviderKind.openai => 'gpt-4o-mini',
        AiProviderKind.anthropic => 'claude-3-5-haiku-latest',
        AiProviderKind.ollama => 'llama3.1:8b',
      };

  List<String> get presetModels => switch (this) {
        AiProviderKind.none => const [],
        AiProviderKind.gemini => const [
            'gemini-2.5-flash',
            'gemini-2.5-pro',
            'gemini-2.0-flash',
          ],
        AiProviderKind.openai => const [
            'gpt-4o-mini',
            'gpt-4.1-mini',
            'gpt-4o',
          ],
        AiProviderKind.anthropic => const [
            'claude-3-5-haiku-latest',
            'claude-sonnet-4-20250514',
          ],
        AiProviderKind.ollama => const [
            'llama3.1:8b',
            'qwen2.5:7b',
            'mistral:7b',
          ],
      };

  String? get secretKey => switch (this) {
        AiProviderKind.none => null,
        AiProviderKind.gemini => SecretKeys.geminiApiKey,
        AiProviderKind.openai => SecretKeys.openAiApiKey,
        AiProviderKind.anthropic => SecretKeys.anthropicApiKey,
        AiProviderKind.ollama => SecretKeys.ollamaAuthToken,
      };

  bool get requiresApiKey =>
      this == AiProviderKind.gemini ||
      this == AiProviderKind.openai ||
      this == AiProviderKind.anthropic;

  static AiProviderKind fromId(String? raw) {
    for (final v in AiProviderKind.values) {
      if (v.name == raw) return v;
    }
    return AiProviderKind.none;
  }
}

/// Non-secret BYOK AI configuration persisted under `user_settings['byok_ai_config']`.
class ByokAiConfig {
  final AiProviderKind provider;
  final String model;
  final String ollamaBaseUrl;
  final bool includeWorkoutsContext;
  final bool includeNutritionContext;
  final bool includeInjuriesContext;
  final double temperature;

  const ByokAiConfig({
    this.provider = AiProviderKind.none,
    this.model = '',
    this.ollamaBaseUrl = 'http://localhost:11434',
    this.includeWorkoutsContext = true,
    this.includeNutritionContext = true,
    this.includeInjuriesContext = true,
    this.temperature = 0.4,
  });

  String get effectiveModel =>
      model.trim().isNotEmpty ? model.trim() : provider.defaultModel;

  ByokAiConfig copyWith({
    AiProviderKind? provider,
    String? model,
    String? ollamaBaseUrl,
    bool? includeWorkoutsContext,
    bool? includeNutritionContext,
    bool? includeInjuriesContext,
    double? temperature,
  }) =>
      ByokAiConfig(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        ollamaBaseUrl: ollamaBaseUrl ?? this.ollamaBaseUrl,
        includeWorkoutsContext:
            includeWorkoutsContext ?? this.includeWorkoutsContext,
        includeNutritionContext:
            includeNutritionContext ?? this.includeNutritionContext,
        includeInjuriesContext:
            includeInjuriesContext ?? this.includeInjuriesContext,
        temperature: temperature ?? this.temperature,
      );

  Map<String, dynamic> toJson() => {
        'provider': provider.id,
        'model': model,
        'ollamaBaseUrl': ollamaBaseUrl,
        'includeWorkoutsContext': includeWorkoutsContext,
        'includeNutritionContext': includeNutritionContext,
        'includeInjuriesContext': includeInjuriesContext,
        'temperature': temperature,
      };

  factory ByokAiConfig.fromJson(Map<String, dynamic> j) => ByokAiConfig(
        provider: AiProviderKind.fromId(j['provider'] as String?),
        model: (j['model'] as String?) ?? '',
        ollamaBaseUrl:
            (j['ollamaBaseUrl'] as String?) ?? 'http://localhost:11434',
        includeWorkoutsContext:
            (j['includeWorkoutsContext'] as bool?) ?? true,
        includeNutritionContext:
            (j['includeNutritionContext'] as bool?) ?? true,
        includeInjuriesContext:
            (j['includeInjuriesContext'] as bool?) ?? true,
        temperature:
            ((j['temperature'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.5),
      );
}

class AiChatMessage {
  final String role; // 'user' | 'assistant' | 'system'
  final String content;
  final DateTime timestamp;

  const AiChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
  });
}

class AiCompletionResult {
  final String text;
  final int? promptTokens;
  final int? completionTokens;
  final String model;

  const AiCompletionResult({
    required this.text,
    this.promptTokens,
    this.completionTokens,
    required this.model,
  });
}

/// Typed AI client error whose message is always scrubbed by [SecretRedactor].
class AiClientException implements Exception {
  AiClientException({
    required this.code,
    required String message,
  }) : message = SecretRedactor.redact(message);

  final String code;
  final String message;

  @override
  String toString() => 'AiClientException($code): $message';
}
