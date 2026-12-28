import 'package:fitness_trainer/data/assets/static_data_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads exercises.seed.json and equipment.json cleanly', () async {
    final loader = StaticDataLoader();
    final exercises = await loader.loadExercises();
    final profiles = await loader.loadEquipmentProfiles();

    expect(exercises, isNotEmpty);
    expect(profiles, isNotEmpty);
    expect(profiles.any((p) => p.id == 'commercial-gym'), isTrue);
    expect(exercises.values.any((e) => e.exerciseFamily != null), isTrue);
    expect(exercises.values.any((e) => e.jointLoad.isNotEmpty), isTrue);
  });
}
