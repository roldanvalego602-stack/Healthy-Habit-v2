import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:healthy_habit/páginas/habitos/mental_habit_policy.dart';
import 'package:healthy_habit/páginas/mente/mental_progress_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  test('cada hábito mental utiliza un juego fijo', () {
    expect(MentalHabitPolicy.gameFor('ment_001'), 'sudoku');
    expect(MentalHabitPolicy.gameFor('ment_002'), 'sopa');
    expect(MentalHabitPolicy.isMental('hidr_001'), isFalse);
    expect(() => MentalHabitPolicy.gameFor('hidr_001'),
        throwsArgumentError);
  });

  test('solo una partida terminada habilita el registro local', () async {
    const id = MentalHabitPolicy.sudokuHabitId;
    expect(await MentalHabitPolicy.completedToday(id), isFalse);
    await const MentalProgressService().complete(
      DateTime.now(), 'sudoku');
    expect(await MentalHabitPolicy.completedToday(id), isTrue);
    expect(await MentalHabitPolicy.registeredToday('user', id), isFalse);
    await MentalHabitPolicy.markConfirmed('user', id);
    expect(await MentalHabitPolicy.registeredToday('user', id), isTrue);
    expect(await MentalHabitPolicy.registeredToday('other', id), isFalse);
  });
}
