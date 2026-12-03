import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/tema/healthy_command_palette.dart';

void main() {
  test('la navegación rápida localiza destinos por intención', () {
    expect(HealthyCommandPalette.search('comparar').single.id, 'catalogo');
    expect(HealthyCommandPalette.search('racha').any(
      (command) => command.id == 'racha'), isTrue);
    expect(HealthyCommandPalette.search('habit coins').any(
      (command) => command.id == 'tienda'), isTrue);
    expect(HealthyCommandPalette.search('inexistente'), isEmpty);
    expect(HealthyCommandPalette.search(''), hasLength(8));
  });
}
