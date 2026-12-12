import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:elite_track/widgets/elite_logo.dart';

void main() {
  testWidgets('El logo se forma por etapas', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1250, 260));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: eliteLogoNavy,
        child: Row(children: [
          for (final p in [0.15, 0.4, 0.6, 0.8, 1.0])
            SizedBox.square(
              dimension: 250,
              child: CustomPaint(painter: EliteLogoPainter(progress: p)),
            ),
        ]),
      ),
    ));
    await expectLater(find.byType(Row), matchesGoldenFile('goldens/elite_logo_etapas.png'));
  });
}
