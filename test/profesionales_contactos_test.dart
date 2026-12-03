import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/perfil/profesionales_screen.dart';

void main() {
  test('rechaza teléfonos ficticios de profesionales de demostración', () {
    for (final profile in ProfesionalesScreen.demoProfiles) {
      expect(ProfesionalesScreen.realPhone(profile.phone), isFalse);
      expect(ProfesionalesScreen.realEmail(profile.email), isFalse);
    }
    expect(ProfesionalesScreen.realPhone('+52 55 1234 5678'), isTrue);
    expect(ProfesionalesScreen.realPhone('0000000000'), isFalse);
    expect(ProfesionalesScreen.realPhone('123'), isFalse);
  });

  test('el contacto externo exige correo con formato correcto', () {
    expect(ProfesionalesScreen.realEmail('consulta@clinica.mx'), isTrue);
    expect(ProfesionalesScreen.realEmail('nicol@example.com'), isFalse);
    expect(ProfesionalesScreen.realEmail('correo-no-valido'), isFalse);
  });
}
