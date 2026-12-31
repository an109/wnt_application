import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';
import 'package:wander_nova/views/home/presentation/festive/santa_feature_tour.dart';

void main() {
  testWidgets('dark theme: Thrisha guides the tour and Next is white', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 917 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final target = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark, extensions: const [AppPalette.dark]),
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(children: [
            SizedBox(key: target, width: 100, height: 60),
            TextButton(
              onPressed: () => showSantaFeatureTour(context, [
                SantaTourStep(targetKey: target, title: 'Search', message: 'Find flights here'),
                SantaTourStep(targetKey: target, title: 'More', message: 'Second step'),
              ]),
              child: const Text('tour'),
            ),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('tour'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AiScanIcon), findsOneWidget);
    final next = find.text('Next');
    expect(next, findsOneWidget);
    final style = DefaultTextStyle.of(tester.element(next)).style;
    expect(style.color, Colors.white);
  });
}
