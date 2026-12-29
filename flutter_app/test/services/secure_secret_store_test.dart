import 'dart:io';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/services/diagnostic_log_service.dart';
import 'package:fitness_trainer/services/secure_secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('InMemorySecretStore supports full read/write/contains/delete lifecycle', () async {
    final store = InMemorySecretStore();
    expect(await store.containsKey(SecretKeys.geminiApiKey), isFalse);
    expect(await store.read(SecretKeys.geminiApiKey), isNull);

    await store.write(SecretKeys.geminiApiKey, 'AIzaSyFakeKey12345678901234567890');
    await store.write(SecretKeys.openAiApiKey, 'sk-fakeopenai12345678901234567890');
    expect(await store.containsKey(SecretKeys.geminiApiKey), isTrue);
    expect(
      await store.read(SecretKeys.geminiApiKey),
      'AIzaSyFakeKey12345678901234567890',
    );

    await store.delete(SecretKeys.geminiApiKey);
    expect(await store.containsKey(SecretKeys.geminiApiKey), isFalse);
    expect(await store.containsKey(SecretKeys.openAiApiKey), isTrue);

    await store.deleteAll();
    expect(await store.containsKey(SecretKeys.openAiApiKey), isFalse);
  });

  test('SecretRedactor scrubs API keys and auth headers without mangling normal text', () {
    const gemini = 'AIzaSyAbCdEfGhIjKlMnOpQrStUvWxYz12345';
    const openAi = 'sk-proj1234567890abcdefghijklmnop';
    const anthropic = 'sk-ant-api03-1234567890abcdefghij';
    const bearer = 'Bearer eyJhbGciOiJIUzI1NiJ9.payload.sig';

    expect(SecretRedactor.redact('Key=$gemini failed'), 'Key=[REDACTED] failed');
    expect(SecretRedactor.redact('OpenAI error: $openAi'), 'OpenAI error: [REDACTED]');
    expect(SecretRedactor.redact('Anthropic: $anthropic'), 'Anthropic: [REDACTED]');
    expect(SecretRedactor.redact('Header $bearer'), 'Header [REDACTED]');
    expect(
      SecretRedactor.redact('x-api-key: supersecretvalue'),
      '[REDACTED]',
    );

    const normal = 'Back Squat 3x5 @ 225 lb failed: timeout after 30s';
    expect(SecretRedactor.redact(normal), normal);
  });

  test('DiagnosticLogService redacts secrets before persisting or exporting', () async {
    final tempDir = await Directory.systemTemp.createTemp('ft_secret_log_test_');
    addTearDown(() async {
      await DiagnosticLogService.instance.clear();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    await DiagnosticLogService.instance.init(overrideDir: tempDir);
    await DiagnosticLogService.instance.clear();

    const leakedGemini = 'AIzaSySyntheticLeakTestKey000011112222';
    const leakedBearer = 'Bearer secret_jwt_token_99999';
    await DiagnosticLogService.instance.recordError(
      'HttpClient',
      'Request failed with $leakedGemini and $leakedBearer',
    );

    final exported = await DiagnosticLogService.instance.exportText();
    expect(exported, contains('[REDACTED]'));
    expect(exported, isNot(contains(leakedGemini)));
    expect(exported, isNot(contains('secret_jwt_token_99999')));
  });

  test('BackupPayload export strips rogue secret keys from user_settings', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    await repo.setSetting('app_preferences', '{"weightUnit":"lb"}');
    await repo.setSetting('byok_gemini_api_key', '"AIzaSyRogueKey12345678901234"');
    await repo.setSetting('custom_auth_token', '"tok_123"');
    await repo.setSetting('my_secret_note', '"shh"');
    await repo.setSetting('user_password', '"hunter2"');
    await repo.setSetting('openaiApiKey', '"sk-12345678901234567890"');

    final payload = await repo.exportSnapshot();
    expect(payload.settings.containsKey('app_preferences'), isTrue);
    expect(payload.settings.containsKey('byok_gemini_api_key'), isFalse);
    expect(payload.settings.containsKey('custom_auth_token'), isFalse);
    expect(payload.settings.containsKey('my_secret_note'), isFalse);
    expect(payload.settings.containsKey('user_password'), isFalse);
    expect(payload.settings.containsKey('openaiApiKey'), isFalse);
  });
}
