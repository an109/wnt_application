import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../UI_helper/currency_converter.dart';
import '../../../common_widgets/app_snackbar.dart';
import '../../../core/error/api_error.dart';
import '../../../core/error/data_state.dart';
import '../../../injection_container.dart';
import '../../AKAcceptFareChange/domain/entity/AKAcceptFareChange_entity.dart';
import '../../AKAcceptFareChange/domain/usecase/AKAcceptFareChange_usecase.dart';
import '../../AKGetSPricer/domain/entity/AKGetSPricer_entity.dart';
import '../../AKGetSPricer/domain/usecase/AKGetSPricer_usecase.dart';
import '../../AKSmartPricer/domain/entity/AKSmartPricer_entity.dart';
import '../../AKSmartPricer/domain/usecase/AKSmartPricer_usecase.dart';
import '../../flight_search/presentation/screen/booking_screen.dart';

/// "Book now" on a flight Trisha found.
///
/// The option's `book_url` is the website's review link. It carries the search
/// id (`tui`), the chosen fare (`fare`, the supplier's result index), the gross
/// fare in rupees and the passenger split. With those this does what the
/// flight details screen does on its own Book Now — SmartPricer then
/// GetSPricer, both committing — and opens the traveller details screen
/// ([FlightBookingScreen]) straight away, skipping the details screen.
///
/// Fares the app can't book this way (round trip, multi-city, a link without
/// a fare) open the website link instead.
Future<void> openTrishaFlightBooking(BuildContext context, Map<String, dynamic> option) async {
  final uri = Uri.tryParse('${option['book_url'] ?? ''}');
  if (uri == null) return;
  final q = uri.queryParameters;

  final searchTui = q['tui'] ?? '';
  final fareIndex = q['fare'] ?? '';
  final gross = double.tryParse(q['gross'] ?? q['amount'] ?? '') ?? 0;
  final oneWay = (q['trip'] ?? 'oneway').toLowerCase() == 'oneway';
  if (searchTui.isEmpty || fareIndex.isEmpty || gross <= 0 || !oneWay) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    return;
  }

  int count(String key, int fallback) => int.tryParse(q[key] ?? '') ?? fallback;
  final adults = count('adults', (option['travellers'] as num?)?.toInt() ?? 1);
  final children = count('children', 0);
  final infants = count('infants', 0);

  final navigator = Navigator.of(context);
  _showProgress(context);
  void closeProgress() {
    if (navigator.canPop()) navigator.pop();
  }

  // 1) SmartPricer (commit): reserves this fare and gives the pricing TUI.
  final sp = await sl<AkSmartPricerUseCase>().call(AkSmartPricerRequestEntity(
    searchTui: searchTui,
    tripType: 'ON',
    trips: [AkSmartPricerTripRequestEntity(index: fareIndex, amount: gross, orderId: 1)],
    preview: false,
    adults: adults > 0 ? adults : 1,
    children: children,
    infants: infants,
  ));
  if (sp is! DataSuccess<AkSmartPricerEntity> || sp.data == null) {
    closeProgress();
    if (context.mounted) _showFailure(context, sp.error);
    return;
  }
  final sessionId = sp.data!.sessionId;

  // 2) GetSPricer (commit): the final fare and its full breakdown.
  final gsp = await sl<AkGetSPricerUseCase>().call(AkGetSPricerRequestEntity(tui: sp.data!.tui, preview: false));
  closeProgress();
  if (!context.mounted) return;
  if (gsp is! DataSuccess<AkGetSPricerEntity> || gsp.data == null) {
    _showFailure(context, gsp.error);
    return;
  }
  final pricer = gsp.data!;
  final total = pricer.grossAmount > 0 ? pricer.grossAmount : gross;

  // 3) The airline moved the price: same confirmation as the details screen.
  if (pricer.fareChanged) {
    final accepted = await _confirmFareChange(context, total, sessionId);
    if (!accepted || !context.mounted) return;
  }

  final route = _routeFrom(
    pricer: pricer,
    option: option,
    searchTui: searchTui,
    fareIndex: fareIndex,
    sessionId: sessionId,
    total: total,
  );
  final totalPrice = '₹${total.toStringAsFixed(0)}';

  await navigator.push(MaterialPageRoute(
    builder: (_) => FlightBookingScreen(
      routes: [route],
      totalPrice: totalPrice,
      resultIndex: fareIndex,
      price: totalPrice,
      travellerCount: adults + children + infants,
      adultCount: adults > 0 ? adults : pricer.adultCount,
      childCount: children > 0 ? children : pricer.childCount,
      infantCount: infants > 0 ? infants : pricer.infantCount,
      isLoggedIn: false,
      fareType: 'ON',
    ),
  ));
}

/// The booking screen's flight summary, from GetSPricer's own segments when
/// it sent them (same as the details screen), else from Trisha's card.
FlightRouteSegment _routeFrom({
  required AkGetSPricerEntity pricer,
  required Map<String, dynamic> option,
  required String searchTui,
  required String fareIndex,
  required String sessionId,
  required double total,
}) {
  final journey = pricer.trips.isNotEmpty && pricer.trips.first.journey.isNotEmpty
      ? pricer.trips.first.journey.first
      : null;
  final segments = journey?.segments ?? const <AkGetSPricerSegmentEntity>[];

  if (journey != null && segments.isNotEmpty) {
    final first = segments.first.flight;
    final last = segments.last.flight;
    final code = first.mac.isNotEmpty ? first.mac : first.vac;
    return FlightRouteSegment(
      from: first.departureCode,
      to: last.arrivalCode,
      fromCity: _city(first.depAirportName),
      toCity: _city(last.arrAirportName),
      departureTime: _time(first.departureTime),
      arrivalTime: _time(last.arrivalTime),
      departureDate: _date(first.departureTime),
      duration: _duration(journey.duration, first.departureTime, last.arrivalTime),
      airline: _airline(first.airline, fallback: '${option['airline'] ?? ''}'),
      flightNo: '$code • ${first.flightNo}',
      price: '₹${total.toStringAsFixed(0)}',
      resultIndex: fareIndex,
      stops: journey.stops,
      viaAirports: [for (final s in segments.take(segments.length - 1)) s.flight.arrivalCode],
      isRefundable: segments.every((s) => s.flight.refundable.toUpperCase() == 'Y'),
      searchTui: searchTui,
      pricingTui: pricer.tui,
      sessionId: sessionId,
      amount: total,
      akFareData: pricer,
    );
  }

  return FlightRouteSegment(
    from: '${option['from'] ?? ''}',
    to: '${option['to'] ?? ''}',
    departureTime: '${option['departure_time'] ?? ''}',
    arrivalTime: '${option['arrival_time'] ?? ''}',
    departureDate: _date(pricer.onwardDate),
    duration: '${option['duration'] ?? ''}',
    airline: '${option['airline'] ?? ''}',
    flightNo: '${option['flight_no'] ?? ''}',
    price: '₹${total.toStringAsFixed(0)}',
    resultIndex: fareIndex,
    stops: (option['stops'] as num?)?.toInt(),
    isRefundable: option['refundable'] == true,
    searchTui: searchTui,
    pricingTui: pricer.tui,
    sessionId: sessionId,
    amount: total,
    akFareData: pricer,
  );
}

void _showProgress(BuildContext context) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                SizedBox(width: 16),
                Text('Confirming your fare…'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void _showFailure(BuildContext context, DioException? error) {
  final body = '${error?.response?.data ?? ''}'.toLowerCase();
  if (body.contains('1601') || body.contains('no record found') || body.contains('already used')) {
    AppSnackBar.error(
      context,
      'This fare is no longer available. Ask Thrisha to search again for the latest prices.',
    );
    return;
  }
  AppSnackBar.fromError(context, error, fallback: 'Could not confirm this fare. Please try again.');
}

Future<bool> _confirmFareChange(BuildContext context, double newAmount, String sessionId) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Fare Updated'),
      content: Text(
        'The price for this flight has changed to '
        '${CurrencyConverter.display(newAmount, fromCurrency: 'INR')}. '
        'Do you want to continue with the new fare?',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Accept & Continue')),
      ],
    ),
  );
  if (ok != true) return false;
  if (sessionId.isEmpty) return true;

  final result = await sl<AkAcceptFareChangeUseCase>().call(AkAcceptFareChangeRequestEntity(sessionId: sessionId));
  if (result is DataSuccess<AkAcceptFareChangeEntity> && result.data?.success == true) return true;
  // The session already moved past the fare change: the user has agreed to
  // the new price, so carry on (same as the details screen).
  final err = '${result.error?.response?.data ?? result.error?.message ?? ''}'.toLowerCase();
  if (err.contains('no fare change')) return true;
  if (context.mounted) {
    AppSnackBar.error(context, ApiError.message(result.error, fallback: 'Could not confirm the new fare. Please try again.'));
  }
  return false;
}

String _time(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('HH:mm').format(d);
}

String _date(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '' : DateFormat('dd MMM').format(d);
}

String _city(String name) {
  final last = name.split('|').last.trim();
  return last.isNotEmpty ? last : name.trim();
}

String _airline(String value, {required String fallback}) {
  final parts = value.split('|').map((p) => p.trim()).toList();
  if (parts.length > 1 && parts[1].isNotEmpty) return parts[1];
  final first = parts.firstWhere((p) => p.isNotEmpty, orElse: () => '');
  return first.isNotEmpty ? first : fallback;
}

String _duration(String raw, String dep, String arr) {
  final h = int.tryParse(RegExp(r'(\d+)h').firstMatch(raw)?.group(1) ?? '') ?? 0;
  final m = int.tryParse(RegExp(r'(\d+)m').firstMatch(raw)?.group(1) ?? '') ?? 0;
  if (h > 0 || m > 0) return [if (h > 0) '${h}h', if (m > 0) '${m}m'].join(' ');
  final a = DateTime.tryParse(dep), b = DateTime.tryParse(arr);
  if (a == null || b == null) return raw;
  final diff = b.difference(a);
  if (diff.inMinutes <= 0) return raw;
  final dh = diff.inHours, dm = diff.inMinutes % 60;
  return [if (dh > 0) '${dh}h', if (dm > 0) '${dm}m'].join(' ');
}
