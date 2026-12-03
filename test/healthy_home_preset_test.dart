import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/home_section_preferences.dart';

void main() {
  test('los modos UFO solo seleccionan tarjetas conocidas', () {
    for (final mode in const ['simple', 'enfoque', 'explorar', 'normal']) {
      final selected = HomeSectionPreferences.preset(mode);
      expect(selected, isNotEmpty);
      expect(selected.every(HomeSectionPreferences.sections.containsKey), isTrue);
    }
    expect(HomeSectionPreferences.preset('simple'), contains('mission'));
    expect(HomeSectionPreferences.preset('simple'), isNot(contains('ranking')));
    expect(HomeSectionPreferences.preset('explorar').length,
      HomeSectionPreferences.sections.length);
    expect(HomeSectionPreferences.preset('normal'),
      HomeSectionPreferences.defaultVisible);
  });
}
