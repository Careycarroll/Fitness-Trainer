import 'dart:io';

import 'package:fitness_trainer/services/diagnostic_log_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DiagnosticLogService enforces 500-entry ring buffer, persists, exports & clears', () async {
    final tempDir = await Directory.systemTemp.createTemp('ft_diag_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final log = DiagnosticLogService.instance;
    await log.init(overrideDir: tempDir);
    await log.clear();

    for (var i = 0; i < 550; i++) {
      await log.recordInfo('Test', 'entry $i');
    }
    final entries = await log.readEntries();
    expect(entries.length, DiagnosticLogService.maxEntries);
    expect(entries.first, contains('entry 50'));
    expect(entries.last, contains('entry 549'));

    // Re-init from disk preserves ring buffer entries.
    await log.init(overrideDir: tempDir);
    final reloaded = await log.readEntries();
    expect(reloaded.length, DiagnosticLogService.maxEntries);
    expect(reloaded.last, contains('entry 549'));

    final exported = await log.exportText();
    expect(exported, contains('Fitness Trainer Diagnostic Log'));
    expect(exported, contains('Platform:'));
    expect(exported, contains('Dart:'));
    expect(exported, contains('Entries: 500'));

    await log.clear();
    expect(await log.readEntries(), isEmpty);
  });
}
