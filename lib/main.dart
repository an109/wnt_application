import 'dart:developer' as developer;
import 'common_widgets/safe_scaffold_messenger.dart';

import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:upgrader/upgrader.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/views/AKFlight_tui/presentation/bloc/akflight_Search_bloc.dart';
import 'package:wander_nova/views/AKFlights/presentation/bloc/AKFlights_bloc.dart';
import 'package:wander_nova/views/DeleteAccount/presentation/bloc/delete_account_bloc.dart';
import 'package:wander_nova/views/Exchange_rate/presentation/bloc/exchange_rate_bloc.dart';
import 'package:wander_nova/views/Exchange_rate/presentation/bloc/exchange_rate_event.dart';
import 'package:wander_nova/views/ExclusiveDeals/presentation/bloc/exclusive_deals_bloc.dart';
import 'package:wander_nova/views/Holiday_destination/presentation/bloc/holiday_destination_bloc.dart';
import 'package:wander_nova/views/LogOut/presentation/bloc/logout_bloc.dart';
import 'package:wander_nova/views/MainApi/presentation/bloc/general_setting_bloc.dart';
import 'package:wander_nova/views/MyBookings/Flights/presentation/bloc/FlightBookBloc.dart';
import 'package:wander_nova/views/MyBookings/Hotels/bloc/BookingListBloc.dart';
import 'package:wander_nova/views/MyBookings/Transport/bloc/MyBooking_bloc.dart';
import 'package:wander_nova/views/MyBookings/visa/bloc/VBloc.dart';
import 'package:wander_nova/views/Profile/presentation/bloc/profile_bloc.dart';
import 'package:wander_nova/views/ReferCode/presentation/bloc/referral_bloc.dart';
import 'package:wander_nova/views/ReferCredit/presentation/bloc/transaction_bloc.dart';
import 'package:wander_nova/views/TPoll_Search/presentation/bloc/TPoll_SearchBloc.dart';
import 'package:wander_nova/views/TReservation_poll/presentation/bloc/poll_bloc.dart';
import 'package:wander_nova/views/TResevation/presentation/bloc/TReservation_bloc.dart';
import 'package:wander_nova/views/TResult/presentation/bloc/TResult_bloc.dart';
import 'package:wander_nova/views/T_Search/presentation/bloc/T_SearchBloc.dart';
import 'package:wander_nova/views/T_location/presentation/bloc/T_locationBloc.dart';
import 'package:wander_nova/views/UpcomingTrips/presentation/bloc/upcomingTrip_bloc.dart';
import 'package:wander_nova/views/Verify_otp/presentation/bloc/verify_otp_bloc.dart';
import 'package:wander_nova/views/VisaApplication/presentation/bloc/visaBloc.dart';
import 'package:wander_nova/views/VisaDestination/presentation/bloc/visaDestin_bloc.dart';
import 'package:wander_nova/views/Visa_popularDestinaton/presentation/bloc/visa_destination_bloc.dart';
import 'package:wander_nova/views/WalletStatus/presentation/bloc/loyalty_bloc.dart';
import 'package:wander_nova/views/flight_popularDestination/presentation/bloc/destination_bloc.dart';
import 'package:wander_nova/views/footer/presentation/bloc/footer_setting_bloc.dart';
import 'package:wander_nova/views/login/presentation/bloc/login_bloc.dart';
import 'package:wander_nova/views/signup/presentation/bloc/signup_bloc.dart';
import 'package:wander_nova/views/splash/splash_screen.dart';
import 'package:wander_nova/views/Hotel_Booking/presentation/bloc/hotel_booking_bloc.dart';
import 'package:wander_nova/views/Hotel_Details/presentation/bloc/hotel_details_bloc.dart';
import 'package:wander_nova/views/Hotel_api/presentation/bloc/hotel_bloc.dart';
import 'package:wander_nova/views/airport/presentation/bloc/airport_bloc.dart';
import 'package:wander_nova/views/auth/presentation/bloc/auth_bloc.dart';
import 'package:wander_nova/views/countries/presentation/bloc/country_bloc.dart';
import 'package:wander_nova/views/fare_quote/presentation/bloc/fare_quote_bloc.dart';
import 'package:wander_nova/views/fare_rule/presentation/bloc/fare_rule_bloc.dart';
import 'package:wander_nova/views/flight_destination/presentation/bloc/destination_bloc.dart';
import 'package:wander_nova/views/flight_search/presentation/bloc/flight_search_bloc.dart';
import 'package:wander_nova/views/flight_ssr/presentation/bloc/ssr_bloc.dart';
import 'package:wander_nova/views/travel_stories/presentation/bloc/travel_stories_bloc.dart';
import 'package:wander_nova/views/trending_route/presentation/bloc/trending_routes_bloc.dart';
import 'package:wander_nova/views/wallet/presentation/bloc/wallet_bloc.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'core/constants/urls.dart';
import 'core/resources/app_palette.dart';
import 'core/services/theme_controller.dart';
import 'core/services/app_update_service.dart';
import 'core/services/exchange_rate_service.dart';
import 'core/services/push_notification_service.dart';
import 'common_widgets/currency_scope.dart';
import 'core/utils/route_observer.dart';
import 'views/Send_otp/presentation/bloc/send_otp_bloc.dart';
import 'injection_container.dart' as di;
import 'injection_container.dart';

// Single instance so app rebuilds don't re-check the store or re-show the popup.
final Upgrader _upgrader = Upgrader(
  durationUntilAlertAgain: const Duration(days: 1),
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Compile the liquid-glass shaders up front so the bottom nav is glass on
  // its first frame instead of briefly frosted.
  await LiquidGlassShaders.ensureLoaded();
  // Config comes from google-services.json / GoogleService-Info.plist.
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  // Restore the selected country before DI so Urls and DioClient use the right server.
  {
    final prefs = await SharedPreferences.getInstance();
    final savedCountry = prefs.getString('selected_country');
    if (savedCountry != null) {
      Urls.setCountry(savedCountry);
    }
  }

  await ThemeController.load();

  await di.initializeDependencies();
  // A session from the other country's server would make every request
  // fail with 401 there, so sign out locally if the country changed.
  await di.sl<PreferencesManager>().dropSessionFromOtherBackend();

  // Last known rates are kept so prices still convert offline; they are
  // refreshed in the background.
  await ExchangeRateService.initializeUserCurrency();
  if (sl.isRegistered<ExchangeRateBloc>()) {
    sl<ExchangeRateBloc>().add(const FetchExchangeRates());
  }
  developer.log('', name: '');
  runApp(const MyApp());
  // Fire-and-forget after the first frame; never blocks startup.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    AppUpdateService.start();
  });
  // After runApp so the permission prompt never delays the first frame.
  PushNotificationService.instance.init();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of the application.
  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => di.sl<AirportBloc>()),
        BlocProvider(create: (_) => di.sl<AuthBloc>()),
        BlocProvider(create: (_) => di.sl<FlightSearchBloc>()),
        BlocProvider(create: (_) => di.sl<FareRuleBloc>()),
        BlocProvider(create: (_) => di.sl<FareQuoteBloc>()),
        BlocProvider(create: (_) => di.sl<SsrBloc>()),
        BlocProvider(create: (_) => di.sl<CountryBloc>()),
        BlocProvider(create: (_) => di.sl<DestinationBloc>()),
        BlocProvider(create: (_) => di.sl<HotelBloc>()),
        BlocProvider(create: (_) => di.sl<HotelDetailsBloc>()),
        BlocProvider(create: (_) => di.sl<HotelBookingBloc>()),
        BlocProvider(create: (_) => di.sl<ExclusiveDealsBloc>()),
        BlocProvider(create: (_) => di.sl<T_locationBloc>()),
        BlocProvider(create: (_) => di.sl<TransportSearchBloc>()),
        BlocProvider(create: (_) => di.sl<TpollSearchBloc>()),
        BlocProvider(create: (_) => di.sl<TransportResultBloc>()),
        BlocProvider(create: (_) => di.sl<TransportReservationBloc>()),
        BlocProvider(create: (_) => di.sl<PopularDestinationBloc>()),
        BlocProvider(create: (_) => di.sl<TrendingRoutesBloc>()),
        BlocProvider(create: (_) => di.sl<TravelStoriesBloc>()),
        BlocProvider(create: (_) => di.sl<VisaPopularDestinationBloc>()),
        BlocProvider(create: (_) => di.sl<FooterSettingsBloc>()),
        BlocProvider(create: (_) => di.sl<VisaDestinationBloc>()),
        BlocProvider(create: (_) => di.sl<GeneralSettingsBloc>()),
        BlocProvider(create: (_) => di.sl<HolidayBloc>()),
        BlocProvider(create: (_) => di.sl<ExchangeRateBloc>()),
        BlocProvider(create: (_) => di.sl<SendOtpBloc>()),
        BlocProvider(create: (_) => di.sl<VerifyOtpBloc>()),
        BlocProvider(create: (_) => di.sl<SignupBloc>()),
        BlocProvider(create: (_) => di.sl<LoginBloc>()),
        BlocProvider(create: (_) => di.sl<WalletBloc>()),
        BlocProvider(create: (_) => di.sl<LogoutBloc>()),
        BlocProvider(create: (_) => di.sl<ProfileBloc>()),
        BlocProvider(create: (_) => di.sl<MyBookingBloc>()),
        BlocProvider(create: (_) => di.sl<UpcomingTripBloc>()),
        BlocProvider(create: (_) => di.sl<ReferralBloc>()),
        BlocProvider(create: (_) => di.sl<LoyaltyBloc>()),
        BlocProvider(create: (_) => di.sl<TransactionBloc>()),
        BlocProvider(create: (_) => di.sl<HotelBookingListBloc>()),
        BlocProvider(create: (_) => di.sl<ReservationPollBloc>()),
        BlocProvider(create: (_) => di.sl<VisaApplicationBloc>()),
        BlocProvider(create: (_) => di.sl<VApplicationBloc>()),
        BlocProvider(create: (_) => di.sl<FlightBookBloc>()),
        BlocProvider(create: (_) => di.sl<DeleteAccountBloc>()),
        BlocProvider(create: (_) => di.sl<AkFlightSearchBloc>()),
        BlocProvider(create: (_) => di.sl<AkflightsBloc>()),
      ],

      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeController.mode,
        builder: (context, themeMode, _) => MaterialApp(
        navigatorKey: PushNotificationService.navigatorKey,
        debugShowCheckedModeBanner: false,
        title: 'WanderNova',
        navigatorObservers: [appRouteObserver],
        // CurrencyScope: prices redraw when the currency or rates change.
        // UpgradeAlert: store update popup on Android and iOS.
        builder: (context, child) {
          // SafeScaffoldMessenger: no snackbar shows raw API errors or
          // supplier names (see ApiError.sanitize).
          final app = SafeScaffoldMessenger(
            child: CurrencyScope(child: ResponsiveAppWrapper(child: child)),
          );
          return UpgradeAlert(
            navigatorKey: PushNotificationService.navigatorKey,
            upgrader: _upgrader,
            child: app,
          );
        },
        theme: ThemeData(
          // primarySwatch: Colors.blue,
          //   textTheme: GoogleFonts.poppinsTextTheme(),
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF0066CB),
            primary: const Color(0xFF0066CB),
            secondary: const Color(0xFFFF6600),
          ),
          scaffoldBackgroundColor: const Color(0xFFFFFFFF),
          // 'Dirham' supplies the UAE Dirham sign (U+20C3) that system fonts lack.
          fontFamilyFallback: const ['Dirham'],
          // Built from a plain ThemeData (not Theme.of(context)) so its
          // TextStyles have inherit: true like the dark theme's — otherwise
          // the light↔dark switch animation throws "Failed to interpolate
          // TextStyles with different inherit values".
          textTheme: GoogleFonts.manropeTextTheme(
                  ThemeData(useMaterial3: true).textTheme)
              .apply(fontFamilyFallback: const ['Dirham']),
          extensions: const [AppPalette.light],
        ),
        darkTheme: _glassBlackTheme(),
        themeMode: themeMode,
        home: const SplashScreen(),
      ),
      ),
    );
  }
}

/// Dark theme ("glass black"). Only used when the user turns on dark mode;
/// the light theme above is unchanged.
ThemeData _glassBlackTheme() {
  const p = AppPalette.dark;
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0066CB),
      brightness: Brightness.dark,
      primary: const Color(0xFF3D9BFF),
      secondary: const Color(0xFFFF6600),
      surface: p.surface,
      onSurface: p.text,
    ),
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    dividerColor: p.divider,
    fontFamilyFallback: const ['Dirham'],
    extensions: const [AppPalette.dark],
  );
  return base.copyWith(
    textTheme: GoogleFonts.manropeTextTheme(base.textTheme)
        .apply(fontFamilyFallback: const ['Dirham']),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.text,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: p.divider),
  );
}
