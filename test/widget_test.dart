import 'package:flutter_test/flutter_test.dart';

import 'package:wattway/app/app.dart';

void main() {
  testWidgets('WattWay muestra su pantalla inicial', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const WattWayApp());

    expect(find.text('WattWay'), findsOneWidget);
    expect(find.text('MOVILIDAD ELÉCTRICA EN ECUADOR'), findsOneWidget);
    expect(find.text('Planificar ruta'), findsOneWidget);
  });
}
