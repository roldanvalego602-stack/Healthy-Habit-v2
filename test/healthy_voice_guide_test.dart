import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:healthy_habit/servicios/healthy_voice_guide.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la lectura está apagada por defecto y guarda su preferencia local',
      () async {
    SharedPreferences.setMockInitialValues({});
    final reader = HealthyVoiceGuide.instance;
    await reader.load();
    expect(reader.enabled.value, isFalse);

    await reader.setEnabled(true);
    expect(reader.enabled.value, isTrue);
    await reader.load();
    expect(reader.enabled.value, isTrue);

    await reader.setEnabled(false);
    expect(reader.enabled.value, isFalse);

    await reader.setEasyNavigation(true);
    expect(reader.easyNavigation.value, isTrue);
    await reader.load();
    expect(reader.easyNavigation.value, isTrue);
    await reader.setEasyNavigation(false);
    expect(reader.easyNavigation.value, isFalse);
    await reader.speak('No debe llamar al sintetizador estando apagado');
  });
}
