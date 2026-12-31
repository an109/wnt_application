class Urls {
  ///  India Based
  static const String _indiaBaseUrl = 'https://thewandernova.com/api/';
  // static const String _indiaBaseUrl = 'http://167.71.233.208:8032/api/';
  // static const String _indiaBaseUrl = 'http://192.168.1.25:8000/api/';
  static const String _indiaBasesUrl = 'https://thewandernova.com/api';
  // static const String _indiaBasesUrl = 'http://167.71.233.208:8032/api';
  // static const String _indiaBasesUrl = 'http://192.168.1.25:8000/api';


  ///  Dubai Based
  static const String _uaeBaseUrl = 'http://167.71.233.208:8002/api/';     /// >>>>>>> live
  // static const String _uaeBaseUrl = 'http://192.168.1.26:8000/api/';
  // static const String _uaeBaseUrl = 'http://167.71.233.208:8080/api/';
  static const String _uaeBasesUrl = 'http://167.71.233.208:8002/api';     /// >>>>>>> live
  // static const String _uaeBasesUrl = 'http://192.168.1.26:8000/api';
  // static const String _uaeBasesUrl = 'http://167.71.23334.208:8080/api';

  static String _selectedCountry = 'IN';

  static void setCountry(String isoCode) {
    _selectedCountry = isoCode;
  }

  /// True when the user picked UAE, i.e. the app is talking to [_uaeBaseUrl].
  static bool get isUae => _selectedCountry == 'AE';

  /// Website whose content (stories, routes, settings, heroes…) the app shows.
  /// Sent as the `domain` query parameter; the backend picks the matching
  /// site's content by it. UAE content lives under `ae.thewandernova.com`.
  static const String _indiaDomain = 'thewandernova.com';
  static const String _uaeDomain = 'ae.thewandernova.com';
  static String get domain => isUae ? _uaeDomain : _indiaDomain;

  /// Repairs a media URL the server built without its port.
  ///
  /// The UAE server sits behind a proxy that forwards the host without the
  /// port, so Django returns `http://167.71.233.208/media/…` (404) instead of
  /// `http://167.71.233.208:8002/media/…`. When a URL points at the API host
  /// with no port but the API itself uses one, the API's port is added.
  /// Anything else — India (no explicit port), other hosts — is unchanged.
  static String? mediaUrl(String? url) {
    if (url == null || url.isEmpty) return url;
    final api = Uri.parse(baseUrl);
    final uri = Uri.tryParse(url);
    if (uri == null || !api.hasPort || uri.hasPort) return url;
    if (uri.host != api.host || uri.scheme != api.scheme) return url;
    return uri.replace(port: api.port).toString();
  }

  // static String get baseUrl => _indiaBaseUrl;
  // static String get basesUrl => _indiaBasesUrl;

  static String get baseUrl =>
      _selectedCountry == 'AE' ? _uaeBaseUrl : _indiaBaseUrl;
  static String get basesUrl =>
      _selectedCountry == 'AE' ? _uaeBasesUrl : _indiaBasesUrl;

  // Thrisha AI chat service. Each country has its own Thrisha behind the
  // site's API prefix, the same paths the website uses:
  //   India → https://thewandernova.com/api/in/thrisha/v1/…
  //   UAE   → https://thewandernova.com/api/ae/thrisha/v1/…
  static const String _indiaTrishaUrl = 'https://thewandernova.com/api/in/thrisha';
  static const String _uaeTrishaUrl = 'https://thewandernova.com/api/ae/thrisha';
  static String get trishaBaseUrl => isUae ? _uaeTrishaUrl : _indiaTrishaUrl;
  // Local copy for testing:
  // static String get trishaBaseUrl => 'http://127.0.0.1:8090';
  /// Fallback when [trishaBaseUrl] is empty (old shared address).
  static const String trishaProductionUrl = 'https://thewandernova.com/thrisha';

  static String get airports => '$basesUrl/flights/airports';
  static String get flightSearch => '$basesUrl/akbar/ExpressSearch/';
  static String get multiCitySearch => '$basesUrl/akbar/MultiCity/Search/';
  static String get multiCityPoll => '$basesUrl/akbar/MultiCity/Poll/';
  static String get multiCitySmartPricer => '$basesUrl/akbar/MultiCity/SmartPricer/';
  static String get multiCityGetSPricer => '$basesUrl/akbar/MultiCity/GetSPricer/';
  static String get multiCityCreateItinerary => '$basesUrl/akbar/MultiCity/CreateItinerary/';
  static String get getExpSearch => '$basesUrl/akbar/GetExpSearch/';
  static String get flightInfo => '$basesUrl/akbar/FlightInfo/';
  static String get fareFamilyDetails => '$basesUrl/akbar/FareFamilyDetails/';
  static String get smartPricer => '$basesUrl/akbar/SmartPricer/';
  static String get getSPricer => '$basesUrl/akbar/GetSPricer/';
  static String get akFareRule => '$basesUrl/akbar/FareRule/';
  static String get acceptFareChange => '$basesUrl/akbar/AcceptFareChange/';
  static String get getTravelCheckList => '$basesUrl/akbar/GetTravelCheckList/';
  static String get createItinerary => '$basesUrl/akbar/CreateItinerary/';
  static String get startPay => '$basesUrl/akbar/StartPay/';
  static String get retrieveBooking => '$basesUrl/akbar/RetrieveBooking/';
  static String get akFlightCancel => '$basesUrl/akbar/Cancel/';
  static String get akSsr => '$basesUrl/akbar/SSR/';
  static String get akSelectSsr => '$basesUrl/akbar/SelectSSR/';
  static String get akSeatLayout => '$basesUrl/akbar/SeatLayout/';
  static String get akSelectSeats => '$basesUrl/akbar/SelectSeats/';
  static String get tboflightSearch => '$basesUrl/tbo/Search/';
  static String get fareRule => '$basesUrl/tbo/FareRule/';
  static String get fareQuote => '$basesUrl/tbo/FareQuote/';
  static String get googleAuth => '$basesUrl/auth/google/';
  static String get googleLogin => '$basesUrl/auth/google_login/';
  static String get appleAuth => '$basesUrl/auth/apple/';
  static String get resetPassword => '$basesUrl/auth/reset-password/';
  static String get ssr => '$basesUrl/tbo/SSR/';
  static String get book => '$basesUrl/tbo/Book/';
  static String get ticket => '$basesUrl/tbo/Ticket/';
  static String get getBookingDetails => '$basesUrl/tbo/GetBookingDetails/';
  /// The site this app belongs to, sent as X-Domain on the bank-offer calls the
  /// way the website does. Offers are kept per site; without this header the
  /// server only returns offers meant for every site, so an offer created for
  /// thewandernova.com never shows up in the app.
  static String get siteDomain => Uri.parse(baseUrl).host;

  static String get razorpayBankOffers =>
      '${baseUrl}payments/razorpay/offers/';
  static String get razorpayCreateOrder =>
      '${baseUrl}payments/razorpay/create-order/';
  static String get razorpayVerify => '${baseUrl}payments/razorpay/verify/';

  // ----- Nomod (UAE payment gateway) -----
  static String get nomodCreateCheckout =>
      '${baseUrl}payments/nomod/create-checkout/';
  static String get nomodVerify => '${baseUrl}payments/nomod/verify/';
  static String get nomodBankOffers => '${baseUrl}payments/nomod/offers/';
  static String nomodCheckoutStatus(String checkoutId) =>
      '${baseUrl}payments/nomod/status/$checkoutId/';


  // DIY holiday instalments go through OUR backend, exactly as the website
  // does: it owns the coupon rules, mints the order on our Razorpay account
  // and records the RazorpayTransaction / HolidayPackageBooking.
  static String get diyHolidayOrder =>
      '${baseUrl}payments/razorpay/diy-holiday/order/';
  static String get diyHolidayVerify =>
      '${baseUrl}payments/razorpay/diy-holiday/verify/';
  // Razorpay UPI QR for wallet top-ups (no order): create → poll status.
  // Not deployed on either server as of 2026-09-28 — confirm the final paths
  // with the backend (every other Razorpay route lives under payments/).
  static String get razorpayCreateQr => '${baseUrl}razorpay/create-qr-code/';
  static String razorpayQrStatus(String qrId) =>
      '${baseUrl}razorpay/qr-status/$qrId/';

  // ----- CCAvenue (hosted checkout) -----
  static String get ccavenueCreateCheckout =>
      '${baseUrl}payments/ccavenue/create-checkout/';
  static String ccavenueStatus(String orderId) =>
      '${baseUrl}payments/ccavenue/status/$orderId/';

  // ----- Server-side ticketing (payment-safe) -----
  static String get prepareTicket => '${basesUrl}/flights/prepare-ticket/';
  static String get finalizeTicket => '${basesUrl}/flights/finalize/';

  static const String ccavenueSuccessUrl =
      'https://wandernova.com/payment/success';
  static const String ccavenueFailureUrl =
      'https://wandernova.com/payment/failed';
  static String get hotelsByCity => '$basesUrl/tbo-hotel/hotels-by-city/';
  static String get hotelDetails => '$basesUrl/tbo-hotel/hotel-details/';
  static String get hotelPrebook => '$basesUrl/tbo-hotel/prebook/';
  static String get hotelBook => '$basesUrl/tbo-hotel/book/';
  static String get hotelBookingDetail =>
      '$basesUrl/tbo-hotel/booking-detail/';
  static String get hotelCancel => '$basesUrl/tbo-hotel/cancel/';
  static String get hotelHcnStatus => '$basesUrl/tbo-hotel/hcn-status/';
  static String get hotelBookings => '$basesUrl/tbo-hotel/bookings/';

  static String get hotelDestinationSearch =>
      '$basesUrl/tbo-hotel/destination-search/';
  static String get hotelCachedCountries =>
      '$basesUrl/tbo-hotel/cached-countries/';

  // ----- Akbar Hotels (new provider, replacing tbo-hotel search above) -----

  static String get akHotelAutosuggest =>
      '$basesUrl/akbar-hotels/autosuggest/';
  static String get akHotelSearchInit =>
      '$basesUrl/akbar-hotels/search/init/';
  static String akHotelResultContent(String searchId) =>
      '$basesUrl/akbar-hotels/search/result/$searchId/content/';
  static String akHotelResultRate(String searchId) =>
      '$basesUrl/akbar-hotels/search/result/$searchId/rate/';
  static String akHotelFilterData(String searchId) =>
      '$basesUrl/akbar-hotels/search/result/$searchId/filterdata/';
  static String akHotelRooms(String searchId, String hotelId) =>
      '$basesUrl/akbar-hotels/search/result/$searchId/$hotelId/rooms/';
  static String akHotelContent(String searchId, String hotelId) =>
      '$basesUrl/akbar-hotels/hotels/$searchId/$hotelId/content/';
  static String akHotelPrice(
      String searchId,
      String hotelId,
      String priceProvider,
      String recommendationId,
      ) =>
      '$basesUrl/akbar-hotels/search/$searchId/$hotelId/price/$priceProvider/$recommendationId/';
  static String get akHotelCreateItinerary =>
      '$basesUrl/akbar-hotels/create-itinerary/';
  static String get akHotelStartPay => '$basesUrl/akbar-hotels/start-pay/';
  static String get akHotelCancel => '$basesUrl/akbar-hotels/cancel-booking/';
  static String get akHotelRetrieveBooking =>
      '$basesUrl/akbar-hotels/retrieve-booking/';

  /// ----- Akbar Insurance (Trip Secure add-on on the flight booking flow) -----
  // Signature is the only JWT-protected call — it mints the Bearer token the
  // backend uses for every other insurance call. The provider credentials live
  // server-side in .env, so the client never sends them. The remaining three
  // are public (no auth), which is why guests can price a plan too.

  static String get insuranceSignature => '$basesUrl/akbar-insurance/Signature/';
  static String get insuranceProviderChecklist =>
      '$basesUrl/akbar-insurance/ProviderChecklist/';
  static String get insuranceQuotesListing =>
      '$basesUrl/akbar-insurance/QuotesListing/';
  static String get insurancePlanDetails =>
      '$basesUrl/akbar-insurance/PlanDetails/';
  // Step 5/7 — JWT required (WanderNova user token, attached automatically by
  // DioClient). Validates the traveller's ID document before a plan can be
  // paid for.
  static String get insuranceValidateKyc =>
      '$basesUrl/akbar-insurance/ValidateKYC/';
  // Step 6/7 — payment-gated: issues a real policy against WanderNova's
  // Akbar/Benzy agent balance. Never live-tested, same reason flight
  // Book/Ticket never is.
  static String get insuranceStartPay => '$basesUrl/akbar-insurance/StartPay/';
  // Step 7/7 — JWT required. Read-only lookup of a booked policy.
  static String get insuranceGetItinerary =>
      '$basesUrl/akbar-insurance/GetItinerary/';
  static String get insuranceBookings => '$basesUrl/akbar-insurance/bookings/';

  // ------------------------------------------------------------------------------

  static String get taxMargin => '$basesUrl/tax-margin/';
  static String get exclusiveDeals => '$basesUrl/exclusive-deals/';
  static String get transportSearch => '$basesUrl/transport/search/';
  static String tpollSearch(String searchId) =>
      '$basesUrl/transport/search/$searchId/poll/';
  static String transportSearchResult(String searchId, String resultId) {
    return '$basesUrl/transport/search/$searchId/$resultId/';
  }

  static String get transportReservations =>
      '$basesUrl/transport/reservations/';

  static String get popularsDestinations =>
      '$basesUrl/flights-popular-destinations/';
  static String get trendingRoutes => '$basesUrl/trending-routes/live/';
  static String get travelStories => '$basesUrl/travel-stories/';
  static String get footerSettings => '${baseUrl}settings/footer/';

  // ----- VISA -----
  static String get visaPopularDestinations =>
      '$basesUrl/visa-popular-destinations/';
  static String get visaDestinations =>
      '${baseUrl}visa-destination-page-content/';

  static String get visaEnquiry => '${baseUrl}visa-enquiry/';

  // ----- Main API -----
  static String get popularDestinations =>
      '$basesUrl/flights-popular-destinations/';

  // ----- Holidays -----
  static String get holidaysPopularDestinations =>
      '$basesUrl/holidays-popular-destinations/';
  // Saves a holiday package booking after a successful CCAvenue/wallet payment.
  static String get holidayBookings => '$basesUrl/holidays/bookings/';

  // Exchange rates, tried in order: our backend (ExchangeRate-API, cached
  // 6 h), ExchangeRate-API directly (same key the website uses), then the
  // keyless public feed as a last resort.
  static String get currencyRates => '$basesUrl/currency/rates/';
  static String get exchangeRatePrimary => '${currencyRates}?base=USD';
  static const String exchangeRateFallback =
      'https://v6.exchangerate-api.com/v6/d0b3edbb25befab9de9f4786/latest/USD';
  static const String exchangeRateLastResort = 'https://open.er-api.com/v6/latest/USD';

  static String get sendOtp => '$basesUrl/auth/send-otp/';
  static String get verifyOtp => '$basesUrl/auth/verify-otp/';
  static String get signup => '$basesUrl/auth/signup/';
  static String get login => '$basesUrl/auth/login/';
  static String get walletBalance => '$basesUrl/wallet/balance/';
  // User notification feed (wallet transaction / low-balance alerts).
  static String get walletNotifications => '$basesUrl/wallet/notifications/';
  static String get walletNotificationsMarkRead =>
      '$basesUrl/wallet/notifications/mark-read/';
  static String get walletNotificationPreferences =>
      '$basesUrl/wallet/notification-preferences/';

  // Push notifications (FCM): device token + offers the admin has pushed.
  static String get deviceRegister => '$basesUrl/devices/register/';
  static String get deviceUnregister => '$basesUrl/devices/unregister/';
  static String get pushNotifications => '$basesUrl/notifications/';
  static String get logout => '$basesUrl/auth/logout/';
  static String get tokenRefresh => '$basesUrl/auth/token/refresh/';
  static String get deleteAccount => '$basesUrl/auth/delete-account/';
  static String get userProfile => '$basesUrl/user/profile/';
  static String get updateUserProfile => '$basesUrl/user/profile/';
  // My Bookings ----
  static String get transportBookings => '$basesUrl/transport/bookings/';
  static String get hotelBookingsList => '$basesUrl/tbo-hotel/bookings/list/';
  static String get bookings => '$basesUrl/flights/bookings';
  static String get myRefunds => '$basesUrl/refunds/my/';
  static String get autoRefund => '$basesUrl/refunds/auto-refund/';
  static String get cancellationSettings => '$basesUrl/settings/cancellation/';

  // Visa Applications / Upcoming Trips
  static String get visaApplications => '$basesUrl/visa-applications/';
  static String get visaApplicationDetail => '$basesUrl/visa-applications/';
  // Marks a visa application as paid after a successful CCAvenue/wallet payment.
  static String visaCompletePayment(dynamic applicationId) =>
      '$basesUrl/visa-applications/$applicationId/complete-payment/';
  // Referral endpoint
  static String get userReferral => '$basesUrl/user/referral/';

  // Scratch & Win (mall QR campaign). Runs on the India backend only.
  static String get scratchMine => '$_indiaBasesUrl/scratch/mine/';
  static String get scratchRedeem => '$_indiaBasesUrl/scratch/redeem/';

  // ── Benefit programme ────────────────────────────────────────────────────
  // Signup credit, milestones, capped redemption and loyalty tiers. Every cap
  // is decided server-side; the app only renders what /quote/ returns.
  //
  // quote → hold → capture/release is the split-payment sequence. The hold is
  // what makes "₹500 benefit + ₹4,500 UPI" safe: the credit is reserved before
  // the gateway opens, and either captured on success or released on failure.
  static String get benefitSummary => '$basesUrl/benefits/summary/';
  static String get benefitClaim => '$basesUrl/benefits/claim/';
  static String get benefitQuote => '$basesUrl/benefits/quote/';
  static String get benefitHold => '$basesUrl/benefits/hold/';
  static String get benefitCapture => '$basesUrl/benefits/capture/';
  static String get benefitRelease => '$basesUrl/benefits/release/';
  static String get benefitLedger => '$basesUrl/benefits/ledger/';
  // New Loyalty Endpoint
  static String get userLoyalty => '$basesUrl/user/loyalty/';
  // Wallet Transactions endpoint
  static String get walletTransactions => '$basesUrl/wallet/transactions/';
  // Wallet add-money (creates pending wallet transaction + returns CCAvenue checkout URL)
  static String get walletAddMoney => '$basesUrl/wallet/add-money/';
  // Wallet verify payment (credits the wallet after a successful CCAvenue top-up)
  static String get walletVerifyPayment => '$basesUrl/wallet/verify-payment/';
  // Wallet debit for a booking — must succeed before StartPay / reservation
  // when the customer pays with their wallet balance.
  static String get walletPayBooking => '$basesUrl/wallet/pay-booking/';

  static String reservationPoll(String searchId) =>
      '$basesUrl/transport/reservations/$searchId/poll/';
  static String get holidayDestinations =>
      '$basesUrl/holidays-popular-destinations';

  // Saved travellers (Profile > Add Traveller)
  static String get travellers => '$basesUrl/travellers/';
  static String travellersByEmail(String email) =>
      '$travellers?user_email=$email';

  // Customer Support (Dashboard > Customer Support)
  static String get supportQuerySubmit => '$basesUrl/support-query/submit/';
}
