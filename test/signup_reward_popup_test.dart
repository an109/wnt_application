import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:wander_nova/injection_container.dart';
import 'package:wander_nova/views/home/presentation/festive/signup_reward_popup.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'preferred_currency': 'AED',
      'exchange_rates_cache': jsonEncode({'USD': 1, 'INR': 85, 'AED': 3.6725}),
    });
    if (sl.isRegistered<PreferencesManager>()) await sl.unregister<PreferencesManager>();
    sl.registerSingleton<PreferencesManager>(await PreferencesManager.create(await SharedPreferences.getInstance()));
  });

  testWidgets('shows the bonus in AED and the close button closes it', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 917 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    bool? result = true;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showDialog<bool>(
            context: context,
            builder: (_) => const SignupRewardPopup(amount: 500),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('\u20C321.6'), findsOneWidget); // ₹500 at 85 INR / 3.6725 AED
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(SignupRewardPopup), findsNothing);
    expect(result, isFalse);
  });
}
