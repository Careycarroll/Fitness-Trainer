import 'dart:io';

import 'package:fitness_trainer/data/assets/static_data_loader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    return File(key).readAsString();
  }
}

void main() {
  test('StaticDataLoader decodes exercises.seed.json and instructions.json via isolate path', () async {
    final loader = StaticDataLoader(bundle: _FileAssetBundle());
    final exercises = await loader.loadExercises();
    final instructions = await loader.loadInstructions();

    expect(exercises.length, 557);
    expect(instructions.length, 557);
    expect(instructions['overhead-squat']?.steps, isNotEmpty);
  });
}
