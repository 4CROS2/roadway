import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/weather/domain/entity/sky_scene.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_sky.dart';

void main() {
  const SkyLayout layout = SkyLayout(fadeFrom: 80, fadeTo: 140, orbTop: 40);

  Widget sky(SkyScene scene, {bool still = false}) => MaterialApp(
    theme: ThemeData(
      extensions: const <ThemeExtension<dynamic>>[RoadwayPalette.light],
    ),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: SizedBox(
        height: 200,
        child: WeatherSky(
          scene: scene,
          layout: layout,
          child: const Center(child: Text('¿A dónde vamos?')),
        ),
      ),
    ),
  );

  testWidgets('shows its content over the sky, even without the shader', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      sky(const SkyScene(daylight: 0, cloudCover: 0.9, moonAge: 0.3, rain: 1)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('¿A dónde vamos?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stands still when animations are off', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      sky(
        const SkyScene(daylight: 1, cloudCover: 0.1, moonAge: 0),
        still: true,
      ),
    );
    // Nothing keeps scheduling frames.
    await tester.pumpAndSettle();
    expect(find.text('¿A dónde vamos?'), findsOneWidget);
  });
}
