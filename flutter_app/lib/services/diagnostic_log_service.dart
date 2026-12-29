import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'secure_secret_store.dart';

/// Local ring-buffer crash and diagnostic log (`#266`).
///
/// Stores up to [maxEntries] entries (capped at [maxBytes] on disk) in
/// `diagnostics.log` inside the app support directory. Never records personal
/// workout, meal, or bodyweight data.
class DiagnosticLogService {
  DiagnosticLogService._();

  static final DiagnosticLogService instance = DiagnosticLogService._();

  static const int maxEntries = 500;
  static const int maxBytes = 256 * 1024;
  static const String _fileName = 'diagnostics.log';

  File? _file;
  List<String> _entries = <String>[];
  Future<void> _pendingWrite = Future<void>.value();

  Future<void> init({Directory? overrideDir}) async {
    try {
      final dir = overrideDir ?? await getApplicationSupportDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _file = File('${dir.path}/$_fileName');
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        _entries = _parseEntries(raw);
        _trimInMemory();
      } else {
        _entries = <String>[];
      }
    } catch (_) {
      _entries = <String>[];
    }
  }

  /// Splits log text into timestamped entry blocks.
  List<String> _parseEntries(String raw) {
    final lines = raw.split('\n');
    final parsed = <String>[];
    final buf = StringBuffer();
    for (final line in lines) {
      if (line.startsWith('[') && line.contains('] [')) {
        if (buf.isNotEmpty) {
          parsed.add(buf.toString().trimRight());
          buf.clear();
        }
        buf.writeln(line);
      } else if (buf.isNotEmpty && line.isNotEmpty) {
        buf.writeln(line);
      }
    }
    if (buf.isNotEmpty) {
      parsed.add(buf.toString().trimRight());
    }
    return parsed;
  }

  void _trimInMemory() {
    if (_entries.length > maxEntries) {
      _entries = _entries.sublist(_entries.length - maxEntries);
    }
    var joined = _entries.join('\n');
    while (joined.length > maxBytes && _entries.length > 1) {
      _entries.removeAt(0);
      joined = _entries.join('\n');
    }
  }

  Future<void> _append(String level, String tag, String message, [StackTrace? stack]) {
    final ts = DateTime.now().toUtc().toIso8601String();
    final safeMessage = SecretRedactor.redact(message);
    final buf = StringBuffer('[$ts] [$level] [$tag] $safeMessage');
    if (stack != null) {
      final frames = stack
          .toString()
          .split('\n')
          .map((l) => SecretRedactor.redact(l.trimRight()))
          .where((l) => l.isNotEmpty)
          .take(8);
      for (final frame in frames) {
        buf.write('\n  $frame');
      }
    }
    _entries.add(buf.toString());
    _trimInMemory();
    return _enqueueFlush();
  }

  Future<void> _enqueueFlush() {
    final file = _file;
    if (file == null) return Future<void>.value();
    final snapshot = _entries.isEmpty ? '' : '${_entries.join('\n')}\n';
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await file.writeAsString(snapshot, flush: true);
      } catch (_) {
        // Logging must never crash the app.
      }
    });
    return _pendingWrite;
  }

  Future<void> recordError(String tag, Object error, [StackTrace? stack]) =>
      _append('ERROR', tag, error.toString(), stack);

  Future<void> recordInfo(String tag, String message) =>
      _append('INFO', tag, message);

  Future<List<String>> readEntries() async {
    await _pendingWrite;
    return List<String>.unmodifiable(_entries);
  }

  Future<String> exportText() async {
    await _pendingWrite;
    final header = StringBuffer()
      ..writeln('Fitness Trainer Diagnostic Log')
      ..writeln('Exported: ${DateTime.now().toUtc().toIso8601String()}')
      ..writeln('Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
      ..writeln('Dart: ${Platform.version}')
      ..writeln('Entries: ${_entries.length}')
      ..writeln('---');
    if (_entries.isNotEmpty) {
      header.writeln(_entries.join('\n'));
    }
    return header.toString();
  }

  Future<void> clear() async {
    _entries = <String>[];
    await _enqueueFlush();
  }
}
