import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/services/ai/ai_client.dart';
import 'package:fitness_trainer/services/ai/ai_context_builder.dart';
import 'package:fitness_trainer/services/ai/ai_models.dart';
import 'package:fitness_trainer/services/ai/byok_url_validator.dart';
import 'package:fitness_trainer/services/secure_secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ByokUrlValidator', () {
    test('allows HTTPS for cloud providers and rejects plain HTTP', () {
      expect(
        ByokUrlValidator.validateEndpoint(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
          provider: AiProviderKind.gemini,
        ).scheme,
        'https',
      );
      expect(
        () => ByokUrlValidator.validateEndpoint(
          'http://api.openai.com/v1/chat/completions',
          provider: AiProviderKind.openai,
        ),
        throwsA(isA<AiClientException>().having((e) => e.code, 'code', 'insecureUrl')),
      );
      expect(
        () => ByokUrlValidator.validateEndpoint(
          'http://api.anthropic.com/v1/messages',
          provider: AiProviderKind.anthropic,
        ),
        throwsA(isA<AiClientException>().having((e) => e.code, 'code', 'insecureUrl')),
      );
    });

    test('allows HTTP Ollama on loopback, .local, and RFC-1918 LAN only', () {
      for (final okUrl in [
        'http://localhost:11434/api/chat',
        'http://127.0.0.1:11434/api/chat',
        'http://10.0.2.2:11434/api/chat',
        'http://192.168.1.50:11434/api/chat',
        'http://10.20.30.40:11434/api/chat',
        'http://172.16.5.9:11434/api/chat',
        'http://mac-studio.local:11434/api/chat',
        'https://ollama.example.com/api/chat',
      ]) {
        expect(
          () => ByokUrlValidator.validateEndpoint(
            okUrl,
            provider: AiProviderKind.ollama,
          ),
          returnsNormally,
          reason: okUrl,
        );
      }

      for (final badUrl in [
        'http://ollama.example.com/api/chat',
        'http://8.8.8.8:11434/api/chat',
        'http://172.32.0.1:11434/api/chat',
        'ftp://localhost:11434/api/chat',
      ]) {
        expect(
          () => ByokUrlValidator.validateEndpoint(
            badUrl,
            provider: AiProviderKind.ollama,
          ),
          throwsA(isA<AiClientException>().having((e) => e.code, 'code', 'insecureUrl')),
          reason: badUrl,
        );
      }
    });
  });

  group('HttpByokAiClient (loopback server)', () {
    late HttpServer server;
    late String baseUrl;
    late Map<String, String> lastHeaders;
    late String lastPath;
    late Map<String, dynamic> lastBody;
    late int nextStatus;
    late Object nextResponseBody;

    setUp(() async {
      lastHeaders = {};
      lastPath = '';
      lastBody = {};
      nextStatus = 200;
      nextResponseBody = {};

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        lastPath = req.uri.path;
        lastHeaders = {};
        req.headers.forEach((name, values) {
          lastHeaders[name.toLowerCase()] = values.join(',');
        });
        final raw = await utf8.decoder.bind(req).join();
        lastBody = raw.isNotEmpty ? (jsonDecode(raw) as Map<String, dynamic>) : {};
        req.response.statusCode = nextStatus;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(nextResponseBody));
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('formats Gemini request using x-goog-api-key header and parses reply', () async {
      final store = InMemorySecretStore();
      await store.write(SecretKeys.geminiApiKey, 'AIzaSyFakeKeyValue1234567890');
      nextResponseBody = {
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'Hold RIR 2 on squats.'},
              ],
            },
          },
        ],
        'usageMetadata': {'promptTokenCount': 12, 'candidatesTokenCount': 6},
      };

      final client = HttpByokAiClient(
        secretStore: store,
        geminiBaseUrl: baseUrl,
        allowInsecureForTests: true,
      );
      final res = await client.complete(
        config: const ByokAiConfig(
          provider: AiProviderKind.gemini,
          model: 'gemini-2.5-flash',
        ),
        systemPrompt: 'Coach sys',
        messages: [
          AiChatMessage(role: 'user', content: 'How should I train?', timestamp: DateTime.now()),
        ],
        expectJson: true,
      );

      expect(lastPath, '/v1beta/models/gemini-2.5-flash:generateContent');
      expect(lastHeaders['x-goog-api-key'], 'AIzaSyFakeKeyValue1234567890');
      expect((lastBody['generationConfig'] as Map)['responseMimeType'], 'application/json');
      expect(res.text, 'Hold RIR 2 on squats.');
      expect(res.promptTokens, 12);
    });

    test('formats OpenAI, Anthropic, and Ollama requests and scrubs secrets on error', () async {
      final store = InMemorySecretStore();
      await store.write(SecretKeys.openAiApiKey, 'sk-testOpenAiSecretValue12345');
      await store.write(SecretKeys.anthropicApiKey, 'sk-ant-testAnthropicSecret12345');

      // OpenAI
      nextResponseBody = {
        'model': 'gpt-4o-mini',
        'choices': [
          {
            'message': {'content': 'OpenAI OK'},
          },
        ],
      };
      final oaClient = HttpByokAiClient(
        secretStore: store,
        openAiBaseUrl: baseUrl,
        allowInsecureForTests: true,
      );
      final oa = await oaClient.complete(
        config: const ByokAiConfig(provider: AiProviderKind.openai),
        systemPrompt: 'sys',
        messages: [AiChatMessage(role: 'user', content: 'hi', timestamp: DateTime.now())],
      );
      expect(lastPath, '/v1/chat/completions');
      expect(lastHeaders['authorization'], 'Bearer sk-testOpenAiSecretValue12345');
      expect(oa.text, 'OpenAI OK');

      // Anthropic
      nextResponseBody = {
        'model': 'claude-3-5-haiku-latest',
        'content': [
          {'type': 'text', 'text': 'Claude OK'},
        ],
      };
      final anClient = HttpByokAiClient(
        secretStore: store,
        anthropicBaseUrl: baseUrl,
        allowInsecureForTests: true,
      );
      final an = await anClient.complete(
        config: const ByokAiConfig(provider: AiProviderKind.anthropic),
        systemPrompt: 'sys',
        messages: [AiChatMessage(role: 'user', content: 'hi', timestamp: DateTime.now())],
      );
      expect(lastPath, '/v1/messages');
      expect(lastHeaders['x-api-key'], 'sk-ant-testAnthropicSecret12345');
      expect(lastHeaders['anthropic-version'], '2023-06-01');
      expect(an.text, 'Claude OK');

      // Ollama chat + tags
      nextResponseBody = {
        'model': 'llama3.1:8b',
        'message': {'content': 'Ollama OK'},
      };
      final olClient = HttpByokAiClient(secretStore: store);
      final ol = await olClient.complete(
        config: ByokAiConfig(
          provider: AiProviderKind.ollama,
          ollamaBaseUrl: baseUrl,
        ),
        systemPrompt: 'sys',
        messages: [AiChatMessage(role: 'user', content: 'hi', timestamp: DateTime.now())],
      );
      expect(lastPath, '/api/chat');
      expect(ol.text, 'Ollama OK');

      nextResponseBody = {
        'models': [
          {'name': 'llama3.1:8b'},
        ],
      };
      final ping = await olClient.testConnection(
        ByokAiConfig(provider: AiProviderKind.ollama, ollamaBaseUrl: baseUrl),
      );
      expect(lastPath, '/api/tags');
      expect(ping, contains('1 model(s) ready'));

      // Error scrubbing on 401
      nextStatus = 401;
      nextResponseBody = {
        'error': 'Invalid Bearer sk-testOpenAiSecretValue12345 and AIzaSyFakeKeyValue1234567890',
      };
      try {
        await oaClient.complete(
          config: const ByokAiConfig(provider: AiProviderKind.openai),
          systemPrompt: 'sys',
          messages: [AiChatMessage(role: 'user', content: 'hi', timestamp: DateTime.now())],
        );
        fail('Expected AiClientException');
      } on AiClientException catch (e) {
        expect(e.code, 'unauthorized');
        expect(e.message, isNot(contains('sk-testOpenAiSecretValue12345')));
        expect(e.message, isNot(contains('AIzaSyFakeKeyValue1234567890')));
        expect(e.message, contains('[REDACTED]'));
      }
    });
  });

  group('AiContextBuilder', () {
    test('respects privacy context toggles', () {
      const sessions = [
        AiSessionBrief(
          date: '2026-12-20',
          title: 'Upper A',
          completedSets: 14,
          topSets: ['Bench 185lb×5'],
        ),
      ];
      const nutrition = AiNutritionBrief(
        daysLogged: 5,
        avgCalories: 2300,
        avgProteinG: 175,
        targetCalories: 2400,
        targetProteinG: 180,
      );

      final restricted = AiContextBuilder.buildSystemContext(
        config: const ByokAiConfig(
          includeWorkoutsContext: false,
          includeNutritionContext: false,
          includeInjuriesContext: false,
        ),
        weightUnit: 'lb',
        activeGymName: 'Home Garage',
        avoidJoints: const {'shoulder'},
        recentSessions: sessions,
        nutrition: nutrition,
      );
      expect(restricted, isNot(contains('Upper A')));
      expect(restricted, isNot(contains('2300 kcal')));
      expect(restricted, isNot(contains('shoulder')));
      expect(restricted, isNot(contains('Home Garage')));

      final full = AiContextBuilder.buildSystemContext(
        config: const ByokAiConfig(),
        weightUnit: 'lb',
        activeGymName: 'Home Garage',
        availableEquipment: const ['barbell', 'rack'],
        avoidJoints: const {'shoulder'},
        recentSessions: sessions,
        nutrition: nutrition,
      );
      expect(full, contains('Upper A'));
      expect(full, contains('2300 kcal'));
      expect(full, contains('shoulder'));
      expect(full, contains('Home Garage'));
    });
  });
}
