import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/servicios/healthy_discovery_notice_policy.dart';

void main() {
  test('se reparten recomendaciones de distintas categorías durante el día', () {
    final plan = HealthyDiscoveryNoticePolicy.plan({});
    expect(plan.length, 21);
    expect(plan.where((n) => n.hour == 11).length, 7);
    expect(plan.where((n) => n.hour == 15).length, 7);
    expect(plan.where((n) => n.hour == 18).length, 7);
    expect(plan.map((e) => e.title).toSet().length, greaterThan(4));
  });
  test('los permisos de configuración y el descanso son respetados', () {
    final plan = HealthyDiscoveryNoticePolicy.plan({
      'recordatorioTienda': false,
      'recordatorioAsistente': false,
      'descansoSemanal': true,
    });
    expect(plan.any((n) => n.weekday == DateTime.sunday), isFalse);
    expect(plan.any((n) => n.setting == 'recordatorioTienda'), isFalse);
    expect(plan.any((n) => n.setting == 'recordatorioAsistente'), isFalse);
  });
}
