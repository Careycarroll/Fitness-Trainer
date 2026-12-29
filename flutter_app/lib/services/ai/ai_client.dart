import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../secure_secret_store.dart';
import 'ai_models.dart';
import 'byok_url_validator.dart';

/// Injectable BYOK AI client abstraction so tests stay 100% offline (`#278`).
abstract class AiClient {
  Future<AiCompletionResult> complete({
    required ByokAiConfig config,
    required String systemPrompt,
    required List<AiChatMessage> messages,
    bool expectJson = false,
    Duration timeout = const Duration(seconds: 30),
  });

  Future<String> testConnection(ByokAiConfig config);
}

/// Zero-dependency `dart:io` [HttpClient] implementation for Gemini, OpenAI,
/// Anthropic, and local/LAN Ollama endpoints.
class HttpByokAiClient implements AiClient {
  HttpByokAiClient({
    required SecureSecretStore secretStore,
    HttpClient Function()? clientFactory,
    this.geminiBaseUrl = 'https://generativelanguage.googleapis.com',
    this.openAiBaseUrl = 'https://api.openai.com',
    this.anthropicBaseUrl = 'https://api.anthropic.com',
    this.allowInsecureForTests = false,
  })  : _secretStore = secretStore,
        _clientFactory = clientFactory ?? HttpClient.new;

  final SecureSecretStore _secretStore;
  final HttpClient Function() _clientFactory;
  final String geminiBaseUrl;
  final String openAiBaseUrl;
  final String anthropicBaseUrl;
  final bool allowInsecureForTests;

  @override
  Future<AiCompletionResult> complete({
    required ByokAiConfig config,
    required String systemPrompt,
    required List<AiChatMessage> messages,
    bool expectJson = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (config.provider == AiProviderKind.none) {
      throw AiClientException(
        code: 'unconfigured',
        message: 'No AI provider is selected in Settings.',
      );
    }

    final secretKey = config.provider.secretKey;
    final apiKey = secretKey != null ? (await _secretStore.read(secretKey))?.trim() : null;
    if (config.provider.requiresApiKey && (apiKey == null || apiKey.isEmpty)) {
      throw AiClientException(
        code: 'unconfigured',
        message: 'Missing ${config.provider.label} API key in OS Keychain.',
      );
    }

    final model = config.effectiveModel;
    final encodedModel = Uri.encodeComponent(model);
    late final Uri uri;
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    late final Map<String, dynamic> body;

    switch (config.provider) {
      case AiProviderKind.none:
        throw AiClientException(code: 'unconfigured', message: 'AI is disabled.');

      case AiProviderKind.gemini:
        uri = ByokUrlValidator.validateEndpoint(
          '${ByokUrlValidator.normalizeBaseUrl(geminiBaseUrl)}/v1beta/models/$encodedModel:generateContent',
          provider: AiProviderKind.gemini,
          allowInsecureForTests: allowInsecureForTests,
        );
        headers['x-goog-api-key'] = apiKey!;
        body = <String, dynamic>{
          if (systemPrompt.trim().isNotEmpty)
            'system_instruction': {
              'parts': [
                {'text': systemPrompt},
              ],
            },
          'contents': [
            for (final m in messages.where((m) => m.role != 'system'))
              {
                'role': m.role == 'assistant' ? 'model' : 'user',
                'parts': [
                  {'text': m.content},
                ],
              },
          ],
          'generationConfig': {
            'temperature': config.temperature,
            if (expectJson) 'responseMimeType': 'application/json',
          },
        };

      case AiProviderKind.openai:
        uri = ByokUrlValidator.validateEndpoint(
          '${ByokUrlValidator.normalizeBaseUrl(openAiBaseUrl)}/v1/chat/completions',
          provider: AiProviderKind.openai,
          allowInsecureForTests: allowInsecureForTests,
        );
        headers['Authorization'] = 'Bearer $apiKey';
        body = <String, dynamic>{
          'model': model,
          'temperature': config.temperature,
          if (expectJson) 'response_format': {'type': 'json_object'},
          'messages': [
            if (systemPrompt.trim().isNotEmpty)
              {'role': 'system', 'content': systemPrompt},
            for (final m in messages.where((m) => m.role != 'system'))
              {'role': m.role, 'content': m.content},
          ],
        };

      case AiProviderKind.anthropic:
        uri = ByokUrlValidator.validateEndpoint(
          '${ByokUrlValidator.normalizeBaseUrl(anthropicBaseUrl)}/v1/messages',
          provider: AiProviderKind.anthropic,
          allowInsecureForTests: allowInsecureForTests,
        );
        headers['x-api-key'] = apiKey!;
        headers['anthropic-version'] = '2023-06-01';
        body = <String, dynamic>{
          'model': model,
          'max_tokens': 1024,
          'temperature': config.temperature,
          if (systemPrompt.trim().isNotEmpty) 'system': systemPrompt,
          'messages': [
            for (final m in messages.where((m) => m.role != 'system'))
              {
                'role': m.role == 'assistant' ? 'assistant' : 'user',
                'content': m.content,
              },
          ],
        };

      case AiProviderKind.ollama:
        final base = ByokUrlValidator.normalizeBaseUrl(config.ollamaBaseUrl);
        uri = ByokUrlValidator.validateEndpoint(
          '$base/api/chat',
          provider: AiProviderKind.ollama,
          allowInsecureForTests: allowInsecureForTests,
        );
        if (apiKey != null && apiKey.isNotEmpty) {
          headers['Authorization'] = 'Bearer $apiKey';
        }
        body = <String, dynamic>{
          'model': model,
          'stream': false,
          if (expectJson) 'format': 'json',
          'options': {'temperature': config.temperature},
          'messages': [
            if (systemPrompt.trim().isNotEmpty)
              {'role': 'system', 'content': systemPrompt},
            for (final m in messages.where((m) => m.role != 'system'))
              {'role': m.role, 'content': m.content},
          ],
        };
    }

    final response = await _sendJsonRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: body,
      timeout: timeout,
    );
    return _parseCompletion(config.provider, model, response);
  }

  @override
  Future<String> testConnection(ByokAiConfig config) async {
    final sw = Stopwatch()..start();
    if (config.provider == AiProviderKind.none) {
      throw AiClientException(
        code: 'unconfigured',
        message: 'Select a provider before testing connection.',
      );
    }

    if (config.provider == AiProviderKind.ollama) {
      final base = ByokUrlValidator.normalizeBaseUrl(config.ollamaBaseUrl);
      final uri = ByokUrlValidator.validateEndpoint(
        '$base/api/tags',
        provider: AiProviderKind.ollama,
        allowInsecureForTests: allowInsecureForTests,
      );
      final token = (await _secretStore.read(SecretKeys.ollamaAuthToken))?.trim();
      final headers = <String, String>{
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };
      final data = await _sendJsonRequest(
        method: 'GET',
        uri: uri,
        headers: headers,
        timeout: const Duration(seconds: 10),
      );
      sw.stop();
      final models = (data['models'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((m) => m['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();
      final modelNote = models.isEmpty
          ? 'no models pulled yet'
          : '${models.length} model(s) ready';
      return 'Connected to Ollama in ${sw.elapsedMilliseconds}ms ($modelNote).';
    }

    final result = await complete(
      config: config,
      systemPrompt: 'Reply with OK only.',
      messages: [
        AiChatMessage(
          role: 'user',
          content: 'ping',
          timestamp: DateTime.now().toUtc(),
        ),
      ],
      timeout: const Duration(seconds: 15),
    );
    sw.stop();
    final preview = result.text.trim();
    return 'Connected to ${config.provider.label} (${result.model}) in ${sw.elapsedMilliseconds}ms'
        '${preview.isNotEmpty ? ' · "$preview"' : ''}.';
  }

  Future<Map<String, dynamic>> _sendJsonRequest({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    Map<String, dynamic>? body,
    required Duration timeout,
  }) async {
    final client = _clientFactory();
    client.connectionTimeout = timeout;
    try {
      final request = await (method == 'GET' ? client.getUrl(uri) : client.postUrl(uri))
          .timeout(timeout);
      headers.forEach((k, v) => request.headers.set(k, v));
      if (body != null) {
        final payload = utf8.encode(jsonEncode(body));
        request.contentLength = payload.length;
        request.add(payload);
      }
      final response = await request.close().timeout(timeout);
      final rawBody = await utf8.decoder.bind(response).join().timeout(timeout);
      final status = response.statusCode;
      if (status < 200 || status >= 300) {
        final safeBody = rawBody.length > 260 ? rawBody.substring(0, 260) : rawBody;
        if (status == 401 || status == 403) {
          throw AiClientException(
            code: 'unauthorized',
            message: 'Authentication failed (HTTP $status): $safeBody',
          );
        }
        if (status == 429) {
          throw AiClientException(
            code: 'rateLimited',
            message: 'Rate limit exceeded (HTTP 429): $safeBody',
          );
        }
        throw AiClientException(
          code: 'network',
          message: 'Provider returned HTTP $status: $safeBody',
        );
      }
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) {
        throw AiClientException(
          code: 'invalidResponse',
          message: 'Expected a JSON object from AI provider.',
        );
      }
      return decoded;
    } on AiClientException {
      rethrow;
    } on TimeoutException {
      throw AiClientException(
        code: 'timeout',
        message: 'AI request timed out after ${timeout.inSeconds}s.',
      );
    } on SocketException catch (e) {
      throw AiClientException(
        code: 'network',
        message: 'Network error contacting AI endpoint: ${e.message}',
      );
    } on FormatException catch (e) {
      throw AiClientException(
        code: 'invalidResponse',
        message: 'Could not parse AI JSON response: ${e.message}',
      );
    } catch (e) {
      throw AiClientException(
        code: 'network',
        message: 'Unexpected AI request error: $e',
      );
    } finally {
      client.close(force: false);
    }
  }

  AiCompletionResult _parseCompletion(
    AiProviderKind provider,
    String requestedModel,
    Map<String, dynamic> data,
  ) {
    switch (provider) {
      case AiProviderKind.none:
        throw AiClientException(code: 'unconfigured', message: 'AI is disabled.');

      case AiProviderKind.gemini:
        final candidates = data['candidates'] as List<dynamic>? ?? const [];
        final first = candidates.isNotEmpty && candidates.first is Map
            ? candidates.first as Map
            : null;
        final content = first?['content'] as Map?;
        final parts = content?['parts'] as List<dynamic>? ?? const [];
        final text = parts
            .whereType<Map>()
            .map((p) => p['text']?.toString() ?? '')
            .join();
        final usage = data['usageMetadata'] as Map?;
        if (text.isEmpty) {
          throw AiClientException(
            code: 'invalidResponse',
            message: 'Gemini returned an empty response.',
          );
        }
        return AiCompletionResult(
          text: text,
          promptTokens: (usage?['promptTokenCount'] as num?)?.toInt(),
          completionTokens: (usage?['candidatesTokenCount'] as num?)?.toInt(),
          model: requestedModel,
        );

      case AiProviderKind.openai:
        final choices = data['choices'] as List<dynamic>? ?? const [];
        final first = choices.isNotEmpty && choices.first is Map
            ? choices.first as Map
            : null;
        final message = first?['message'] as Map?;
        final text = message?['content']?.toString() ?? '';
        final usage = data['usage'] as Map?;
        if (text.isEmpty) {
          throw AiClientException(
            code: 'invalidResponse',
            message: 'OpenAI returned an empty response.',
          );
        }
        return AiCompletionResult(
          text: text,
          promptTokens: (usage?['prompt_tokens'] as num?)?.toInt(),
          completionTokens: (usage?['completion_tokens'] as num?)?.toInt(),
          model: (data['model'] as String?) ?? requestedModel,
        );

      case AiProviderKind.anthropic:
        final content = data['content'] as List<dynamic>? ?? const [];
        final text = content
            .whereType<Map>()
            .where((block) => block['type'] == 'text')
            .map((block) => block['text']?.toString() ?? '')
            .join();
        final usage = data['usage'] as Map?;
        if (text.isEmpty) {
          throw AiClientException(
            code: 'invalidResponse',
            message: 'Anthropic returned an empty response.',
          );
        }
        return AiCompletionResult(
          text: text,
          promptTokens: (usage?['input_tokens'] as num?)?.toInt(),
          completionTokens: (usage?['output_tokens'] as num?)?.toInt(),
          model: (data['model'] as String?) ?? requestedModel,
        );

      case AiProviderKind.ollama:
        final message = data['message'] as Map?;
        final text = message?['content']?.toString() ?? '';
        if (text.isEmpty) {
          throw AiClientException(
            code: 'invalidResponse',
            message: 'Ollama returned an empty response.',
          );
        }
        return AiCompletionResult(
          text: text,
          promptTokens: (data['prompt_eval_count'] as num?)?.toInt(),
          completionTokens: (data['eval_count'] as num?)?.toInt(),
          model: (data['model'] as String?) ?? requestedModel,
        );
    }
  }
}
