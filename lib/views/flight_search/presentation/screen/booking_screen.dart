import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import 'package:wander_nova/UI_helper/currency_converter.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/newUIWidgets/fare_breakup_sheet.dart';
import 'package:wander_nova/views/flight_search/presentation/screen/traveller_info_card.dart';

import '../../../../common_widgets/airline_logo.dart';
import '../../../../core/resources/app_colours.dart';
import '../../../../core/constants/urls.dart';
import '../../../../core/utils/storage/shared_preference.dart';
import '../../../../injection_container.dart' as di;
import '../../../AKInsurance/presentation/screens/ins_home_screen.dart';
import '../../../MainApi/domain/entities/general_setting_entity.dart';
import 'package:wander_nova/core/services/bank_offer_service.dart';
import 'package:wander_nova/core/services/promo_validation_service.dart';
import '../../../MainApi/presentation/bloc/general_setting_bloc.dart';
import '../../../MainApi/presentation/bloc/general_settings_event.dart';
import '../../../MainApi/presentation/bloc/general_settings_state.dart';
import '../../../fare_quote/domain/entities/fare_quote_entity.dart';
import '../../../login/presentation/screen/login.dart';
import '../../../AKGetSPricer/domain/entity/AKGetSPricer_entity.dart';
import '../../../AKTravelCheckList/domain/entity/AKTravelCheckList_entity.dart';
import '../../../AKTravelCheckList/presentation/bloc/AKTravelCheckList_bloc.dart';
import '../../../AKTravelCheckList/presentation/bloc/AKTravelCheckList_event.dart';
import '../../../AKTravelCheckList/presentation/bloc/AKTravelCheckList_state.dart';
import '../../../AKCreateItinerary/data/model/AKCreateItinerary_model.dart';
import '../../../AKCreateItinerary/domain/entity/AKCreateItinerary_entity.dart';
import '../../../AKCreateItinerary/presentation/bloc/AKCreateItinerary_bloc.dart';
import '../../../AKCreateItinerary/presentation/bloc/AKCreateItinerary_event.dart';
import '../../../AKCreateItinerary/presentation/bloc/AKCreateItinerary_state.dart';
import '../../../flight_payment/presentation/screen/ak_trip_review_screen.dart';
import 'seat_addons_screen.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
class FlightRouteSegment {
  final String from;
  final String to;
  final String? fromCity;
  final String? toCity;
  final String departureTime;
  final String arrivalTime;
  final String duration;
  final String airline;
  final String flightNo;
  final String? traceId;
  final String? resultIndex;
  final String price;

  final String? fareQuoteResultIndex;
  final bool? isRefundable;
  final bool? isHoldAllowed;
  final String? resultFareType;
  final FareQuoteData? fareQuoteData;

  final String? departureDate;
  final String? flightType;

  // Number of stops (0 = direct) and the IATA codes of the connecting
  // airports in between, derived from the journey's segment list. Null when
  // unknown (e.g. not yet populated by an older call site).
  final int? stops;
  final List<String>? viaAirports;

  // Akbar chain state, threaded from detail_popup.dart's
  // FlightInfo -> SmartPricer -> GetSPricer sequence.
  final String? searchTui; // original ExpressSearch/GetExpSearch tui
  final String? pricingTui; // GetSPricer's returned TUI (GetTravelCheckList needs this)
  final String? sessionId; // SmartPricer's session_id — used by every step from here on
  final double? amount; // the chosen result's fare amount (FareRule's trips[].amount)
  final AkGetSPricerEntity? akFareData; // GetSPricer's full response, for the fare breakdown

  /// 0-based index into akFareData.trips — 0 for the first leg, 1 for the
  /// second, etc. Used by _flightOf() so each multi-city card reads the
  /// correct trip from the shared GetSPricer response.
  final int legIndex;

  FlightRouteSegment({
    required this.from,
    required this.to,
    required this.departureTime,
    required this.arrivalTime,
    required this.duration,
    required this.airline,
    required this.flightNo,
    this.traceId,
    this.resultIndex,
    required this.price,
    this.fareQuoteResultIndex,
    this.isRefundable,
    this.isHoldAllowed,
    this.resultFareType,
    this.fareQuoteData,
    this.departureDate,    // NEW
    this.flightType,
    this.stops,
    this.viaAirports,
    this.searchTui,
    this.pricingTui,
    this.sessionId,
    this.amount,
    this.akFareData,
    this.fromCity,
    this.toCity,
    this.legIndex = 0,
  });

  factory FlightRouteSegment.fromFareQuoteEntity({
    required FlightRouteSegment original,
    required FareQuoteEntity entity,
  }) {
    final results = entity.response?.results;
    final fare = results?.fare;

    return FlightRouteSegment(
      from: original.from,
      to: original.to,
      fromCity: original.fromCity,
      toCity: original.toCity,
      departureTime: original.departureTime,
      arrivalTime: original.arrivalTime,
      duration: original.duration,
      airline: original.airline,
      flightNo: original.flightNo,
      traceId: original.traceId,
      resultIndex: original.resultIndex,
      price: original.price,
      fareQuoteResultIndex: results?.resultIndex,
      isRefundable: results?.isRefundable,
      isHoldAllowed: results?.isHoldAllowed,
      resultFareType: results?.resultFareType,
      fareQuoteData: fare != null
          ? FareQuoteData(
        currency: fare.currency ?? 'USD',
        baseFare: fare.baseFare ?? 0.0,
        tax: fare.tax ?? 0.0,
        offeredFare: fare.offeredFare ?? 0.0,
        publishedFare: fare.publishedFare ?? 0.0,
        serviceFee: 0.0,
        isLcc: results?.isLcc ?? false,
        rawItinerary: results?.raw ?? const {},
      )
          : null,
      departureDate: original.departureDate,
      flightType: original.flightType,
      stops: original.stops,
      viaAirports: original.viaAirports,
    );
  }

  /// Synthesizes a [FareQuoteData]-shaped view over GetSPricer's response so
  /// the existing fare-breakdown UI (built against the old TBO FareQuote
  /// shape) can render Akbar's data with no other changes — there's no
  /// separate fare fetch here, GetSPricer already ran in detail_popup.dart.
  factory FlightRouteSegment.fromAkFareData({
    required FlightRouteSegment original,
    required AkGetSPricerEntity data,
    String? fareType,
  }) {
    // Sum segment-level fares across ALL trips for DM/IM multi-leg support.
    // Use segment.fare.grossFare as the authoritative per-segment total so
    // baseFare + tax always sums exactly to offeredFare (grossAmount).
    double baseFare = 0;
    double taxOnly = 0;
    double serviceTax = 0;
    double transactionFee = 0;
    double commission = 0;
    for (final trip in data.trips) {
      for (final journey in trip.journey) {
        for (final seg in journey.segments) {
          baseFare += seg.fare.totalBaseFare;
          taxOnly += seg.fare.totalTax;
          serviceTax += seg.fare.totalServiceTax;
          transactionFee += seg.fare.totalTransactionFee;
          commission += seg.fare.totalCommission;
        }
      }
    }
    final taxesAndFees = taxOnly + serviceTax + transactionFee + commission;

    // offeredFare is the API's authoritative GrossAmount.
    // For IM, GetSPricer re-prices only leg 1 — its grossAmount is NOT the
    // whole journey total. Use the amount detail_popup computed instead.
    final double offeredFare;
    if (fareType == 'IM' && (original.amount ?? 0) > 0) {
      offeredFare = original.amount!;
    } else {
      offeredFare = data.grossAmount > 0 ? data.grossAmount : baseFare + taxesAndFees;
    }

    return FlightRouteSegment(
      from: original.from,
      to: original.to,
      fromCity: original.fromCity,
      toCity: original.toCity,
      departureTime: original.departureTime,
      arrivalTime: original.arrivalTime,
      duration: original.duration,
      airline: original.airline,
      flightNo: original.flightNo,
      traceId: original.traceId,
      resultIndex: original.resultIndex,
      price: original.price,
      fareQuoteData: FareQuoteData(
        currency: 'INR',
        baseFare: baseFare,
        tax: taxesAndFees,
        offeredFare: offeredFare,
        publishedFare: offeredFare,
        serviceFee: 0.0,
      ),
      departureDate: original.departureDate,
      flightType: original.flightType,
      stops: original.stops,
      viaAirports: original.viaAirports,
      searchTui: original.searchTui,
      pricingTui: original.pricingTui,
      sessionId: original.sessionId,
      amount: original.amount,
      akFareData: data,
      legIndex: original.legIndex,
    );
  }
}

class FareQuoteData {
  final String currency;
  final double baseFare;
  final double tax;
  final double offeredFare;
  final double publishedFare;
  final double serviceFee;

  // Granular tax components (Akbar path). All zero on the TBO path where only
  // the combined `tax` is available from FareQuote.
  final double taxOnly;
  final double serviceTax;
  final double transactionFee;
  final double commission;

  /// True when the airline is an LCC (SpiceJet, IndiGo, …). LCC itineraries
  /// skip the Book step and ticket directly. Comes from the FareQuote result.
  final bool isLcc;

  /// The complete TBO FareQuote result object, sent verbatim as the Book/Ticket
  /// `Itinerary`. Empty when no fare quote was captured.
  final Map<String, dynamic> rawItinerary;

  double get total => offeredFare + serviceFee;

  bool get hasDetailedBreakdown =>
      taxOnly > 0 || serviceTax > 0 || transactionFee > 0 || commission > 0;

  /// True when the TBO FareQuote result flags passport as required for all pax.
  /// This can be true even on domestic routes (e.g. Air India domestic, some
  /// GDS fares). When true the booking form must collect passport details.
  ///
  /// Uses a case-insensitive key scan so it catches TBO's inconsistent field
  /// casing (IsPassportRequired, IsPassportRequiredForAllPax, etc.) and also
  /// treats integer 1 / string "true" as truthy.
  bool get isPassportRequired {
    for (final entry in rawItinerary.entries) {
      final key = entry.key.toLowerCase();
      if (key.contains('passport') && key.contains('required')) {
        final v = entry.value;
        if (v == true || v == 1 || v?.toString().toLowerCase() == 'true') {
          return true;
        }
      }
    }
    return false;
  }

  FareQuoteData({
    required this.currency,
    required this.baseFare,
    required this.tax,
    required this.offeredFare,
    required this.publishedFare,
    required this.serviceFee,
    this.taxOnly = 0,
    this.serviceTax = 0,
    this.transactionFee = 0,
    this.commission = 0,
    this.isLcc = false,
    this.rawItinerary = const {},
  });
}

/// "Direct Flight" when there are no stops, otherwise the stop count and
/// (when known) the connecting airport(s), e.g. "1 Stop via BOM".
String _stopsLabel(FlightRouteSegment route) {
  final stops = route.stops;
  if (stops == null || stops <= 0) return 'Non Stop';
  final via = route.viaAirports != null && route.viaAirports!.isNotEmpty
      ? ' via ${route.viaAirports!.join(', ')}'
      : '';
  return '$stops Stop${stops > 1 ? 's' : ''}$via';
}

class FlightBookingScreen extends StatefulWidget {
  final List<FlightRouteSegment> routes;
  final String totalPrice;
  final bool isLoggedIn;
  final String? resultIndex;
  final String? traceId;
  final String price;

  /// Number of travellers — used to cap seat selection on the SSR screen.
  final int travellerCount;

  /// The SearchCard's passenger split, so the traveller form renders one
  /// Adult / Child / Infant block per selected passenger. All zero falls back
  /// to [travellerCount] adults.
  final int adultCount;
  final int childCount;
  final int infantCount;

  /// Combined cost of any seats/baggage/meals picked on [SeatAddonsScreen]
  /// (always in INR, per that screen's SelectSeats/SelectSSR amounts).
  /// Those selections are saved server-side against the session, so
  /// CreateItinerary's netAmount already includes them — this is purely so
  /// the Fare Breakdown card below reflects the same total instead of
  /// showing the pre-add-ons GetSPricer fare. Defaults to 0 for call sites
  /// that never went through the add-ons screen, which keeps the existing
  /// breakdown byte-identical when there are no add-ons.
  final double addOnsTotal;

  /// Wire fare type ('ON'/'RT'/'RS'/'DM'/'IM'). Used to select the correct
  /// CreateItinerary strategy: DM requires N chained calls with SequenceID /
  /// RefTransactionID; all other types use a single call.
  final String fareType;

  const FlightBookingScreen({
    super.key,
    required this.routes,
    required this.totalPrice,
    required this.isLoggedIn,
    this.resultIndex,
    this.traceId,
    required this.price,
    this.travellerCount = 1,
    this.adultCount = 0,
    this.childCount = 0,
    this.infantCount = 0,
    this.addOnsTotal = 0.0,
    this.fareType = 'ON',
  });

  @override
  State<FlightBookingScreen> createState() => _FlightBookingScreenState();
}

class _FlightBookingScreenState extends State<FlightBookingScreen> {
  late final AkTravelCheckListBloc _checkListBloc;
  late final AkCreateItineraryBloc _createItineraryBloc;

  final _formKey = GlobalKey<TravellerFormState>();

  // GetSPricer already fetched the live fare upstream in detail_popup.dart —
  // this is synthesized once from route.akFareData, not fetched again here.
  FlightRouteSegment? _updatedRouteWithFareQuote;
  bool _isLoggedIn() => di.sl<PreferencesManager>().isLoggedIn();

  bool _promoCodeApplied = false;
  String _appliedPromoCode = '';
  double _promoDiscountAmount = 0.0;

  /// The same discount as [_promoDiscountAmount], but in INR instead of the
  /// user's display currency. Every screen after this one (add-ons, review,
  /// payment) prices in raw INR, so that's what gets handed down the flow.
  double _promoDiscountInInr = 0.0;
  final TextEditingController _promoCodeController = TextEditingController();

  // Guards CreateItinerary's itinerary_changed retry to exactly one attempt.
  bool _itineraryRetried = false;
  bool _submittingItinerary = false;

  /// Seats/baggage/meals total. Seeded from [widget.addOnsTotal] and updated
  /// when [SeatAddonsScreen] returns its picks, so the fare breakdown and the
  /// bottom bar stay in step with what the user chose.
  late double _addOnsTotal = widget.addOnsTotal;

  // Section anchors for the Figma chip row (Traveller details / Offers /
  // Insurance / Booking policies).
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _travellerSectionKey = GlobalKey();
  final GlobalKey _offersSectionKey = GlobalKey();
  final GlobalKey _insuranceSectionKey = GlobalKey();
  final GlobalKey _policiesSectionKey = GlobalKey();
  int _activeSection = 0;

  /// Figma shows two offer cards plus a "View more" toggle.
  bool _showAllOffers = false;

  /// Card/bank offers (HDFC etc.) from the server. These are not promo codes:
  /// they are applied by Razorpay when the traveller pays by card, so they
  /// are kept apart from the promo logic above and only RECORDED here
  /// ([BankOfferSelection]); the payment screen attaches the chosen one.
  List<BankOffer> _bankOffers = const [];

  Future<void> _loadBankOffers() async {
    try {
      final list = await BankOfferService().fetchOffers(type: 'flight');
      if (!mounted) return;
      final applied = BankOfferSelection.current;
      if (applied != null && !list.any((o) => o.id == applied.id)) {
        BankOfferSelection.clear();
      }
      setState(() => _bankOffers = list);
    } catch (_) {
      // Offers are a nice-to-have: no offers shown, booking carries on.
    }
  }

  void _onBankOfferChanged() {
    if (mounted) setState(() {});
  }

  void _applyBankOffer(BankOffer offer) {
    if (offer.isBelowMinimum(_promoEligibilityAmountInInr)) {
      _promoToast('Applicable on bookings of ₹${offer.minAmount.toStringAsFixed(0)} or more');
      return;
    }
    BankOfferSelection.select(offer);
    _promoToast(
      'Bank offer applied. Pay by card'
      '${offer.bankName.isNotEmpty ? ' with a ${offer.bankName} card' : ''}'
      ' on the next screen to get it.',
    );
  }

  /// Passenger split for the traveller form. Prefers what the SearchCard
  /// selected, falls back to GetSPricer's echo for this fare, and finally to
  /// "everyone is an adult".
  ({int adults, int children, int infants}) get _paxSplit {
    if (widget.adultCount > 0 || widget.childCount > 0 || widget.infantCount > 0) {
      return (
      adults: widget.adultCount,
      children: widget.childCount,
      infants: widget.infantCount,
      );
    }
    final pricer = (_updatedRouteWithFareQuote ?? widget.routes.first).akFareData;
    if (pricer != null &&
        (pricer.adultCount > 0 || pricer.childCount > 0 || pricer.infantCount > 0)) {
      return (
      adults: pricer.adultCount,
      children: pricer.childCount,
      infants: pricer.infantCount,
      );
    }
    return (adults: widget.travellerCount < 1 ? 1 : widget.travellerCount, children: 0, infants: 0);
  }

  int get _totalPax {
    final s = _paxSplit;
    final total = s.adults + s.children + s.infants;
    return total < 1 ? 1 : total;
  }

  static const _blue = Color(0xFF1769F6);
  static const _navy = Color(0xFF071638);
  static const _border = Color(0xFFE2E7F0);

  // ---- Figma tokens (reusing AppColors where they already match) ----
  static const _pri = AppColors.AppBlue; // Pri            #00A1E4
  static const _sec = AppColors.OrangeColor; // Sec        #FF6600
  static const _muted = AppColors.subhead; // text         #757575
  static const _stroke = Color(0xFFCCCCCC); // Strok       #CCCCCC
  static const _hairline = Color(0xFFF1F5F9);

  @override
  void initState() {
    super.initState();

    _checkListBloc = di.sl<AkTravelCheckListBloc>();
    _createItineraryBloc = di.sl<AkCreateItineraryBloc>();

    final route = widget.routes.isNotEmpty ? widget.routes.first : null;
    if (route?.akFareData != null) {
      _updatedRouteWithFareQuote = FlightRouteSegment.fromAkFareData(
        original: route!,
        data: route.akFareData!,
        fareType: widget.fareType,
      );
    }

    BankOfferSelection.selected.addListener(_onBankOfferChanged);
    _loadBankOffers();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchTravelCheckList();
      final bloc = context.read<GeneralSettingsBloc>();
      if (bloc.state is! PromoCodesLoaded) {
        bloc.add(const LoadPromoCodes());
      }
    });
  }

  void _fetchTravelCheckList() {
    final route = widget.routes.isNotEmpty ? widget.routes.first : null;
    final pricingTui = route?.pricingTui;
    if (pricingTui == null || pricingTui.isEmpty) {
      print('FlightBookingScreen: pricingTui not available, skipping GetTravelCheckList');
      return;
    }
    _checkListBloc.add(LoadAkTravelCheckListEvent(
      AkTravelCheckListRequestEntity(tui: pricingTui),
    ));
  }

  String _getPreferredCurrencySymbol() {
    final prefs = di.sl<PreferencesManager>();
    final preferredCurrency = prefs.getPreferredCurrency() ?? 'INR';
    return CurrencyConverter.getSymbol(preferredCurrency);
  }

  void _removePromoCode() {
    setState(() {
      _promoCodeApplied = false;
      _appliedPromoCode = '';
      _promoDiscountAmount = 0.0;
      _promoDiscountInInr = 0.0;
      _promoCodeController.clear();
    });
  }

  // Add this method to _FlightBookingScreenState
  void _showCelebrationDialog(double discountAmount, String promoCode) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: GlassCard(borderRadius: BorderRadius.circular(20), child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.tBg(Colors.white),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Lottie Animation - make sure you have the asset
                Container(
                  height: 200,
                  width: double.infinity,
                  child: Lottie.asset(
                    'assets/animation/celebrate.json',
                    repeat: true,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                // Success Message
                Text(
                  '🎉 Promo Applied!',
                  style: TextStyle(
                    fontSize: context.titleLarge,
                    fontWeight: FontWeight.w700,
                    color: context.tFg(_navy),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You saved ${_getPreferredCurrencySymbol()}${discountAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: context.bodyLarge,
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.green.shade700),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Code: $promoCode',
                  style: TextStyle(
                    fontSize: context.bodyMedium,
                    color: context.tFg(Colors.grey.shade600),
                  ),
                ),
                const SizedBox(height: 20),
                // OK Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.tBg(_blue),
                      foregroundColor: context.tFg(Colors.white),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Great!',
                      style: TextStyle(
                        fontSize: context.bodyLarge,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )),
        );
      },
    );
  }

  void _promoToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.tBg(Colors.red),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// The amount a promo's minimum purchase is checked against, in INR: the
  /// quoted fare (base + taxes), before add-ons and before any discount — the
  /// same amount the website uses.
  double get _promoEligibilityAmountInInr {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final fare = route.fareQuoteData;
    final currency = fare?.currency ?? 'INR';
    final total = fare?.total ?? double.tryParse(widget.totalPrice) ?? 0;
    return _convertAmount(total, from: currency, to: 'INR');
  }

  Future<void> _applyPromoCode() async {
    final code = _promoCodeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _promoToast('Please enter a promo code');
      return;
    }

    // A bank offer's own code (e.g. CHWNT) selects that offer, like a promo.
    final bankMatch = _bankOffers
        .where((o) => o.hasCode && o.code.toUpperCase() == code)
        .firstOrNull;
    if (bankMatch != null) {
      _applyBankOffer(bankMatch);
      _promoCodeController.clear();
      return;
    }

    final bloc = context.read<GeneralSettingsBloc>();
    List<PromoCodeEntity> promoCodes = [];

    if (bloc.state is PromoCodesLoaded) {
      promoCodes = (bloc.state as PromoCodesLoaded).promoCodes;
    }

    final listedPromo = promoCodes.firstWhere(
          (p) => p.code.toUpperCase() == code,
      orElse: () => const PromoCodeEntity(
          code: '',
          category: '',
          discountType: '',
          discountValue: '0',
          description: ''
      ),
    );

    final eligibilityAmount = _promoEligibilityAmountInInr;
    PromoCodeEntity matchedPromo;
    if (listedPromo.code.isEmpty) {
      // Not in the public offers list — it may still be a valid hidden code,
      // so let the backend decide (existence, dates, type and minimum).
      final result = await PromoValidationService.validate(
        code: code,
        scope: PromoScope.flights,
        amountInInr: eligibilityAmount,
      );
      if (!mounted) return;
      if (result.unreachable) {
        _promoToast("Couldn't check this promo code. Please check your connection and try again.");
        return;
      }
      if (!result.isAccepted) {
        _promoToast(result.error ?? 'Invalid promo code. Please try again.');
        return;
      }
      matchedPromo = result.promo!;
    } else {
      matchedPromo = listedPromo;
    }

    // Minimum purchase set in the admin dashboard. Offers picked from the list
    // never reach the backend, so this is the check that stops them.
    if (!matchedPromo.isEligibleFor(eligibilityAmount)) {
      _promoToast(matchedPromo.minPurchaseHint);
      return;
    }

    // Calculate discount
    double discount = 0;
    final discountValue = double.tryParse(matchedPromo.discountValue) ?? 0;

    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final fare = route.fareQuoteData;
    String originalCurrency = fare?.currency ?? 'INR';
    // Add-ons are always quoted in INR (see [FlightBookingScreen.addOnsTotal]);
    // convert into whatever currency the fare itself is in before folding it
    // into the base the promo discount is computed against.
    final addOnsInFareCurrency = originalCurrency.toUpperCase() == 'INR'
        ? _addOnsTotal
        : CurrencyConverter.convert(
      amount: _addOnsTotal,
      fromCurrency: 'INR',
      toCurrency: originalCurrency,
    );
    double baseTotal = (fare?.total ?? double.tryParse(widget.totalPrice) ?? 0) + addOnsInFareCurrency;

    // In the fare's own currency first, then converted twice: once for this
    // screen's display currency and once into INR for the rest of the flow.
    final discountInFareCurrency = matchedPromo.discountType == 'percent'
        ? (baseTotal * discountValue) / 100
        : discountValue;

    final preferredCurrency =
        di.sl<PreferencesManager>().getPreferredCurrency() ?? 'INR';
    discount = _convertAmount(
      discountInFareCurrency,
      from: originalCurrency,
      to: preferredCurrency,
    );
    final discountInInr = _convertAmount(
      discountInFareCurrency,
      from: originalCurrency,
      to: 'INR',
    );

    setState(() {
      _promoCodeApplied = true;
      _appliedPromoCode = matchedPromo.code;
      _promoDiscountAmount = discount;
      _promoDiscountInInr = discountInInr;
    });

    // Show celebration dialog instead of SnackBar
    _showCelebrationDialog(discount, matchedPromo.code);
  }

  /// Currency conversion that falls back to the untouched amount when the
  /// rate table can't service the pair, rather than throwing mid-checkout.
  double _convertAmount(double amount, {required String from, required String to}) {
    if (amount <= 0) return 0;
    if (from.toUpperCase() == to.toUpperCase()) return amount;
    try {
      return CurrencyConverter.convert(
        amount: amount,
        fromCurrency: from,
        toCurrency: to,
      );
    } catch (_) {
      return amount;
    }
  }

  /// [widget.addOnsTotal] (seats/baggage/meals picked on the add-ons screen,
  /// always INR) converted into the caller's preferred display currency.
  double _addOnsInDisplayCurrency(String targetCurrency) {
    if (_addOnsTotal <= 0) return 0;
    return targetCurrency.toUpperCase() == 'INR'
        ? _addOnsTotal
        : CurrencyConverter.convert(
      amount: _addOnsTotal,
      fromCurrency: 'INR',
      toCurrency: targetCurrency,
    );
  }

  String _getFinalTotalDisplay(FareQuoteData fare) {
    final totalInOriginal = fare.total;
    final originalCurrency = fare.currency;

    try {
      final prefs = di.sl<PreferencesManager>();
      final targetCurrency = prefs.getPreferredCurrency() ?? 'INR';

      double convertedTotal = totalInOriginal;
      if (originalCurrency.toUpperCase() != targetCurrency.toUpperCase()) {
        convertedTotal = CurrencyConverter.convert(
          amount: totalInOriginal,
          fromCurrency: originalCurrency,
          toCurrency: targetCurrency,
        );
      }

      // Deliberately excludes the Trip Secure premium: the flight total shown
      // here has to match what the payment screen charges (CreateItinerary's
      // netAmount for this session), and the insurance premium is not part of
      // that charge — see [_insurancePremiumInDisplayCurrency]. Seat/baggage/
      // meal add-ons ARE part of that netAmount (SelectSeats/SelectSSR save
      // them to the session before CreateItinerary runs), so they're added
      // in here.
      final finalTotal = convertedTotal + _addOnsInDisplayCurrency(targetCurrency) - _promoDiscountAmount;
      return CurrencyConverter.format(finalTotal > 0 ? finalTotal : 0, targetCurrency);
    } catch (e) {
      return _convertFareAmount(totalInOriginal, originalCurrency);
    }
  }

  bool get _isInternationalRoute {
    if (widget.routes.isEmpty) return false;
    final route = widget.routes.first;
    final fromCode = _extractAirportCode(route.from);
    final toCode = _extractAirportCode(route.to);
    return !_indianAirportCodes.contains(fromCode) ||
        !_indianAirportCodes.contains(toCode);
  }

  /// Passport-required-ness is driven by GetTravelCheckList when it's
  /// available; when the checklist is unavailable (called too early,
  /// still loading, or failed) this falls back to the route-based
  /// domestic/international heuristic as the conservative default.
  bool _isPassportRequired(AkTravelCheckListState checklistState) {
    if (checklistState is AkTravelCheckListLoaded && !checklistState.data.unavailable) {
      final list = checklistState.data.travellerCheckList;
      if (list.isNotEmpty) {
        return list.any((e) => e.passportNo);
      }
    }
    return _isInternationalRoute;
  }

  String _extractAirportCode(String value) {
    final match = RegExp(r'\(([A-Z]{3})\)').firstMatch(value.toUpperCase());
    if (match != null) return match.group(1)!;

    final compact = value.trim().toUpperCase();
    if (compact.length == 3) return compact;
    return compact.split(RegExp(r'[\s,/-]+')).first;
  }

  String _convertFareAmount(double amount, String currency) {
    try {
      final prefs = di.sl<PreferencesManager>();
      final targetCurrency = prefs.getPreferredCurrency() ?? 'INR';
      final sourceCurrency = currency.isEmpty ? 'INR' : currency;

      final converted =
      sourceCurrency.toUpperCase() == targetCurrency.toUpperCase()
          ? amount
          : CurrencyConverter.convert(
        amount: amount,
        fromCurrency: sourceCurrency,
        toCurrency: targetCurrency,
      );

      return CurrencyConverter.format(converted, targetCurrency);
    } catch (e) {
      return CurrencyConverter.format(amount, currency);
    }
  }

  static const Set<String> _indianAirportCodes = {
    'AMD',
    'ATQ',
    'BBI',
    'BDQ',
    'BHO',
    'BLR',
    'BOM',
    'CCU',
    'CJB',
    'COK',
    'DED',
    'DEL',
    'GAU',
    'GOI',
    'GOX',
    'HYD',
    'IDR',
    'IXC',
    'IXR',
    'JAI',
    'LKO',
    'MAA',
    'NAG',
    'PAT',
    'PNQ',
    'RPR',
    'SXR',
    'TRV',
    'UDR',
    'VNS',
    'VTZ',
  };

  @override
  void dispose() {
    _checkListBloc.close();
    _createItineraryBloc.close();
    BankOfferSelection.selected.removeListener(_onBankOfferChanged);
    _promoCodeController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildPromoInputRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: _promoCodeController,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'ENTER COUPON CODE',
              hintStyle: TextStyle(
                  fontSize: context.bodySmall, color: context.tFg(Colors.grey.shade400)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.r(8)),
                borderSide: BorderSide(color: context.tLine(Colors.grey.shade300)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.r(8)),
                borderSide: BorderSide(color: context.tLine(Colors.grey.shade300)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.r(8)),
                borderSide:  BorderSide(color: context.tLine(_blue), width: 2),
              ),
              contentPadding: EdgeInsets.symmetric(
                  horizontal: context.w(12), vertical: context.h(12)),
              isDense: true,
            ),
          ),
        ),
        SizedBox(width: context.gapSmall),
        SizedBox(
          height: context.h(46),
          child: ElevatedButton(
            onPressed: _applyPromoCode,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.tBg(AppColors.AppBlue),
              foregroundColor: context.tFg(Colors.white),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.r(8))),
            ),
            child: Text(
              'APPLY',
              style: TextStyle(
                  fontSize: context.bodyMedium, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AkTravelCheckListBloc>.value(value: _checkListBloc),
        BlocProvider<AkCreateItineraryBloc>.value(value: _createItineraryBloc),
      ],
      child: Scaffold(
        backgroundColor: context.tPage(Colors.white),
        body: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              SizedBox(height: context.h(16)),
              _buildSectionChips(context),
              SizedBox(height: context.h(24)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_isLoggedIn()) ...[
                      _buildLoginCard(context),
                      SizedBox(height: context.h(24)),
                    ],
                    _buildTravellerSection(context),
                    SizedBox(height: context.h(24)),
                    _buildOffersSection(context),
                    if (_isInternationalRoute) ...[
                      SizedBox(height: context.h(24)),
                      _buildInsuranceSection(context),
                    ],
                    SizedBox(height: context.h(24)),
                    _buildBookingPoliciesSection(context),
                    SizedBox(height: context.h(24)),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(context),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header — Figma nodes 447:1181 (domestic) / 450:2110 (international)
  // ---------------------------------------------------------------------------

  /// First / last flight of a leg, straight off GetSPricer's response — this
  /// is where aircraft type, cabin class and terminals live.
  AkGetSPricerFlightEntity? _flightOf(FlightRouteSegment route, {required bool last}) {
    final trips = route.akFareData?.trips;
    if (trips == null || trips.isEmpty) return null;
    final idx = route.legIndex.clamp(0, trips.length - 1);
    final journeys = trips[idx].journey;
    if (journeys.isEmpty) return null;
    final segments = journeys.first.segments;
    if (segments.isEmpty) return null;
    return last ? segments.last.flight : segments.first.flight;
  }

  AkGetSPricerBaggageEntity? _includedBaggage(FlightRouteSegment route) {
    final map = route.akFareData?.includedBaggage;
    if (map == null || map.isEmpty) return null;
    final perPax = map.values.first;
    if (perPax.isEmpty) return null;
    return perPax['ADT'] ?? perPax.values.first;
  }

  /// "25 Aug, Tue" from GetSPricer's raw segment timestamp, falling back to
  /// the already-formatted date the route carries.
  String _segmentDate(String raw, String fallback) {
    final value = raw.trim();
    if (value.isEmpty) return fallback;
    try {
      return DateFormat('dd MMM, EEE').format(DateTime.parse(value.replaceFirst(' ', 'T')));
    } catch (_) {
      return fallback;
    }
  }



  String _cleanDuration(String duration, {String? depTime, String? arrTime}) {
    final h = int.tryParse(RegExp(r'(\d+)h').firstMatch(duration)?.group(1) ?? '') ?? 0;
    final m = int.tryParse(RegExp(r'(\d+)m').firstMatch(duration)?.group(1) ?? '') ?? 0;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    if (m > 0) return '${m}m';
    if (depTime != null && arrTime != null) {
      try {
        final dep = DateTime.parse(depTime);
        final arr = DateTime.parse(arrTime);
        final diff = arr.difference(dep);
        if (diff.inMinutes > 0) {
          final dh = diff.inHours;
          final dm = diff.inMinutes % 60;
          if (dh > 0 && dm > 0) return '${dh}h ${dm}m';
          if (dh > 0) return '${dh}h';
          return '${dm}m';
        }
      } catch (_) {}
    }
    return duration.trim();
  }

  String _headerTitle(FlightRouteSegment route) {
    if (widget.routes.length > 1) {
      // Multi-city: show all legs as "City1 · City2 · City3"
      final cities = <String>[];
      for (final r in widget.routes) {
        final from = (r.fromCity ?? '').trim();
        cities.add(from.isNotEmpty ? from : r.from);
      }
      final lastRoute = widget.routes.last;
      final lastTo = (lastRoute.toCity ?? '').trim();
      cities.add(lastTo.isNotEmpty ? lastTo : lastRoute.to);
      return cities.join(' · ');
    }
    final from = (route.fromCity ?? '').trim();
    final to = (route.toCity ?? '').trim();
    return '${from.isNotEmpty ? from : route.from} to ${to.isNotEmpty ? to : route.to}';
  }

  Widget _buildHeader(BuildContext context) {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(bottom: context.h(24)),
      decoration: BoxDecoration(
        // Figma: linear-gradient(-76.78deg, #FFFFFF 25%, #80DAFF 182%)
        gradient:  LinearGradient(
          begin: Alignment(-1, 1),
          end: Alignment(1, -1),
          colors: [context.tBg(Color(0xFF80DAFF)), context.tBg(Color(0xFFFFFFFF))],
          stops: [0.0, 0.85],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(context.r(24))),
      ),
      clipBehavior: Clip.hardEdge,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(height: context.h(12)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.w(16)),
              child: Row(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Image.asset(
                      'assets/NewIcons/arrowBack.png',
                      width: context.w(18),
                      height: context.h(18),
                      color: context.tFg(Colors.black),
                    ),
                  ),
                  SizedBox(width: context.w(12)),
                  Expanded(
                    child: Text(
                      _headerTitle(route),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tFg(Colors.black),
                        fontSize: context.fs(16),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  // Share hidden: it had no action yet.
                  // SizedBox(width: context.w(8)),
                  // Icon(Icons.share, size: context.w(18), color: context.tFg(Colors.black)),
                ],
              ),
            ),
            SizedBox(height: context.h(24)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.w(16)),
              child: Column(
                children: [
                  for (var i = 0; i < widget.routes.length; i++) ...[
                    if (i > 0) SizedBox(height: context.h(12)),
                    _buildFlightCard(
                      context,
                      i == 0 ? route : widget.routes[i],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The white flight card inside the header (Figma nodes 447:1220 / 450:2129).
  Widget _buildFlightCard(BuildContext context, FlightRouteSegment route) {
    final first = _flightOf(route, last: false);
    final last = _flightOf(route, last: true);

    final flightNo = route.flightNo.replaceAll('•', '').replaceAll(RegExp(r'\s+'), ' ').trim();
    final aircraft = (first?.aircraft.trim().isNotEmpty ?? false)
        ? first!.aircraft.trim()
        : (first?.equipmentType.trim() ?? '');
    final cabin = (first?.cabin ?? '').trim();

    String endpoint(String code, String terminal) =>
        terminal.trim().isEmpty ? code : '$code, Terminal ${terminal.trim()}';

    return GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: context.w(12), vertical: context.h(16)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- airline row ----
          Container(
            padding: EdgeInsets.only(top: context.h(16), bottom: context.h(17)),
            decoration:  BoxDecoration(
              border: Border(bottom: BorderSide(color: context.tLine(_hairline))),
            ),
            child: Row(
              children: [
                AirlineLogo(
                  code: route.flightNo.contains('•')
                      ? route.flightNo.split('•').first.trim()
                      : '',
                  name: route.airline,
                  size: context.w(32),
                  borderRadius: BorderRadius.circular(context.r(8)),
                ),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Text(
                              route.airline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: context.fs(14),
                                fontWeight: FontWeight.w700,
                                color: context.tFg(Colors.black),
                              ),
                            ),
                          ),
                          SizedBox(width: context.w(4)),
                          Text(
                            flightNo,
                            style: TextStyle(
                              fontSize: context.fs(14),
                              fontWeight: FontWeight.w500,
                              color: context.tFg(_muted),
                              height: 1.43,
                            ),
                          ),
                        ],
                      ),
                      if (aircraft.isNotEmpty)
                        Text(
                          aircraft,
                          style: TextStyle(
                            fontSize: context.fs(12),
                            color: context.tFg(_muted),
                            height: 1.33,
                          ),
                        ),
                    ],
                  ),
                ),
                if (cabin.isNotEmpty) ...[
                  SizedBox(width: context.w(8)),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: context.w(12), vertical: context.h(4)),
                    decoration: BoxDecoration(
                      color: context.tBg(_pri.withValues(alpha: 0.04)),
                      borderRadius: BorderRadius.circular(context.r(999)),
                    ),
                    child: Text(
                      _getFullCabinName(cabin),
                      // cabin.toUpperCase(),
                      style: TextStyle(
                        fontSize: context.fs(12),
                        fontWeight: FontWeight.w700,
                        color: context.tFg(_pri),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: context.h(24)),
          // ---- times / duration / route ----
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildEndpointColumn(
                context,
                time: route.departureTime,
                date: _segmentDate(first?.departureTime ?? '', route.departureDate ?? ''),
                place: endpoint(route.from, first?.departureTerminal ?? ''),
                alignEnd: false,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.schedule_rounded, size: context.w(11.6), color: context.tFg(_muted)),
                          SizedBox(width: context.w(4)),
                          Flexible(
                            child: Text(
                              _cleanDuration(
                                route.duration,
                                depTime: route.departureTime,
                                arrTime: route.arrivalTime,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: context.fs(10),
                                fontWeight: FontWeight.w700,
                                color: context.tFg(_muted),
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: context.h(14)),
                      SizedBox(
                        height: context.h(8),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(height: 1, color: context.tBg(_pri)),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _dot(context),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: _dot(context),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: context.h(14)),
                      Text(
                        _stopsLabel(route).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.fs(10),
                          fontWeight: FontWeight.w700,
                          color: context.tFg(_muted),
                          letterSpacing: 1,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildEndpointColumn(
                context,
                time: route.arrivalTime,
                date: _segmentDate(last?.arrivalTime ?? '', route.departureDate ?? ''),
                place: endpoint(route.to, last?.arrivalTerminal ?? ''),
                alignEnd: true,
              ),
            ],
          ),
        ],
      ),
    ));
  }

  String _getFullCabinName(String code) {
    switch (code.toUpperCase()) {
      case 'E':
        return 'ECONOMY';
      case 'PE':
        return 'PREMIUM ECONOMY';
      case 'B':
        return 'BUSINESS';
      case 'F':
        return 'FIRST';
      default:
        return code.toUpperCase();
    }
  }

  Widget _dot(BuildContext context) => Container(
    width: context.w(8),
    height: context.w(8),
    decoration:  BoxDecoration(color: context.tBg(_pri), shape: BoxShape.circle),
  );

  Widget _buildEndpointColumn(
      BuildContext context, {
        required String time,
        required String date,
        required String place,
        required bool alignEnd,
      }) {
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: TextStyle(
            fontSize: context.fs(18),
            fontWeight: FontWeight.w700,
            color: context.tFg(Colors.black),
          ),
        ),
        SizedBox(height: context.h(2)),
        if (date.isNotEmpty)
          Text(
            date,
            style: TextStyle(fontSize: context.fs(10), fontWeight: FontWeight.w500, color: context.tFg(_muted)),
          ),
        SizedBox(height: context.h(2)),
        Text(
          place,
          style: TextStyle(fontSize: context.fs(10), color: context.tFg(_muted)),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Section chips — Figma nodes 447:1254 / 450:2161
  // ---------------------------------------------------------------------------

  List<({String label, GlobalKey key})> get _sections => [
    (label: 'Traveller details', key: _travellerSectionKey),
    (label: 'Offers', key: _offersSectionKey),
    if (_isInternationalRoute) (label: 'Insurance', key: _insuranceSectionKey),
    (label: 'Booking policies', key: _policiesSectionKey),
  ];

  void _scrollToSection(int index) {
    setState(() => _activeSection = index);
    final ctx = _sections[index].key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOutCubic,
      alignment: 0.05,
    );
  }

  Widget _buildSectionChips(BuildContext context) {
    final sections = _sections;
    return SizedBox(
      height: context.h(28),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.w(16)),
        itemCount: sections.length,
        separatorBuilder: (_, __) => SizedBox(width: context.w(12)),
        itemBuilder: (context, i) {
          final active = i == _activeSection;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _scrollToSection(i),
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: context.w(8), vertical: context.h(4)),
              decoration: BoxDecoration(
                color: context.tBg(active ? const Color(0xFF0066CB).withValues(alpha: 0.04) : Colors.white),
                borderRadius: BorderRadius.circular(context.r(6)),
                border: Border.all(color: context.tLine(active ? _pri : _stroke), width: 0.5),
              ),
              child: Text(
                sections[i].label,
                style: TextStyle(
                  fontSize: context.fs(12),
                  fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  color: context.tFg(active ? _pri : _muted),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text, {String? trailing}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.w(4)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: context.fs(16),
              fontWeight: FontWeight.w600,
              color: context.tFg(Colors.black),
              letterSpacing: -0.45,
            ),
          ),
          if (trailing != null)
            Text(
              trailing,
              style: TextStyle(
                fontSize: context.fs(12),
                fontWeight: FontWeight.w600,
                color: context.tFg(_muted),
                height: 1.33,
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Traveller Details — Figma nodes 450:2387 / 453:2925
  // ---------------------------------------------------------------------------

  Widget _buildTravellerSection(BuildContext context) {
    return Column(
      key: _travellerSectionKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Traveller Details'),
        // trailing: '0/${widget.travellerCount} Added'),
        SizedBox(height: context.h(16)),
        GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(context.w(16)),
          decoration: BoxDecoration(
            color: context.tBg(Colors.white),
            borderRadius: BorderRadius.circular(context.r(12)),
            border: Border.all(color: context.tLine(_stroke), width: 0.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 30,
                spreadRadius: -5,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: BlocBuilder<AkTravelCheckListBloc, AkTravelCheckListState>(
            builder: (context, checklistState) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (checklistState is AkTravelCheckListLoaded &&
                      checklistState.data.unavailable)
                    _buildCheckListUnavailableBanner(context),
                  // `validateForm()` / `getAllTravellersData()` keep the same
                  // contract `_validateAndProceed` depends on. The checklist
                  // is handed down so the Add-Traveller sheet asks only for
                  // the fields this airline actually requires.
                  TravellerInformationSection(
                    key: _formKey,
                    isInternational: _isPassportRequired(checklistState),
                    travellerCount: _totalPax,
                    adultCount: _paxSplit.adults,
                    childCount: _paxSplit.children,
                    infantCount: _paxSplit.infants,
                    checkList: checklistState is AkTravelCheckListLoaded
                        ? checklistState.data
                        : null,
                  ),
                ],
              );
            },
          ),
        )),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Offers — Figma nodes 453:2804 / 453:2861
  // ---------------------------------------------------------------------------

  Widget _buildOffersSection(BuildContext context) {
    return BlocBuilder<GeneralSettingsBloc, GeneralSettingsState>(
      builder: (context, state) {
        // A promo tagged for both 'flight_booking' and 'payment' (or simply
        // duplicated server-side) otherwise renders as two identical cards —
        // one showing "Apply", the other "Remove" once applied. Keep only the
        // first occurrence of each code so every offer shows exactly once.
        final seenCodes = <String>{};
        final all = state is PromoCodesLoaded
            ? state.promoCodes
        // 'all' means the promo applies everywhere (not scoped to a
        // single category) — e.g. the API's SAVE10 comes back with
        // category "all" and still needs to show up here.
            .where((p) {
          final cat = p.category.trim().toLowerCase();
          return cat == 'flight_booking' || cat == 'payment' || cat == 'all';
        })
            .where((p) {
          final code = p.code.trim().toUpperCase();
          return code.isNotEmpty && seenCodes.add(code);
        })
            .toList()
            : <PromoCodeEntity>[];
        final visible = _showAllOffers ? all : all.take(2).toList();

        return Column(
          key: _offersSectionKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(context, 'Offers'),
            SizedBox(height: context.h(16)),
            for (final b in _bankOffers) ...[
              _buildBankOfferCard(context, b),
              SizedBox(height: context.h(12)),
            ],
            if (all.isEmpty)
              _buildPromoInputRow(context)
            else ...[
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) SizedBox(height: context.h(12)),
                _buildOfferCard(context, visible[i]),
              ],
              if (all.length > 2) ...[
                SizedBox(height: context.h(8)),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _showAllOffers = !_showAllOffers),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        _showAllOffers ? 'View less' : 'View more',
                        style: TextStyle(
                          fontSize: context.fs(10),
                          fontWeight: FontWeight.w600,
                          color: context.tFg(_pri),
                        ),
                      ),
                      SizedBox(width: context.w(4)),
                      Icon(
                        _showAllOffers
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: context.w(14),
                        color: context.tFg(_pri),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  /// One promo card (Figma node 453:2807). Applied cards get the cyan border
  /// and a red "Remove"; the rest show a cyan "Apply".
  Widget _buildOfferCard(BuildContext context, PromoCodeEntity promo) {
    final isApplied = _promoCodeApplied &&
        _appliedPromoCode.toUpperCase() == promo.code.toUpperCase();

    final offLabel = promo.discountType == 'percent'
        ? '${double.tryParse(promo.discountValue)?.toStringAsFixed(0) ?? promo.discountValue}% off'
        : '${_getPreferredCurrencySymbol()}${promo.discountValue} off';

    // A code whose minimum purchase isn't met stays visible but can't be used.
    final eligible = isApplied || promo.isEligibleFor(_promoEligibilityAmountInInr);

    final body = isApplied
        ? 'Congratulations! Promo Discount of ${_getPreferredCurrencySymbol()}${_promoDiscountAmount.toStringAsFixed(0)} applied successfully to your booking.'
        : (!eligible
        ? promo.minPurchaseHint
        : (promo.description.isNotEmpty
        ? promo.description
        : 'Apply this code to get $offLabel on your booking.'));

    return GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(20)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(
          color: context.tLine(isApplied ? _pri : _stroke),
          width: isApplied ? 1 : 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Icon(
              //   isApplied ? Icons.check_circle : Icons.local_offer_outlined,
              //   size: context.w(21),
              //   color: isApplied ? const Color(0xFF16A34A) : _pri,
              // ),
              Image.asset(
                'assets/NewIcons/coupon_offer.png',
                width: context.w(18),
                height: context.h(18),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Text(
                  promo.code.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.fs(16),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.black),
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              SizedBox(width: context.w(8)),
              Text(
                offLabel,
                style: TextStyle(
                  fontSize: context.fs(18),
                  fontWeight: FontWeight.w600,
                  color: context.tFg(_pri),
                  height: 1.56,
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(11)),
          Text(
            body,
            style: TextStyle(
                fontSize: ! eligible ? context.fs(13): context.fs(12),
                color: context.tFg(!eligible ? Colors.red : _muted)),
          ),
          SizedBox(height: context.h(11)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(top: context.h(12.5)),
            decoration:  BoxDecoration(
              border: Border(top: BorderSide(color: context.tLine(_stroke), width: 0.5)),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (isApplied) {
                    _removePromoCode();
                  } else if (!eligible) {
                    _promoToast(promo.minPurchaseHint);
                  } else {
                    _promoCodeController.text = promo.code;
                    _applyPromoCode();
                  }
                },
                child: Text(
                  isApplied ? 'Remove' : 'Apply',
                  style: TextStyle(
                    fontSize: context.fs(12),
                    fontWeight: FontWeight.w800,
                    color: context.tFg(isApplied
                        ? const Color(0xFFFF383C)
                        : (eligible ? _pri : _muted)),
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ));
  }

  /// One bank/card offer, styled like [_buildOfferCard]. Applying only records
  /// the choice; the discount comes from Razorpay at card payment.
  Widget _buildBankOfferCard(BuildContext context, BankOffer offer) {
    final isApplied = BankOfferSelection.current?.id == offer.id;
    final below = !isApplied && offer.isBelowMinimum(_promoEligibilityAmountInInr);
    final bank = offer.bankName.isNotEmpty ? 'a ${offer.bankName}' : 'a matching';

    final body = isApplied
        ? 'Applied. Pay by card with $bank card on the payment screen to get this discount.'
        : below
            ? 'Applicable on bookings of ₹${offer.minAmount.toStringAsFixed(0)} or more'
            : (offer.displayText.isNotEmpty
                ? offer.displayText
                : 'Pay by card with $bank card to get this offer.');

    return GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(20)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(
          color: context.tLine(isApplied ? _pri : _stroke),
          width: isApplied ? 1 : 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/NewIcons/coupon_offer.png',
                width: context.w(18),
                height: context.h(18),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Text(
                  (offer.hasCode ? offer.code : offer.title).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.fs(16),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.black),
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              SizedBox(width: context.w(8)),
              Container(
                padding: EdgeInsets.symmetric(
                    horizontal: context.w(8), vertical: context.h(3)),
                decoration: BoxDecoration(
                  color: context.tBg(Color(0xFFECFDF5)),
                  borderRadius: BorderRadius.circular(context.r(6)),
                ),
                child: Text(
                  offer.bankName.isNotEmpty ? '${offer.bankName} CARD' : 'CARD OFFER',
                  style: TextStyle(
                    fontSize: context.fs(10),
                    fontWeight: FontWeight.w700,
                    color: context.tFg(Color(0xFF16A34A)),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(11)),
          Text(
            body,
            style: TextStyle(
              fontSize: below ? context.fs(13) : context.fs(12),
              color: context.tFg(below ? Colors.red : _muted),
            ),
          ),
          SizedBox(height: context.h(11)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(top: context.h(12.5)),
            decoration:  BoxDecoration(
              border: Border(top: BorderSide(color: context.tLine(_stroke), width: 0.5)),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (isApplied) {
                    BankOfferSelection.clear();
                  } else {
                    _applyBankOffer(offer);
                  }
                },
                child: Text(
                  isApplied ? 'Remove' : 'Apply',
                  style: TextStyle(
                    fontSize: context.fs(12),
                    fontWeight: FontWeight.w800,
                    color: context.tFg(isApplied
                        ? const Color(0xFFFF383C)
                        : (below ? _muted : _pri)),
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ));
  }

  // ---------------------------------------------------------------------------
  // Insurance (international only) — Figma node 453:2890
  // ---------------------------------------------------------------------------

  Widget _buildInsuranceSection(BuildContext context) {
    final benefits = <({IconData icon, Color bg, Color fg, String label, String value})>[
      (
      icon: Icons.local_hospital_rounded,
      bg: const Color(0xFFFEF2F2),
      fg: const Color(0xFFEF4444),
      label: 'Medical Expenses',
      value: r'$250,000'
      ),
      (
      icon: Icons.event_busy_rounded,
      bg: const Color(0xFFFFFBEB),
      fg: const Color(0xFFF59E0B),
      label: 'Trip Cancellation',
      value: r'$2,500'
      ),
      (
      icon: Icons.luggage_rounded,
      bg: const Color(0xFFEFF6FF),
      fg: const Color(0xFF3B82F6),
      label: 'Delayed Baggage',
      value: r'$500'
      ),
    ];

    return Column(
      key: _insuranceSectionKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Insurance'),
        SizedBox(height: context.h(16)),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: context.w(16), vertical: context.h(24)),
          decoration: BoxDecoration(
            gradient:  LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [context.tBg(Colors.white), context.tBg(Color(0xFF80DAFF))],
              stops: [0.1, 1.0],
            ),
            borderRadius: BorderRadius.circular(context.r(12)),
          ),
          clipBehavior: Clip.hardEdge,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.health_and_safety_rounded, size: context.w(56), color: context.tFg(_pri)),
                  SizedBox(width: context.w(12)),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: 'International ',
                          style: TextStyle(color: context.tFg(Color(0xFF0B9D9D)), fontSize: context.fs(18)),
                        ),
                        TextSpan(
                          text: 'Travel + Medical Insurance',
                          style: TextStyle(color: context.tFg(Colors.black), fontSize: context.fs(18)),
                        ),
                      ]),
                      style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.45),
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.h(24)),
              SizedBox(
                height: context.h(130),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: benefits.length,
                  separatorBuilder: (_, __) => SizedBox(width: context.w(12)),
                  itemBuilder: (context, i) {
                    final b = benefits[i];
                    return GlassCard(borderRadius: BorderRadius.circular(context.r(16)), child: Container(
                      width: context.w(160),
                      padding: EdgeInsets.all(context.w(16)),
                      decoration: BoxDecoration(
                        color: context.tBg(Colors.white),
                        borderRadius: BorderRadius.circular(context.r(16)),
                        border: Border.all(color: context.tLine(_hairline)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 1,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: context.w(40),
                            height: context.w(40),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: context.tBg(b.bg),
                              borderRadius: BorderRadius.circular(context.r(12)),
                            ),
                            child: Icon(b.icon, size: context.w(20), color: context.tFg(b.fg)),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                b.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: context.fs(12),
                                  fontWeight: FontWeight.w500,
                                  color: context.tFg(Color(0xFF64748B)),
                                ),
                              ),
                              Text(
                                b.value,
                                style: TextStyle(
                                  fontSize: context.fs(18),
                                  fontWeight: FontWeight.w700,
                                  color: context.tFg(Color(0xFF0F172A)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ));
                  },
                ),
              ),
              SizedBox(height: context.h(24)),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                // onTap: () => _scrollToSection(_sections.length - 1),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InsHomeScreen() )),
                child: Container(
                  width: double.infinity,
                  height: context.h(44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(context.r(8)),
                    border: Border.all(color: context.tLine(_sec)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All Benefits',
                        style: TextStyle(
                          fontSize: context.fs(14),
                          fontWeight: FontWeight.w600,
                          color: context.tFg(_sec),
                        ),
                      ),
                      SizedBox(width: context.w(4)),
                      Icon(Icons.arrow_forward_rounded, size: context.w(20), color: context.tFg(_sec)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Booking Policies — Figma nodes 447:1326 / 453:2836
  // ---------------------------------------------------------------------------

  Widget _buildBookingPoliciesSection(BuildContext context) {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final baggage = _includedBaggage(route);
    final refundable = route.isRefundable == true;

    Widget bagRow(IconData icon, String label, String value) => Row(
      children: [
        Icon(icon, size: context.w(13), color: context.tFg(AppColors.black)),
        SizedBox(width: context.w(8)),
        Text(label, style: TextStyle(fontSize: context.fs(10), color: context.tFg(_muted))),
        SizedBox(width: context.w(8)),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: value, style:  TextStyle(color: context.tFg(Colors.black))),
            TextSpan(text: ' /adult', style: TextStyle(color: context.tFg(_muted))),
          ]),
          style: TextStyle(fontSize: context.fs(10)),
        ),
      ],
    );

    Widget bullet(String bold, String rest) => Padding(
      padding: EdgeInsets.only(top: context.h(6)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: context.h(4)),
            child: Container(
              width: context.w(2),
              height: context.w(2),
              decoration:  BoxDecoration(color: context.tBg(Colors.black), shape: BoxShape.circle),
            ),
          ),
          SizedBox(width: context.w(6)),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: bold,
                  style:  TextStyle(fontWeight: FontWeight.w600, color: context.tFg(Colors.black)),
                ),
                TextSpan(text: rest, style: TextStyle(color: context.tFg(_muted))),
              ]),
              style: TextStyle(fontSize: context.fs(8)),
            ),
          ),
        ],
      ),
    );

    return Column(
      key: _policiesSectionKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Booking Policies'),
        SizedBox(height: context.h(16)),
        GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(context.w(12)),
          decoration: BoxDecoration(
            color: context.tBg(Colors.white),
            borderRadius: BorderRadius.circular(context.r(12)),
            border: Border.all(color: context.tLine(_stroke), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (baggage != null) ...[
                if (baggage.cabin.trim().isNotEmpty)
                  bagRow(Icons.work_outline_rounded, 'Cabin Bag:', baggage.cabin.trim()),
                if (baggage.cabin.trim().isNotEmpty && baggage.checkin.trim().isNotEmpty)
                  SizedBox(height: context.h(8)),
                if (baggage.checkin.trim().isNotEmpty)
                  bagRow(Icons.luggage_outlined, 'Check-in:', baggage.checkin.trim()),
                SizedBox(height: context.h(12)),
              ],
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(top: context.h(12)),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: context.tLine(baggage != null ? _stroke : Colors.transparent),
                      width: 0.5,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cancellation refund & date change',
                      style: TextStyle(
                        fontSize: context.fs(10),
                        fontWeight: FontWeight.w600,
                        color: context.tFg(Colors.black),
                      ),
                    ),
                    bullet(
                      'Cancellation: ',
                      refundable
                          ? 'This fare is refundable. Airline cancellation charges apply as per the fare rules.'
                          : 'This fare is non-refundable. Airline cancellation charges apply as per the fare rules.',
                    ),
                    bullet(
                      'Date change: ',
                      'Airline date-change fee plus any fare difference applies, as per the fare rules.',
                    ),
                  ],
                ),
              ),
              // SizedBox(height: context.h(4)),
              // Align(
              //   alignment: Alignment.centerRight,
              //   child: GestureDetector(
              //     behavior: HitTestBehavior.opaque,
              //     onTap: () {
              //       final searchTui = route.searchTui;
              //       final resultIndex = widget.resultIndex ?? route.resultIndex;
              //       if (searchTui == null ||
              //           searchTui.isEmpty ||
              //           resultIndex == null ||
              //           resultIndex.isEmpty) {
              //         ScaffoldMessenger.of(context).showSnackBar(
              //           const SnackBar(content: Text('Fare rules are not available for this fare.')),
              //         );
              //         return;
              //       }
              //       AkFareRulePopup.show(
              //         context,
              //         searchTui: searchTui,
              //         resultIndex: resultIndex,
              //         amount: route.amount ?? 0,
              //       );
              //     },
              //     child: Text(
              //       'View fare rules',
              //       style: TextStyle(
              //         fontSize: context.fs(10),
              //         fontWeight: FontWeight.w600,
              //         color: _pri,
              //       ),
              //     ),
              //   ),
              // ),
            ],
          ),
        )),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bottom bar — Figma nodes 453:2969 / 453:2960
  // ---------------------------------------------------------------------------

  Widget _buildBottomBar(BuildContext context) {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final fare = route.fareQuoteData;
    final total = fare != null
        ? _getFinalTotalDisplay(fare)
        : _convertFareAmount(
      double.tryParse(widget.totalPrice.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0,
      'INR',
    );

    final paxLabel = 'FOR ${widget.travellerCount} '
        '${widget.travellerCount > 1 ? 'TRAVELLERS' : 'ADULT'}';

    return SafeArea(
      top: false,
      child: Container(
        height: context.h(80),
        padding: EdgeInsets.symmetric(horizontal: context.w(19), vertical: context.h(12)),
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          // borderRadius: BorderRadius.vertical(bottom: Radius.circular(context.r(24))),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openFareBreakup(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            total,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.fs(24),
                              fontWeight: FontWeight.w800,
                              color: context.tFg(Colors.black),
                              letterSpacing: -0.6,
                              height: 1.33,
                            ),
                          ),
                        ),
                        SizedBox(width: context.w(4)),
                        Icon(Icons.info, size: context.w(12), color: context.tFg(AppColors.subhead)),
                      ],
                    ),
                    Text(
                      paxLabel,
                      style: TextStyle(
                        fontSize: context.fs(9),
                        fontWeight: FontWeight.w700,
                        color: context.tFg(AppColors.subhead),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: context.w(12)),
            SizedBox(
              height: context.h(44),
              width: context.w(149),
              child: ElevatedButton(
                onPressed: _submittingItinerary ? null : _validateAndProceed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tBg(_sec),
                  disabledBackgroundColor: _sec.withValues(alpha: 0.6),
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(context.r(12)),
                  ),
                ),
                child: _submittingItinerary
                    ? SizedBox(
                  width: context.w(18),
                  height: context.w(18),
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: context.tFg(Colors.white)),
                )
                    : Text(
                  'CONTINUE',
                  style: TextStyle(
                    fontSize: context.fs(14),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens the shared Fare Breakup drawer from the bottom bar's total/info
  /// tap. Reuses the exact figures the fare-breakdown card already computes
  /// (`fareQuoteData`, add-ons, promo) — no new pricing logic.
  void _openFareBreakup(BuildContext context) {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final fare = route.fareQuoteData;
    final split = _paxSplit;
    final pax = _totalPax < 1 ? 1 : _totalPax;
    final prefCurrency = di.sl<PreferencesManager>().getPreferredCurrency() ?? 'INR';

    final paxNoun = (split.children > 0 || split.infants > 0) ? 'Traveller(s)' : 'Adult(s)';
    // subLabel: "N Adult(s) × ₹X/pax", subAmount: per-pax amount for that category
    String unitLabel(double totalForAll, String currency) =>
        '$pax $paxNoun × ${_convertFareAmount(totalForAll / pax, currency)}';
    String perPaxAmount(double totalForAll, String currency) =>
        _convertFareAmount(totalForAll / pax, currency);

    final lines = <FareBreakupLine>[];

    if (fare != null) {
      lines.add(FareBreakupLine(
        label: 'Base Fare',
        amount: _convertFareAmount(fare.baseFare, fare.currency),
        subLabel: unitLabel(fare.baseFare, fare.currency),
        subAmount: perPaxAmount(fare.baseFare, fare.currency),
      ));
      lines.add(FareBreakupLine(
        label: 'Taxes & Surcharges',
        amount: _convertFareAmount(fare.tax, fare.currency),
        subLabel: unitLabel(fare.tax, fare.currency),
        subAmount: perPaxAmount(fare.tax, fare.currency),
      ));
      if (fare.serviceFee > 0) {
        lines.add(FareBreakupLine(
          label: 'Service Fee',
          amount: _convertFareAmount(fare.serviceFee, fare.currency),
        ));
      }
      if (_addOnsTotal > 0) {
        lines.add(FareBreakupLine(
          label: 'Seat, Baggage & Meals',
          amount: _convertFareAmount(_addOnsTotal, 'INR'),
        ));
      }
      if (_promoCodeApplied && _promoDiscountAmount > 0) {
        final d = '-${CurrencyConverter.format(_promoDiscountAmount, prefCurrency)}';
        lines.add(FareBreakupLine(
          label: 'Discounts',
          amount: d,
          subLabel: _appliedPromoCode,
          subAmount: d,
          isDiscount: true,
        ));
      }
      FareBreakupSheet.show(context, lines: lines, totalAmount: _getFinalTotalDisplay(fare));
    } else {
      final est = _convertFareAmount(
        double.tryParse(widget.totalPrice.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0,
        'INR',
      );
      lines.add(FareBreakupLine(
        label: 'Base Fare',
        amount: est,
        subLabel: '$pax $paxNoun',
        subAmount: est,
      ));
      FareBreakupSheet.show(context, lines: lines, totalAmount: est);
    }
  }

  /// The fare breakdown moves into a sheet behind the bottom bar's total —
  /// Figma has no inline breakdown card, but the numbers still need a home.
  // void _showFareBreakdownSheet(BuildContext context) {
  //   showModalBottomSheet<void>(
  //     context: context,
  //     backgroundColor: Colors.transparent,
  //     isScrollControlled: true,
  //     builder: (sheetContext) => SafeArea(
  //       top: false,
  //       child: Container(
  //         margin: EdgeInsets.all(context.w(12)),
  //         padding: EdgeInsets.all(context.w(4)),
  //         decoration: BoxDecoration(
  //           color: Colors.white,
  //           borderRadius: BorderRadius.circular(context.r(16)),
  //         ),
  //         child: SingleChildScrollView(child: _buildFareBreakdownCard(context)),
  //       ),
  //     ),
  //   );
  // }

  Widget _buildCheckListUnavailableBanner(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.gapMedium),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(context.w(10)),
        decoration: BoxDecoration(
          color: context.tBg(Color(0xffFFF7E6)),
          borderRadius: BorderRadius.circular(context.r(10)),
          border: Border.all(color: context.tLine(Color(0xffFACC15))),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: context.tFg(Color(0xffB45309)), size: context.w(14)),
            SizedBox(width: context.w(6)),
            Expanded(
              child: Text(
                "Couldn't verify required travel documents — showing default requirements.",
                style: TextStyle(color: context.tFg(Color(0xffB45309)), fontSize: context.fs(10), fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: _fetchTravelCheckList,
              child: Text('Retry', style: TextStyle(fontSize: context.fs(10), fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFareBreakdownCard(BuildContext context) {
    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final fare = route.fareQuoteData;

    if (fare == null) {
      return _buildErrorCard(
        context,
        'Could not load fare details. Using estimated price.',
      );
    }

    return GlassCard(borderRadius: BorderRadius.circular(8), child: Container(
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.tLine(_border)),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long, color: context.tFg(_blue), size: context.iconMedium),
              SizedBox(width: context.gapSmall),
              Text(
                'Fare Breakdown',
                style: TextStyle(
                  fontSize: context.titleMedium,
                  fontWeight: FontWeight.bold,
                  color: context.tFg(_navy),
                ),
              ),
            ],
          ),
          SizedBox(height: context.gapLarge),
          if (fare != null) ...[
            _fareRow(
              context,
              'Base Fare',
              _convertFareAmount(fare.baseFare, fare.currency),
            ),
            SizedBox(height: context.gapSmall),
            _fareRow(
              context,
              'Taxes & Fees',
              _convertFareAmount(fare.tax, fare.currency),
            ),
            if (fare.serviceFee > 0) ...[
              SizedBox(height: context.gapSmall),
              _fareRow(
                context,
                'Service Fee',
                _convertFareAmount(fare.serviceFee, fare.currency),
              ),
            ],
            if (_addOnsTotal > 0) ...[
              SizedBox(height: context.gapSmall),
              _fareRow(
                context,
                'Seat, Baggage & Meals',
                // widget.addOnsTotal is always INR (see field doc).
                _convertFareAmount(_addOnsTotal, 'INR'),
              ),
            ],
            if (_promoDiscountAmount > 0) ...[
              SizedBox(height: context.gapSmall),
              _fareRow(
                context,
                'Promo Discount',
                '- ${_getPreferredCurrencySymbol()}${_promoDiscountAmount.toStringAsFixed(2)}',
                isDiscount: true,
              ),
            ],
            Divider(height: context.gapLarge, color: context.tLine(Colors.grey.shade200)),
            _fareRow(
              context,
              'Total Fare',
              _getFinalTotalDisplay(fare),
              // _convertFareAmount(fare.total, fare.currency),
              isTotal: true,
            ),
          ] else ...[
            _fareRow(
              context,
              'Estimated Total',
              // totalPrice already arrives pre-formatted as "₹1,23,456" (see
              // detail_popup.dart's _formatAmount) — strip that back to a
              // number before converting/reformatting for the preferred
              // currency.
              _convertFareAmount(
                double.tryParse(widget.totalPrice.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0,
                'INR',
              ),
              isTotal: true,
            ),
            SizedBox(height: context.gapSmall),
            Text(
              '*Final price will be confirmed after booking',
              style: TextStyle(
                color: context.tFg(Colors.grey.shade600),
                fontSize: context.labelSmall,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    ));
  }

  Widget _fareRow(
      BuildContext context,
      String label,
      String value, {
        bool isTotal = false,
        bool isDiscount = false,
      }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? context.bodyLarge : context.bodyMedium,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            color: context.tFg(isDiscount ? Colors.green.shade700 : (isTotal ? _navy : Colors.grey.shade700)),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? context.bodyLarge : context.bodyMedium,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
            color: context.tFg(isDiscount ? Colors.green.shade700 : (isTotal ? _blue : _navy)),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard(BuildContext context, String message) {
    return Container(
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.orange.shade50),
        borderRadius: BorderRadius.circular(context.borderRadius),
        border: Border.all(color: context.tLine(Colors.orange.shade200)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: context.tFg(Colors.orange.shade700),
            size: context.iconMedium,
          ),
          SizedBox(width: context.gapMedium),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: context.tFg(Colors.orange.shade800),
                fontSize: context.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(context.w(10)),
      decoration: BoxDecoration(
        color: context.tBg(Color(0xFFFFF8E8)),
        borderRadius: BorderRadius.circular(context.borderRadius),
        border: Border.all(color: context.tLine(Colors.orange.shade200)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: context.tFg(Colors.orange.shade700),
            size: context.iconSmall,
          ),
          SizedBox(width: context.gapMedium),
          Expanded(
            child: Text(
              "Login to auto-fill traveller details and manage your bookings easily.",
              style: TextStyle(
                fontSize: context.fs(11),
                color: context.tFg(AppColors.subhead),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginSignupScreen()),
              );
            },
            child: Text("Login", style: TextStyle(color: context.tFg(AppColors.AppBlue), fontSize: context.fs(12),),),
          ),
        ],
      ),
    );
  }

  Future<void> _validateAndProceed() async {
    if (_formKey.currentState == null ||
        !_formKey.currentState!.validateForm()) {
      print('FlightBookingScreen: Validation failed');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in all required passenger details'),
        ),
      );
      return;
    }

    final route = _updatedRouteWithFareQuote ?? widget.routes.first;
    final sessionId = route.sessionId;
    if (sessionId == null || sessionId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking session expired. Please search again.')),
      );
      return;
    }

    final travellers = _formKey.currentState!.getAllTravellersData();
    final lead = travellers.first;
    final travellerNames = travellers
        .map((t) => '${t['title'] ?? ''} ${t['firstName'] ?? ''} ${t['lastName'] ?? ''}'.trim())
        .where((n) => n.isNotEmpty)
        .toList();

    // Validate infant ages: infants must be under 2 years on travel date.
    // Prefer the raw ISO departureTime from the route; fall back to departureDate.
    final rawDep = route.departureTime.isNotEmpty ? route.departureTime : (route.departureDate ?? '');
    final travelDateStr = rawDep;
    if (travelDateStr.isNotEmpty) {
      DateTime? travelDate;
      try { travelDate = DateTime.parse(travelDateStr.replaceFirst(' ', 'T')); } catch (_) {}
      if (travelDate != null) {
        for (final t in travellers) {
          if ((t['paxType'] ?? '').toString().toUpperCase() != 'INF') continue;
          final dobIso = _toIsoDate((t['dateOfBirth'] ?? '').toString());
          DateTime? dob;
          try { dob = DateTime.parse(dobIso); } catch (_) {}
          if (dob == null) continue;
          final age2 = DateTime(dob.year + 2, dob.month, dob.day);
          if (!travelDate.isBefore(age2)) {
            final name = '${t['firstName'] ?? ''} ${t['lastName'] ?? ''}'.trim();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Infant${name.isNotEmpty ? ' $name' : ''} will be 2 or older on the travel date. '
                      'Please book as a child (2–11 years).',
                ),
                duration: const Duration(seconds: 5),
              ),
            );
            return;
          }
        }
      }
    }

    // Seats / meals / baggage come next in the flow. SelectSeats and
    // SelectSSR must run before CreateItinerary, because they're what put
    // the add-on cost onto the server-side session that CreateItinerary
    // then prices — so the add-ons screen itself runs CreateItinerary (via
    // `_completeBooking`, passed in as `onProceed`) and pushes straight to
    // payment from its own context on Skip/Continue, instead of popping
    // back to this screen first.
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SeatAddonsScreen(
          route: route,
          totalPrice: widget.totalPrice,
          traceId: widget.traceId,
          resultIndex: widget.resultIndex,
          price: widget.price,
          travellerCount: _totalPax,
          adultCount: _paxSplit.adults,
          childCount: _paxSplit.children,
          infantCount: _paxSplit.infants,
          additionalLegs:
          widget.routes.length > 1 ? widget.routes.sublist(1) : const [],
          // The promo applied here has to survive the rest of the flow, or
          // the add-ons screen would quote the undiscounted fare again.
          promoCode: _appliedPromoCode,
          promoDiscountInInr: _promoDiscountInInr,
          onProceed: (addOnsContext, addOns) => _completeBooking(
            addOnsContext,
            route: route,
            sessionId: sessionId,
            lead: lead,
            travellers: travellers,
            travellerNames: travellerNames,
            addOns: addOns,
          ),
        ),
      ),
    );
  }

  /// Runs CreateItinerary with the traveller details collected on this
  /// screen plus the add-on total chosen on [SeatAddonsScreen], then pushes
  /// [AkFlightPaymentScreen] from [ctx] — [SeatAddonsScreen]'s own context —
  /// so Skip/Continue land on payment directly. This never routes back
  /// through [FlightBookingScreen]: on failure it simply leaves the user on
  /// the add-ons screen to retry.
  Future<void> _completeBooking(
      BuildContext ctx, {
        required FlightRouteSegment route,
        required String sessionId,
        required Map<String, dynamic> lead,
        required List<Map<String, dynamic>> travellers,
        required List<String> travellerNames,
        required AddOnsSummary addOns,
      }) async {
    if (!mounted) return;
    setState(() => _addOnsTotal = addOns.total);

    final contactInfo = AkContactInfoRequestEntity(
      title: (lead['title'] ?? 'Mr').toString(),
      fName: (lead['firstName'] ?? '').toString(),
      lName: (lead['lastName'] ?? '').toString(),
      mobile: (lead['mobileNumber'] ?? '').toString(),
      destMob: (lead['mobileNumber'] ?? '').toString(),
      phone: '',
      email: (lead['email'] ?? '').toString(),
      // CreateItinerary requires this shape to be present, not real values —
      // the traveller form doesn't collect address/state/city/pin today.
      address: 'NA',
      // ISO two-letter country code — distinct from MobileCountryCode/
      // DestMobCountryCode below, which are phone dialing-code prefixes.
      // Akbar rejects "+91" here with "Country code must be two letter".
      countryCode: 'IN',
      mobileCountryCode: '+91',
      destMobCountryCode: '+91',
      state: 'NA',
      city: 'NA',
      pin: '000000',
      gstCompanyName: '',
      gstTIN: '',
      gstMobile: '',
      gstEmail: '',
      updateProfile: false,
      isGuest: !_isLoggedIn(),
      saveGST: false,
    );

    String apiTitle(String title) => title == 'Master' ? 'Mstr' : title;

    final akTravellers = travellers
        .map((t) => AkTravellerRequestEntity(
      title: apiTitle((t['title'] ?? 'Mr').toString()),
      fName: (t['firstName'] ?? '').toString(),
      lName: (t['lastName'] ?? '').toString(),
      gender: _mapGender((t['gender'] ?? '').toString()),
      ptc: (t['paxType'] ?? 'ADT').toString().isEmpty
          ? 'ADT'
          : (t['paxType'] ?? 'ADT').toString(),
      dob: _toIsoDate((t['dateOfBirth'] ?? '').toString()),
      email: (t['email'] ?? '').toString(),
      pMobileNo: (t['mobileNumber'] ?? '').toString(),
      // The traveller form always collects these on an international
      // fare, and GetTravelCheckList marks them mandatory there, so
      // leaving them out of the payload failed CreateItinerary with
      // "Passenger details incomplete" before the booking even
      // reached the airline. Blank on domestic fares, where the
      // checklist asks for none of them.
      passportNo: (t['passportNumber'] ?? '').toString().trim(),
      nationality: (t['nationality'] ?? '').toString().trim(),
      visaType: (t['visaType'] ?? '').toString().trim(),
      pdoe: _toIsoDate((t['passportExpiry'] ?? '').toString().trim()),
      pdoi: _toIsoDate((t['passportIssueDate'] ?? '').toString().trim()),
      pli: (t['placeOfIssue'] ?? '').toString().trim(),
      panNo: (t['panNumber'] ?? '').toString().trim(),
    ))
        .toList();

    setState(() => _submittingItinerary = true);
    _itineraryRetried = false;

    final result = await _submitItinerary(sessionId, contactInfo, akTravellers, uiContext: ctx);

    if (!mounted) return;
    setState(() => _submittingItinerary = false);
    if (result == null || !ctx.mounted) return;

    // Add-ons → Review → Payment. The review screen is read-only and pushes
    // AkFlightPaymentScreen itself with these same arguments.
    Navigator.push(
      ctx,
      MaterialPageRoute(
        builder: (_) => AkTripReviewScreen(
          route: route,
          leadPassenger: lead,
          travellers: travellers,
          netAmount: result.grossAmount,
          additionalLegs: widget.routes.length > 1 ? widget.routes.sublist(1) : const [],
          travellerCount: _totalPax,
          travellerNames: travellerNames,
          addOns: addOns,
          promoCode: _appliedPromoCode,
          promoDiscountInInr: _promoDiscountInInr,
        ),
      ),
    );
  }

  /// Dispatches CreateItinerary and awaits its resolution. On
  /// `itinerary_changed`, shows a confirm dialog and retries exactly once
  /// (per the doc's caution that there's no built-in loop guard) before
  /// giving up and asking the user to tap Continue again.
  ///
  /// For DM (domestic multi-city) this calls CreateItinerary once per leg
  /// with SequenceID / RefTransactionID chaining and returns the first leg's
  /// result (which holds the session the subsequent legs reference).
  ///
  /// [uiContext] — when given — is used for the failure snackbar and the
  /// confirm dialog instead of this screen's own `context`, since by the
  /// time this runs the visible screen is [SeatAddonsScreen], not this one.
  Future<AkCreateItineraryEntity?> _submitItinerary(
      String sessionId,
      AkContactInfoRequestEntity contactInfo,
      List<AkTravellerRequestEntity> travellers, {
        BuildContext? uiContext,
      }) async {
    if (widget.fareType == 'DM' && widget.routes.length > 1) {
      return _submitDomesticMulticityItinerary(
        contactInfo,
        travellers,
        uiContext: uiContext,
      );
    }
    return _submitSingleItinerary(
      sessionId,
      contactInfo,
      travellers,
      uiContext: uiContext,
    );
  }

  /// DM CreateItinerary: single call to MultiCity/CreateItinerary/ — the
  /// backend handles per-leg SequenceID/RefTransactionID chaining internally.
  Future<AkCreateItineraryEntity?> _submitDomesticMulticityItinerary(
      AkContactInfoRequestEntity contactInfo,
      List<AkTravellerRequestEntity> travellers, {
        BuildContext? uiContext,
      }) async {
    final dmSessionId = widget.routes.first.sessionId ?? '';
    if (dmSessionId.isEmpty) {
      _showSnack(uiContext, 'Session expired. Please search again.');
      return null;
    }

    final requestModel = AkCreateItineraryRequestModel.fromEntity(
      AkCreateItineraryRequestEntity(
        sessionId: dmSessionId,
        contactInfo: contactInfo,
        travellers: travellers,
      ),
    );

    try {
      final dio = di.sl<Dio>();
      final response = await dio.post(
        Urls.multiCityCreateItinerary,
        data: requestModel.toJson(),
      );
      final data = response.data as Map<String, dynamic>;
      if (data['success'] != true) {
        _showSnack(uiContext, data['error']?.toString() ?? 'Could not confirm your itinerary. Please try again.');
        return null;
      }
      return AkCreateItineraryModel.fromJson(data);
    } on DioException catch (e) {
      final msg = e.response?.data?['error']?.toString() ?? e.message ?? 'Could not confirm your itinerary. Please try again.';
      _showSnack(uiContext, msg);
      return null;
    }
  }

  void _showSnack(BuildContext? ctx, String msg) {
    final feedbackContext = ctx ?? context;
    if (feedbackContext.mounted) {
      ScaffoldMessenger.of(feedbackContext).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  Future<AkCreateItineraryEntity?> _submitSingleItinerary(
      String sessionId,
      AkContactInfoRequestEntity contactInfo,
      List<AkTravellerRequestEntity> travellers, {
        int? sequenceId,
        String? refTransactionId,
        BuildContext? uiContext,
      }) async {
    final feedbackContext = uiContext ?? context;
    _createItineraryBloc.add(LoadAkCreateItineraryEvent(
      AkCreateItineraryRequestEntity(
        sessionId: sessionId,
        contactInfo: contactInfo,
        travellers: travellers,
        sequenceId: sequenceId,
        refTransactionId: refTransactionId,
      ),
    ));

    final state = await _createItineraryBloc.stream.firstWhere(
          (s) => s is AkCreateItineraryLoaded || s is AkCreateItineraryFailed,
    );

    if (state is AkCreateItineraryFailed) {
      if (feedbackContext.mounted) {
        final body = state.error.response?.data;
        String msg = 'Could not confirm your itinerary. Please try again.';
        if (body is Map) {
          final apiError = body['error']?.toString() ?? '';
          final details = body['details'];
          if (details is List && details.isNotEmpty) {
            msg = details.map((d) => d.toString()).join('\n');
          } else if (apiError.isNotEmpty) {
            msg = apiError;
          }
        }
        ScaffoldMessenger.of(feedbackContext).showSnackBar(
          SnackBar(
            content: Text(msg),
            duration: const Duration(seconds: 6),
          ),
        );
      }
      return null;
    }

    final data = (state as AkCreateItineraryLoaded).data;
    if (!data.itineraryChanged) return data;

    if (_itineraryRetried) {
      if (feedbackContext.mounted) {
        ScaffoldMessenger.of(feedbackContext).showSnackBar(
          const SnackBar(content: Text('Your itinerary keeps changing — please tap Continue again.')),
        );
      }
      return null;
    }

    if (!feedbackContext.mounted) return null;
    final accepted = await _confirmItineraryChange(data.grossAmount, uiContext: feedbackContext);
    if (!accepted) return null;

    _itineraryRetried = true;
    return _submitSingleItinerary(
      sessionId, contactInfo, travellers,
      sequenceId: sequenceId,
      refTransactionId: refTransactionId,
      uiContext: uiContext,
    );
  }

  Future<bool> _confirmItineraryChange(double newAmount, {BuildContext? uiContext}) async {
    final wantsToContinue = await showDialog<bool>(
      context: uiContext ?? context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Itinerary Updated'),
        content: Text(
          'Your total has changed to ${_convertFareAmount(newAmount, 'INR')}. Continue with this itinerary?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return wantsToContinue == true;
  }

  String _mapGender(String value) {
    final v = value.trim().toLowerCase();
    if (v.startsWith('f')) return 'F';
    if (v.startsWith('m')) return 'M';
    return 'O';
  }

  /// TravellerInformationSection stores DOB as "dd MMM yyyy" — CreateItinerary
  /// expects an ISO date ("yyyy-MM-dd").
  String _toIsoDate(String ddMmmYyyy) {
    if (ddMmmYyyy.isEmpty) return '';
    try {
      final parsed = DateFormat('dd MMM yyyy').parse(ddMmmYyyy);
      return DateFormat('yyyy-MM-dd').format(parsed);
    } catch (_) {
      return ddMmmYyyy;
    }
  }
}
