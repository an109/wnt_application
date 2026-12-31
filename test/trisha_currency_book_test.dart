import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:wander_nova/injection_container.dart';
import 'package:wander_nova/core/error/data_state.dart';
import 'package:wander_nova/views/AKSmartPricer/domain/entity/AKSmartPricer_entity.dart';
import 'package:wander_nova/views/AKSmartPricer/domain/usecase/AKSmartPricer_usecase.dart';
import 'package:wander_nova/views/AKSmartPricer/domain/repository/AKSmartPricer_repository.dart';
import 'package:wander_nova/views/TrishaAI/data/model/trisha_models.dart';
import 'package:wander_nova/views/TrishaAI/presentation/trisha_flight_booking.dart';
import 'package:wander_nova/views/TrishaAI/presentation/widgets/trisha_cards.dart';

/// The UAE reply from a real chat: fare in dirhams, with the website's book link.
const _uaeOption = {
  'option_number': 4, 'leg': 'onward', 'airline': 'Air India', 'flight_no': '917',
  'from': 'DEL', 'to': 'DXB', 'departure_time': '09:50', 'arrival_time': '12:45',
  'duration': '4h 25m', 'stops': 0, 'fare_total': 1553, 'travellers': 1, 'refundable': false,
  'highlights': ['Non-stop'], 'fare_name': 'AKB-SPCL',
  'book_url': 'https://thewandernova.com/ae/flights/review?trip=oneway&from=DEL&to=DXB'
      '&depart=2027-01-01&adults=1&children=0&infants=0&cabin=economy'
      '&tui=827d1a2a%7Cabb5a346%7C20261230155005&fare=JCL%7C15&amount=39530&gross=39530',
};

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> setCurrency(String currency) async {
    SharedPreferences.setMockInitialValues({
      'preferred_currency': currency,
      'exchange_rates_cache': jsonEncode({'USD': 1, 'INR': 85, 'AED': 3.6725}),
    });
    if (sl.isRegistered<PreferencesManager>()) await sl.unregister<PreferencesManager>();
    sl.registerSingleton<PreferencesManager>(await PreferencesManager.create(await SharedPreferences.getInstance()));
  }

  Future<Map<String, dynamic>?> pumpCard(WidgetTester tester, Map<String, dynamic> data) async {
    Map<String, dynamic>? booked;
    final handler = TrishaCardHandler(
      action: (type, {data, label}) {},
      addTraveller: () {},
      openProfile: ({thenAction}) {},
      pay: (_) {},
      openFlights: () {},
      bookFlight: (o) => booked = o,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TrishaCardView(card: TrishaCard(type: 'flight_option', data: data), active: true, handler: handler),
        ),
      ),
    ));
    await tester.pump();
    if (find.text('Book now').evaluate().isNotEmpty) {
      await tester.tap(find.text('Book now'));
    }
    return booked;
  }

  tearDown(() => Urls.setCountry('IN'));

  testWidgets('UAE fare is read as dirhams and shown as dirhams', (tester) async {
    await setCurrency('AED');
    Urls.setCountry('AE');
    final booked = await pumpCard(tester, _uaeOption);
    expect(find.text('\u20C31,553'), findsOneWidget);
    // google_fonts drops the theme's fallback; the sign needs the bundled font.
    final price = tester.widget<Text>(find.text('\u20C31,553'));
    expect(price.style?.fontFamilyFallback, contains('Dirham'));
    expect(booked?['book_url'], contains('tui='));
  });

  testWidgets('India fare is read as rupees', (tester) async {
    await setCurrency('INR');
    Urls.setCountry('IN');
    await pumpCard(tester, {..._uaeOption, 'fare_total': 39530}..remove('book_url'));
    expect(find.text('₹39,530'), findsOneWidget);
    expect(find.text('Book now'), findsNothing);
    expect(find.text('Select ›'), findsOneWidget);
  });

  testWidgets('Book now prices the fare from the link, and an expired fare says so', (tester) async {
    await setCurrency('AED');
    AkSmartPricerRequestEntity? sent;
    if (sl.isRegistered<AkSmartPricerUseCase>()) await sl.unregister<AkSmartPricerUseCase>();
    sl.registerSingleton<AkSmartPricerUseCase>(_FakeSmartPricer((r) => sent = r));
    addTearDown(() => sl.unregister<AkSmartPricerUseCase>());

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => openTrishaFlightBooking(context, Map<String, dynamic>.from(_uaeOption)),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(sent?.searchTui, '827d1a2a|abb5a346|20261230155005');
    expect(sent?.trips.single.index, 'JCL|15');
    expect(sent?.trips.single.amount, 39530);
    expect(sent?.preview, isFalse);
    expect(find.text('Confirming your fare…'), findsNothing);
    expect(find.textContaining('no longer available'), findsOneWidget);
  });
}

/// Answers SmartPricer with Akbar's "No Record found" (an expired search).
class _FakeSmartPricer extends AkSmartPricerUseCase {
  _FakeSmartPricer(this.onCall) : super(_NoRepo());
  final void Function(AkSmartPricerRequestEntity) onCall;

  @override
  Future<DataState<AkSmartPricerEntity>> call(AkSmartPricerRequestEntity request) async {
    onCall(request);
    final ro = RequestOptions(path: '/SmartPricer');
    return DataFailed(DioException.badResponse(
      statusCode: 400,
      requestOptions: ro,
      response: Response(requestOptions: ro, statusCode: 400, data: {'error': '1601 No Record found'}),
    ));
  }
}

class _NoRepo implements AkSmartPricerRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
