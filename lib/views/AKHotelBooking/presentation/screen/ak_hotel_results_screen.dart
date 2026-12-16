import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:wander_nova/UI_helper/currency_converter.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/injection_container.dart';
import '../../../../common_widgets/hotel_loading_indicator.dart';
import '../../../../core/error/data_state.dart';
import '../../../../core/resources/app_colours.dart';
import '../../../../core/utils/storage/shared_preference.dart';
import '../../../Hotel_api/domain/entities/hotel_ui_entity.dart';
import '../../../AKHotelDetailContent/domain/entity/AKHotelDetailContent_entity.dart';
import '../../../AKHotelDetailContent/domain/usecase/AKHotelDetailContent_usecase.dart';
import '../../../AKHotelResultContent/domain/entity/AKHotelResultContent_entity.dart';
import '../../../AKHotelResultContent/domain/usecase/AKHotelResultContent_usecase.dart';
import '../../../AKHotelResultRate/domain/entity/AKHotelResultRate_entity.dart';
import '../../../AKHotelResultRate/domain/usecase/AKHotelResultRate_usecase.dart';
import '../../../AKHotelAutosuggest/domain/entity/AKHotelAutosuggest_entity.dart';
import '../../../AKHotelSearchInit/domain/entity/AKHotelSearchInit_entity.dart';
import '../widgets/ak_hotel_bottom_bar.dart';
import '../widgets/ak_hotel_client_filters.dart';
import '../widgets/ak_hotel_collections_section.dart';
import '../widgets/ak_hotel_recommended_card.dart';
import '../widgets/ak_hotel_section_card.dart';
import '../widgets/ak_hotel_sort_sheet.dart';
import '../widgets/ak_hotel_top_bar.dart';
import '../../../TrishaAI/presentation/screen/trisha_chat_screen.dart';
import '../../../Hotel/section/exclusive_deals/hotel_search_card.dart';
import 'ak_hotel_detail_screen.dart';
import 'ak_hotel_filter_screen.dart';
import 'ak_hotel_view_all_screen.dart';

/// Results screen for the Akbar Hotels flow: Content (static hotel info)
/// and Rate (pricing) are independent, slower-resolving providers, so both
/// are fetched in parallel and merged by hotel id as each poll comes back —
/// a hotel only becomes a visible card once it has both. Reuses the
/// existing [HotelUiModel] presentational model from Hotel_api (only the
/// data source is new); rendered as horizontal-scroll "Match" /
/// "Recommended Hotel" / "Near by" sections of [AkHotelSectionCard]s, each
/// with its own "View all" into [AkHotelViewAllScreen].
class AkHotelResultsScreen extends StatefulWidget {
  final String searchId;
  final String searchTracingKey;
  final String locationName;
  /// The exact Autosuggest location the user picked to reach this screen —
  /// kept (not just [locationName]) so a "Recently Viewed" hotel from this
  /// search can later re-run a fresh Search Init for the same destination
  /// (see [_recordRecentlyViewed]) without re-resolving it by name.
  final AkHotelLocationEntity location;
  final String checkIn;
  final String checkOut;
  final int adults;
  final int children;
  final String nationality;
  /// The exact per-room adults/children/childAges the user searched with —
  /// the authoritative source of occupancy for the whole booking chain
  /// (threaded down to [AkHotelPriceConfirmScreen] so guest forms don't have
  /// to reverse-engineer how the Rooms API echoes/collapses occupancy).
  final List<AkHotelSearchInitRoomEntity> rooms;

  /// True only when the user actually searched for a specific hotel by
  /// name (Autosuggest's `type: "hotel"` — see [AkHotelLocationEntity]),
  /// not a city/region/area. Drives whether the "Match Result" section
  /// (and its loading skeleton) shows at all — a plain location search has
  /// no "hotel you searched for" to match against.
  final bool searchedByHotelName;

  const AkHotelResultsScreen({
    super.key,
    required this.searchId,
    required this.searchTracingKey,
    required this.locationName,
    required this.location,
    required this.checkIn,
    required this.checkOut,
    required this.adults,
    required this.children,
    required this.nationality,
    required this.rooms,
    required this.searchedByHotelName,
  });

  @override
  State<AkHotelResultsScreen> createState() => _AkHotelResultsScreenState();
}

class _AkHotelResultsScreenState extends State<AkHotelResultsScreen> {
  static const _blue = AppColors.AppBlue;
  static const _pageBg = AppColors.white;
  static const _maxRatePolls = 12;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _disposed = false;
  // Purely additive, client-side "Sort" from the new bottom bar — reorders
  // whatever's already been fetched/filtered/searched, never re-queries.
  AkHotelSortOption? _sortOption;

  final Map<String, AkHotelContentItemEntity> _contentById = {};

  final Map<String, AkHotelContentItemEntity> _curatedById = {};
  final Map<String, AkHotelRateItemEntity> _rateById = {};

  final Map<String, String> _backfilledImages = {};
  final Set<String> _imageBackfillAttempted = {};
  String _currency = 'INR';
  String _locationName = '';
  int _contentTotal = 0;
  bool _contentLoading = false;
  bool _rateCompleted = false;
  bool _initialLoading = true;
  String? _error;
  int _ratePollCount = 0;
  bool _rateTimedOut = false;
  bool _ratePollingActive = false;
  int _rateTotal = 0;

  bool _isFilterApplied = false;
  Map<String, dynamic> _activeFilters = {};

  bool _matchSearchInProgress = false;

  // Anchors the full Near by vertical list (always rendered below the
  // Collections section — see _buildNearbyExpandedList) so "Near by"'s
  // "View more" can scroll straight to it instead of navigating away.
  final GlobalKey _nearbyExpandedKey = GlobalKey();

  static const _maxAutoContentPages = 6;

  @override
  void initState() {
    super.initState();
    _locationName = widget.locationName;
    _scrollController.addListener(_onScroll);
    _autoLoadContentUntilMerged().then((_) async {
      if (widget.searchedByHotelName) await _autoLoadContentForMatch();
      _scheduleLoadMoreCheck();
    });
    _pollRate();
    CurrencyConverter.currencyListenable.addListener(_onCurrencyChanged);
  }

  @override
  void dispose() {
    _disposed = true;
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    CurrencyConverter.currencyListenable.removeListener(_onCurrencyChanged);
    super.dispose();
  }

  void _onCurrencyChanged() {
    if (mounted) {
      setState(_markDataChanged);
    }
  }

  void _retrySearch() {
    setState(() {
      _markDataChanged();
      _error = null;
      _rateTimedOut = false;
      _ratePollCount = 0;
    });
    if (_contentById.isEmpty) {
      _autoLoadContentUntilMerged().then((_) async {
        if (widget.searchedByHotelName) await _autoLoadContentForMatch();
        _scheduleLoadMoreCheck();
      });
    // } else if (widget.searchedByHotelName && _matchedHotels.isEmpty) {
    } else if (widget.searchedByHotelName && !_searchedHotelLoaded) {
      _autoLoadContentForMatch().then((_) => _scheduleLoadMoreCheck());
    } else {
      _contentExhausted = false;
      _scheduleLoadMoreCheck();
    }
    if (!_rateCompleted) _pollRate();
  }

  /// Content and Rate rarely price the same hotels on their first page —
  /// they're independent, differently-ordered providers ("the two sets
  /// barely overlap at first"). This keeps auto-pulling Content pages
  /// (bounded, so it can't runaway) until something merges, content is
  /// exhausted, or Rate finishes — purely so the first section has
  /// *something* to show as fast as possible. See [_autoLoadContentForMatch]
  /// for the follow-up phase that keeps looking specifically for the hotel
  /// the user searched for.
  Future<void> _autoLoadContentUntilMerged() async {
    int pagesLoaded = 0;
    int noProgressCount = 0;
    while (!_disposed && mounted && pagesLoaded < _maxAutoContentPages) {
      await _loadNextContentPage();
      pagesLoaded++;
      if (_disposed || !mounted) return;
      if (_lastContentPageFailed) return;
      if (_mergedHotels.isNotEmpty) return;
      if (_error != null) return;
      if (_contentTotal > 0 && _contentById.length >= _contentTotal) return;
      if (_rateCompleted) return;
      if (_contentById.length == _lastContentSizeBefore) {
        noProgressCount++;
        if (noProgressCount >= 2) return;
      } else {
        noProgressCount = 0;
      }
      await Future.delayed(const Duration(milliseconds: 150));
    }
  }

  /// Runs right after [_autoLoadContentUntilMerged] settles. That first pass
  /// stops the instant *anything* merges — usually a "Near by"/"Recommended"
  /// hotel, since the property the user actually searched for often only
  /// shows up in a later page's `curatedHotels` (see
  /// AkHotelResultContentEntity.curatedHotels). Left alone, "Match" would
  /// then only ever appear whenever the user happened to scroll far enough
  /// to ask for another page — popping in and reflowing everything already
  /// on screen long after the other sections had settled. This keeps
  /// quietly paging a little further, purely to give that match a real
  /// chance to turn up. Bounded and self-stopping: most searches (a plain
  /// city, not a specific property) have no match at all, so this must not
  /// keep paging forever hunting for one that was never coming.
  Future<void> _autoLoadContentForMatch() async {
    if (_disposed || !mounted) return;
    // if (_matchedHotels.isNotEmpty) return;
    if (_searchedHotelLoaded) return;
    setState(() => _matchSearchInProgress = true);
    try {
      // const maxExtraPages = 4;
      // 4 more pages of 50 only ever reached the first ~250-550 hotels, but
      // Content lists the whole area (Kochi: 2,055 hotels) and the searched
      // hotel is often far down it ("Zostel Kochi (Fort Kochi)" was #641), so
      // it never showed. Page in big chunks like the web frontend does
      // (runAkbarHotelSearch: 1000-hotel pages, up to 8000) until it turns up.
      const maxExtraPages = 8;
      const matchPageSize = 1000;
      int extraPagesLoaded = 0;
      while (!_disposed &&
          mounted &&
          extraPagesLoaded < maxExtraPages &&
          // _matchedHotels.isEmpty &&
          !_searchedHotelLoaded &&
          _error == null &&
          !_lastContentPageFailed &&
          !(_contentTotal > 0 && _contentById.length >= _contentTotal)) {
        // await _loadNextContentPage();
        await _loadNextContentPage(limit: matchPageSize);
        extraPagesLoaded++;
        if (_disposed || !mounted) return;
        await Future.delayed(const Duration(milliseconds: 150));
      }
    } finally {
      if (mounted) setState(() => _matchSearchInProgress = false);
    }
  }

  // ---- Load more on scroll ------------------------------------------------
  // A hotel is only listed once it has BOTH Content (name/photos) and a Rate
  // (price). Rate prices the whole destination (Goa: ~1000 hotels) but
  // Content is paged, so more Content pages are pulled as the user nears the
  // bottom of the list (via the ScrollPosition), instead of all at once.

  /// Start loading the next page once fewer than this many pixels of
  /// content remain below the viewport.
  static const double _loadMoreThreshold = 1200;
  static const int _scrollPageSize = 200;

  bool _loadingMore = false;
  bool _contentExhausted = false;

  bool get _hasMoreContent =>
      !_contentExhausted &&
      !(_contentTotal > 0 && _contentById.length >= _contentTotal);

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition pos = _scrollController.position;
    if (pos.extentAfter < _loadMoreThreshold) _loadMoreOnScroll();
  }

  /// After a load (or the first paint), the list may still be too short to
  /// scroll at all, so no scroll event would ever fire — check once the
  /// frame is laid out and keep loading if the bottom is already in reach.
  void _scheduleLoadMoreCheck() {
    if (_disposed || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !mounted || !_scrollController.hasClients) return;
      _onScroll();
    });
  }

  Future<void> _loadMoreOnScroll() async {
    if (_loadingMore || _disposed || !mounted) return;
    if (!_hasMoreContent || _error != null) return;
    if (_contentLoading) return; // initial/match loader still running
    setState(() => _loadingMore = true);
    try {
      // A Content page often contains few hotels Rate has priced, so keep
      // pulling (bounded) until the visible list actually grows a bit.
      final before = _restHotels.length;
      int pages = 0;
      while (!_disposed && mounted && pages < 5 && _hasMoreContent) {
        // Another loader grabbed the slot — let it finish; its own
        // completion schedules the next check.
        if (_contentLoading) break;
        await _loadNextContentPage(limit: _scrollPageSize);
        pages++;
        if (_disposed || !mounted || _lastContentPageFailed) return;
        if (_contentById.length == _lastContentSizeBefore) {
          _contentExhausted = true;
          break;
        }
        if (_restHotels.length - before >= 20) break;
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
    _scheduleLoadMoreCheck();
  }

  bool _lastContentPageFailed = false;
  int _lastContentSizeBefore = 0;

  Future<void> _loadNextContentPage({int limit = 50}) async {
    if (_disposed || !mounted || _contentLoading) return;
    setState(() => _contentLoading = true);
    _lastContentPageFailed = false;
    _lastContentSizeBefore = _contentById.length;

    final offset = _contentById.isEmpty ? -1 : _contentById.length;
    final result = await sl<AkHotelResultContentUseCase>().call(
      AkHotelResultContentRequestEntity(
        searchId: widget.searchId,
        searchTracingKey: widget.searchTracingKey,
        // limit: 50,
        limit: limit,
        offset: offset,
      ),
    );

    if (_disposed || !mounted) return;

    if (result is DataSuccess<AkHotelResultContentEntity>) {
      final data = result.data!;
      for (final h in data.hotels) {
        _contentById[h.id] = h;
      }
      for (final h in data.curatedHotels) {
        if (!_contentById.containsKey(h.id)) _curatedById[h.id] = h;
      }
      setState(() {
        _markDataChanged();
        _contentTotal = data.total;
        if (data.locationName.isNotEmpty) _locationName = data.locationName;
        _contentLoading = false;
        _initialLoading = false;
      });
    } else {
      _lastContentPageFailed = true;
      setState(() {
        _contentLoading = false;
        _initialLoading = false;
        if (_contentById.isEmpty) _error = 'Could not load hotels. Please try again.';
      });
    }
  }

  Future<void> _pollRate() async {
    if (_disposed || !mounted) return;
    setState(() {
      _markDataChanged();
      _ratePollingActive = true;
    });
    int emptyPollStreak = 0;
    while (!_disposed && mounted && !_rateCompleted && _ratePollCount < _maxRatePolls) {
      _ratePollCount++;
      final result = await sl<AkHotelResultRateUseCase>().call(
        AkHotelResultRateRequestEntity(searchId: widget.searchId, searchTracingKey: widget.searchTracingKey),
      );

      if (_disposed || !mounted) return;

      if (result is DataSuccess<AkHotelResultRateEntity>) {
        final data = result.data!;
        for (final h in data.hotels) {
          _rateById[h.id] = h;
        }
        if (data.hotels.isEmpty) {
          emptyPollStreak++;
        } else {
          emptyPollStreak = 0;
        }
        setState(() {
          _markDataChanged();
          _currency = data.currency.isNotEmpty ? data.currency : _currency;
          if (data.total > _rateTotal) _rateTotal = data.total;
          _rateCompleted = data.isCompleted;
          _initialLoading = false;
        });
        // Backend is responding but never returning hotels — stop early.
        if (emptyPollStreak >= 4) break;
      } else {
        break;
      }

      if (!_rateCompleted) {
        final delay = _ratePollCount <= 4
            ? const Duration(seconds: 2)
            : const Duration(seconds: 4);
        await Future.delayed(delay);
      }
    }

    if (mounted && !_rateCompleted && _ratePollCount >= _maxRatePolls) {
      setState(() {
        _markDataChanged();
        _rateTimedOut = true;
      });
    }
    if (mounted) {
      setState(() {
        _markDataChanged(); // pending cards' "Fetching price…" text changes
        _ratePollingActive = false;
      });
    }
  }

  /// True if [hotelName] looks like the place/hotel the user actually typed
  /// into the destination field ([AkHotelResultsScreen.locationName],
  /// e.g. "Zostel Kochi"). Deliberately loose (substring, either direction,
  /// case-insensitive) so a slightly different capitalisation/suffix
  /// between what Autosuggest returned and what Content names the hotel
  /// still counts as a match. A generic city search (locationName == "Kochi")
  /// essentially never matches a hotel's own name, so this only ever kicks
  /// in for a property-style search — it doesn't reorder a normal city list.
  // bool _matchesSearchedName(String hotelName) {
  //   final target = widget.locationName.trim().toLowerCase();
  //   final name = hotelName.trim().toLowerCase();
  //   if (target.isEmpty || name.isEmpty) return false;
  //   return name.contains(target) || target.contains(name);
  // }
  // locationName is the Autosuggest *fullName* ("Zostel Kochi (Fort Kochi),
  // Kochi, Kerala, IN"), so a hotel merely named after the city could match
  // it. Name matching now uses the hotel's own Autosuggest name; the
  // primary match is by id (see [_isSearchedHotel]).
  bool _matchesSearchedName(String hotelName) {
    if (!widget.searchedByHotelName) return false;
    final target = (widget.location.name.isNotEmpty
            ? widget.location.name
            : widget.locationName)
        .trim()
        .toLowerCase();
    final name = hotelName.trim().toLowerCase();
    if (target.isEmpty || name.isEmpty) return false;
    return name.contains(target) || target.contains(name);
  }

  /// Autosuggest's `referenceId` for a hotel-type pick is that hotel's
  /// Content/Rate `id` (e.g. "Zostel Kochi (Fort Kochi)": referenceId
  /// 15218872 == content id 15218872) — the same id the web frontend pins
  /// the searched hotel by (HotelsResult.jsx, hotelCode match).
  String get _searchedHotelId =>
      widget.searchedByHotelName ? (widget.location.referenceId ?? '').trim() : '';

  /// The searched-for hotel: matched by id first, by name as a fallback.
  bool _isSearchedHotel(AkHotelContentItemEntity c) {
    final id = _searchedHotelId;
    if (id.isNotEmpty && c.id == id) return true;
    return _matchesSearchedName(c.name);
  }

  /// Whether the searched hotel's content has been loaded yet (priced or
  /// not) — cheap, builds no UI models.
  bool get _searchedHotelLoaded {
    final id = _searchedHotelId;
    if (id.isNotEmpty &&
        (_contentById.containsKey(id) || _curatedById.containsKey(id))) {
      return true;
    }
    return _curatedById.values.any(_isSearchedHotel) ||
        _contentById.values.any(_isSearchedHotel);
  }

  /// Queues a one-shot Hotel Content fetch to backfill [item]'s missing
  /// photo — a cheap no-op the instant it already has a heroImage/images, so
  /// it only ever fetches for the ones that genuinely need it (which is
  /// *every* curatedHotels row, see AkHotelContentItemModel.fromCuratedJson,
  /// and occasionally a plain `hotels` row Content itself sent with no
  /// photo). Called from [_buildSection]'s itemBuilder, i.e. only for a
  /// hotel whose card actually gets built (the visible carousel window plus
  /// Flutter's own cache-ahead) — NOT from [_matchedHotels]/[_restHotels],
  /// which run many times per build and would otherwise queue a Content
  /// call for every photo-less hotel across every section (Match, Near by,
  /// Recommended) the instant the screen renders, most of them still
  /// off-screen. Safe to call during build either way: it only ever mutates
  /// state, if at all, from the post-frame callback, never synchronously.
  void _scheduleImageBackfill(AkHotelContentItemEntity item) {
    if (item.heroImage.isNotEmpty || item.images.isNotEmpty) return;
    if (_backfilledImages.containsKey(item.id)) return;
    if (!_imageBackfillAttempted.add(item.id)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _backfillHotelImage(item.id));
  }

  /// Looks up the raw Content entity behind a [HotelUiModel] (by its
  /// [HotelUiModel.hotelCode], the same id both maps are keyed by) so
  /// [_buildSection] can schedule a backfill per-card without needing its
  /// own copy of the Content data.
  void _scheduleImageBackfillForHotel(String hotelCode) {
    final item = _curatedById[hotelCode] ?? _contentById[hotelCode];
    if (item != null) _scheduleImageBackfill(item);
  }

  Future<void> _backfillHotelImage(String hotelId) async {
    if (!mounted) return;
    // Best-effort — Hotel Content wants the priced provider, but a curated
    // match that hasn't been priced yet has none. Per the API's own
    // behaviour, a wrong/missing provider still gets served *some*
    // provider's content rather than failing outright, so an empty string
    // here is safe, not a guaranteed miss.
    final priceProvider = _rateById[hotelId]?.provider ?? '';
    final result = await sl<AkHotelDetailContentUseCase>().call(
      AkHotelDetailContentRequestEntity(
        searchId: widget.searchId,
        hotelId: hotelId,
        priceProvider: priceProvider,
      ),
    );
    if (!mounted) return;
    if (result is DataSuccess<AkHotelDetailContentEntity>) {
      final data = result.data!;
      final image = data.heroImage.isNotEmpty
          ? data.heroImage
          : (data.images.isNotEmpty ? data.images.first : '');
      if (image.isNotEmpty) {
        setState(() {
          _markDataChanged();
          _backfilledImages[hotelId] = image;
        });
      }
    }
    // A failure here just leaves the card on its placeholder — already
    // recorded in _imageBackfillAttempted, so it won't retry every rebuild.
  }

  /// [AkHotelContentItemEntity.heroImage]/[images], with a backfilled photo
  /// (see [_scheduleImageBackfill]) taking priority once one arrives.
  String _resolveImage(AkHotelContentItemEntity c) {
    final backfilled = _backfilledImages[c.id];
    if (backfilled != null) return backfilled;
    return c.heroImage.isNotEmpty ? c.heroImage : (c.images.isNotEmpty ? c.images.first : '');
  }

  /// The hotel(s) the user actually searched for (see
  /// [_matchesSearchedName]'s doc comment — this only ever kicks in for a
  /// property-style search, e.g. "Zostel Kochi"). Surfaced on its own as the
  /// results screen's "Match" section.
  List<HotelUiModel> get _matchedHotels {
    _ensureHotelLists();
    return _cachedMatched!;
  }

  List<HotelUiModel> get _restHotels {
    _ensureHotelLists();
    return _cachedRest!;
  }

  // The hotel lists used to be rebuilt from scratch (every card, 3 currency
  // conversions each — and every conversion JSON-decodes the cached rates)
  // several times per build, on every rate poll / content page / photo
  // backfill. That was the stutter while loading. They're now built once per
  // data change and reused until [_dataVersion] or the currency changes.
  int _dataVersion = 0;
  int _cachedVersion = -1;
  String _cachedCurrency = '';
  List<HotelUiModel>? _cachedMatched;
  List<HotelUiModel>? _cachedRest;

  /// Call (inside setState) whenever the content/rate/image data changes.
  void _markDataChanged() => _dataVersion++;

  void _ensureHotelLists() {
    final currency = CurrencyConverter.getPreferredCurrency();
    if (_cachedMatched != null &&
        _cachedVersion == _dataVersion &&
        _cachedCurrency == currency) {
      return;
    }
    // One conversion factor for the whole pass instead of one JSON decode
    // per amount.
    final fx = CurrencyConverter.convert(
      amount: 1,
      fromCurrency: _currency,
      toCurrency: currency,
    );
    _cachedMatched = _buildMatchedHotels(fx);
    _cachedRest = _buildRestHotels(fx);
    _cachedVersion = _dataVersion;
    _cachedCurrency = currency;
  }

  List<HotelUiModel> _buildMatchedHotels(double fx) {
    final matched = <HotelUiModel>[];
    for (final entry in _curatedById.entries) {
      // if (!_matchesSearchedName(entry.value.name)) continue;
      if (!_isSearchedHotel(entry.value)) continue;
      final rate = _rateById[entry.key];
      // Backfill is scheduled lazily from _buildSection's itemBuilder now
      // (only for cards actually built), not here — this getter runs many
      // times per build (see _mergedHotels' callers), so scheduling it here
      // fired a Content call for every matching hotel on every build,
      // whether or not its card ever rendered.
      matched.add(rate == null ? _toPendingUiModel(entry.value) : _toUiModel(entry.value, rate, fx: fx));
    }
    for (final entry in _contentById.entries) {
      // final rate = _rateById[entry.key];
      // if (rate == null) continue;
      // if (!_matchesSearchedName(entry.value.name)) continue;
      // matched.add(_toUiModel(entry.value, rate));
      if (!_isSearchedHotel(entry.value)) continue;
      // The searched hotel is shown even before (or without) a price, like
      // the curated match above — otherwise a hotel Rate hasn't priced
      // simply never appears in "Match Result".
      final rate = _rateById[entry.key];
      matched.add(rate == null ? _toPendingUiModel(entry.value) : _toUiModel(entry.value, rate, fx: fx));
    }
    return matched;
  }

  /// Every other loaded hotel — i.e. [_mergedHotels] minus [_matchedHotels].
  List<HotelUiModel> _buildRestHotels(double fx) {
    final rest = <HotelUiModel>[];
    for (final entry in _curatedById.entries) {
      // if (_matchesSearchedName(entry.value.name)) continue;
      if (_isSearchedHotel(entry.value)) continue;
      final rate = _rateById[entry.key];
      if (rate == null) continue;
      rest.add(_toUiModel(entry.value, rate, fx: fx));
    }
    for (final entry in _contentById.entries) {
      final rate = _rateById[entry.key];
      if (rate == null) continue;
      // if (_matchesSearchedName(entry.value.name)) continue;
      if (_isSearchedHotel(entry.value)) continue;
      rest.add(_toUiModel(entry.value, rate, fx: fx));
    }
    return rest;
  }

  /// [_matchedHotels] followed by [_restHotels] — kept as a single getter
  /// (same shape as before this screen grew separate "Match"/"Recommended
  /// Hotel"/"Near by" sections) since the loading/error/empty-state and
  /// pagination checks below only ever care about the combined count.
  List<HotelUiModel> get _mergedHotels => [..._matchedHotels, ..._restHotels];

  /// Same client-side filtering the old tbo-hotel listing screen applied
  /// (min/max price, star rating, amenities) — extended to also honor the
  /// drawer's Refundable/meal-plan fields since that data is available here
  /// (the old TBO screen sent those to the backend instead; this flow has
  /// no server-side hotel filter wired up yet, so everything is client-side).
  List<HotelUiModel> _applyFilters(List<HotelUiModel> hotels) =>
      applyAkHotelClientFilters(hotels, _activeFilters);

  void _onFiltersApplied(Map<String, dynamic> filters) {
    setState(() {
      _isFilterApplied = true;
      _activeFilters = filters;
    });
  }

  void _onClearFilters() {
    setState(() {
      _isFilterApplied = false;
      _activeFilters = {};
    });
  }

  /// Replaces the old [HotelFilterDrawer] with a full screen (Figma
  /// reference) — same `onFiltersApplied`/`onClearFilters` contract, so
  /// nothing about how filtering actually works changes, only how it's
  /// opened. [_mergedHotels] (every hotel loaded so far, before the active
  /// filters narrow it) backs the real per-option counts the screen shows.
  void _openFilterScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AkHotelFilterScreen(
          initialFilters: _activeFilters,
          hotels: _mergedHotels,
          onApply: _onFiltersApplied,
          onClear: _onClearFilters,
        ),
      ),
    );
  }

  // HotelUiModel _toUiModel(AkHotelContentItemEntity c, AkHotelRateItemEntity r) {
  //   final image = _resolveImage(c);
  //   return HotelUiModel(
  //     image: image,
  //     hotelName: c.name,
  //     address: c.address,
  //     price: '${CurrencyConverter.getSymbol(_currency)}${r.total.toStringAsFixed(0)}',
  //     numericPrice: r.total,
  //     taxes: '${CurrencyConverter.getSymbol(_currency)}${r.taxes.toStringAsFixed(0)}',
  //     rating: c.starRating.round().clamp(0, 5),
  //     roomInfo: '',
  //     description: '',
  //     images: c.images,
  //     currency: _currency,
  //     originalPrice: r.baseRate,
  //     hotelCode: c.id,
  //     bookingCode: r.provider,
  //     isRefundable: r.isRefundable,
  //     mealType: r.freeBreakfast ? 'Breakfast Included' : '',
  //     facilities: c.facilities.map((f) => f.name).toList(),
  //     cityName: _locationName,
  //     countryName: c.countryCode,
  //   );
  // }
  HotelUiModel _toUiModel(AkHotelContentItemEntity c, AkHotelRateItemEntity r, {double? fx}) {
    final image = _resolveImage(c);
    // Get current currency from CurrencyConverter
    final currentCurrency = CurrencyConverter.getPreferredCurrency();
    // [fx] (_currency → currentCurrency, worked out once per list build)
    // replaces a JSON decode of the cached rates for every amount below.
    double conv(double amount) => fx != null
        ? amount * fx
        : CurrencyConverter.convert(
            amount: amount,
            fromCurrency: _currency,
            toCurrency: currentCurrency,
          );

    // Convert price from _currency to currentCurrency
    // final convertedPrice = CurrencyConverter.convert(
    //   amount: r.total,
    //   fromCurrency: _currency,
    //   toCurrency: currentCurrency,
    // );
    final convertedPrice = conv(r.total);

    return HotelUiModel(
      image: image,
      hotelName: c.name,
      address: c.address,
      price: CurrencyConverter.format(convertedPrice, currentCurrency),
      numericPrice: convertedPrice,
      taxes: CurrencyConverter.format(conv(r.taxes), currentCurrency),
      rating: c.starRating.round().clamp(0, 5),
      reviewRating: c.reviewRating,
      reviewCount: c.reviewCount,
      roomInfo: '',
      description: '',
      images: c.images,
      currency: currentCurrency, // Store converted currency
      originalPrice: conv(r.baseRate),
      hotelCode: c.id,
      bookingCode: r.provider,
      isRefundable: r.isRefundable,
      mealType: r.freeBreakfast ? 'Breakfast Included' : '',
      facilities: c.facilities.map((f) => f.name).toList(),
      cityName: _locationName,
      countryName: c.countryCode,
      lat: c.lat,
      long: c.long,
    );
  }

  HotelUiModel _toPendingUiModel(AkHotelContentItemEntity c) {
    final image = _resolveImage(c);
    return HotelUiModel(
      image: image,
      hotelName: c.name,
      address: c.address,
      // price: _rateTimedOut ? 'Price unavailable' : 'Fetching price…',
      // Once Rate has stopped without pricing it, the hotel has no rooms for
      // these dates — don't keep saying "Fetching".
      price: (_rateTimedOut || _rateCompleted || !_ratePollingActive)
          ? 'Price unavailable'
          : 'Fetching price…',
      numericPrice: 0,
      taxes: '',
      rating: c.starRating.round().clamp(0, 5),
      reviewRating: c.reviewRating,
      reviewCount: c.reviewCount,
      roomInfo: '',
      description: '',
      images: c.images,
      currency: _currency,
      originalPrice: 0,
      hotelCode: c.id,
      bookingCode: '',
      isRefundable: false,
      mealType: '',
      facilities: c.facilities.map((f) => f.name).toList(),
      cityName: _locationName,
      countryName: c.countryCode,
      lat: c.lat,
      long: c.long,
    );
  }

  void _navigateToDetail(HotelUiModel hotel) {
    if (hotel.bookingCode.isEmpty) {
      final rateDone = _rateTimedOut || _rateCompleted || !_ratePollingActive;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // content: Text('Still fetching live pricing for this hotel — try again in a moment.'),
          content: Text(rateDone
              ? 'Rooms are not available at this hotel for the selected dates.'
              : 'Still fetching live pricing for this hotel — try again in a moment.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    _recordRecentlyViewed(hotel);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AkHotelDetailScreen(
          searchId: widget.searchId,
          searchTracingKey: widget.searchTracingKey,
          hotelId: hotel.hotelCode,
          hotelName: hotel.hotelName,
          priceProvider: hotel.bookingCode,
          checkIn: widget.checkIn,
          checkOut: widget.checkOut,
          adults: widget.adults,
          children: widget.children,
          nationality: widget.nationality,
          rooms: widget.rooms,
          fallbackImages: [
            if (hotel.image.isNotEmpty) hotel.image,
            ...hotel.images,
          ],
        ),
      ),
    );
  }

  /// Fire-and-forget local write powering the Hotel home screen's real
  /// "Recently Viewed" section — never blocks or affects navigation. Also
  /// carries enough of the original destination + occupancy (never the
  /// dates — those are always re-picked fresh) for
  /// `HotelRecentlyViewedSection` to re-run a brand new Search Init for the
  /// same place when this hotel is tapped again later, instead of just
  /// telling the user to search again themselves.
  void _recordRecentlyViewed(HotelUiModel hotel) {
    sl<PreferencesManager>().addRecentlyViewedHotel({
      'hotelCode': hotel.hotelCode,
      'hotelName': hotel.hotelName,
      'image': hotel.image,
      'images': hotel.images,
      'address': hotel.address,
      'cityName': hotel.cityName,
      'price': hotel.price,
      'rating': hotel.rating,
      'reviewRating': hotel.reviewRating,
      'reviewCount': hotel.reviewCount,
      'location': {
        'id': widget.location.id,
        'name': widget.location.name,
        'fullName': widget.location.fullName,
        'type': widget.location.type,
        'state': widget.location.state,
        'country': widget.location.country,
        'referenceId': widget.location.referenceId,
        'lat': widget.location.lat,
        'long': widget.location.long,
      },
      'nationality': widget.nationality,
      'rooms': widget.rooms
          .map((r) => {'adults': r.adults, 'children': r.children, 'childAges': r.childAges})
          .toList(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: context.tPage(_pageBg),
      body: Column(
        children: [
          AkHotelTopBar(
            locationName: _locationName,
            checkIn: widget.checkIn,
            checkOut: widget.checkOut,
            adults: widget.adults,
            children: widget.children,
            roomCount: widget.rooms.length,
            onBack: () => Navigator.of(context).maybePop(),
            onEdit: () => HotelSearchCard.showAsDrawer(context),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: _buildFilterBadge(),
    );
  }

  Widget? _buildFilterBadge() {
    if (!_isFilterApplied) return null;
    return FloatingActionButton.small(
      onPressed: _onClearFilters,
      backgroundColor: context.tBg(_blue),
      tooltip: 'Clear filters',
      child: Icon(Icons.filter_alt, size: context.iconSmall, color: context.tFg(Colors.white)),
    );
  }

  Widget _buildBody() {
    if (_initialLoading) {
      return const HotelLoadingIndicator();
    }

    final allMerged = _mergedHotels;

    if (_error != null && allMerged.isEmpty) {
      return Center(
        child: Padding(
          padding: context.horizontalPadding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: context.iconLarge * 2, color: context.tFg(Colors.grey.shade400)),
              SizedBox(height: context.gapLarge),
              Text(_error!, textAlign: TextAlign.center),
              SizedBox(height: context.gapLarge),
              ElevatedButton(onPressed: _retrySearch, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final hotels = _applyFilters(allMerged);

    if (allMerged.isEmpty) {
      if (_rateTimedOut) {
        return Center(
          child: Padding(
            padding: context.horizontalPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.hourglass_disabled_outlined, size: context.iconLarge * 2, color: context.tFg(Colors.grey.shade400)),
                SizedBox(height: context.gapLarge),
                Text(
                  'This search is taking longer than usual to price any hotels.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.tFg(Colors.grey.shade700), fontSize: context.bodyMedium),
                ),
                SizedBox(height: context.gapLarge),
                ElevatedButton(onPressed: _retrySearch, child: const Text('Retry')),
              ],
            ),
          ),
        );
      }
      return const HotelLoadingIndicator();
    }

    if (hotels.isEmpty) {
      return Center(
        child: Padding(
          padding: context.horizontalPadding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.filter_alt_off_outlined, size: context.iconLarge * 2, color: context.tFg(Colors.grey.shade400)),
              SizedBox(height: context.gapLarge),
              Text(
                'No hotels match your filters',
                style: TextStyle(fontSize: context.titleLarge, fontWeight: FontWeight.w600, color: context.tFg(Colors.grey.shade800)),
              ),
              SizedBox(height: context.gapLarge),
              ElevatedButton(onPressed: _onClearFilters, child: const Text('Clear Filters')),
            ],
          ),
        ),
      );
    }

    // The sectioned layout below re-derives matched/rest separately (same
    // _applyFilters pipeline `hotels` above already ran, just kept apart) so
    // "Match" and "Near by" can be rendered as their own rows.
    final matchedSection = _applyFilters(_matchedHotels);
    final restSection = _applyFilters(_restHotels);
    final recommendedSection = restSection.where((h) => h.rating == 5).toList();

    final sortedMatched = applyAkHotelSort(matchedSection, _sortOption);
    final sortedRecommended = applyAkHotelSort(recommendedSection, _sortOption);
    final sortedNearby = applyAkHotelSort(restSection, _sortOption);

    // Same top-rated hotels already on screen, just laid out as a photo
    // mosaic instead of a strip — never a separate/static data source.
    // Sorted by rating *before* filtering for a photo (rather than after) so
    // the backfill below can prioritise the actual best candidates.
    final collectionCandidates = [...sortedMatched, ...sortedRecommended, ...sortedNearby]
      ..sort((a, b) => b.rating.compareTo(a.rating));
    // A hotel only gets its photo backfilled (see _scheduleImageBackfill) once
    // some *other* section's card happens to render it — e.g. "Near by"'s
    // horizontal strip only builds the cards currently scrolled into view.
    // A photo-less top candidate that never happens to be scrolled to would
    // otherwise sit excluded from Collections forever, even once every other
    // section has loaded. Proactively requesting it here for the best few
    // candidates (well above minHotelsRequired, so a few empty backfills
    // still leave enough) is what actually makes Collections show up
    // reliably instead of only when the pool of other cards coincidentally
    // includes 4 already-photographed hotels.
    const collectionCandidatePool = 12;
    for (final h in collectionCandidates.take(collectionCandidatePool)) {
      _scheduleImageBackfillForHotel(h.hotelCode);
    }
    final collectionHotels = <String, HotelUiModel>{};
    for (final h in collectionCandidates) {
      if (h.image.isEmpty && h.images.isEmpty) continue;
      collectionHotels.putIfAbsent(h.hotelCode, () => h);
    }
    final sortedCollections = collectionHotels.values.toList();

    return Stack(
      children: [
        ListView(
          controller: _scrollController,
          physics: context.scrollPhysics,
          padding: EdgeInsets.only(top: context.gapMedium, bottom: context.h(110)),
          children: [
            _buildResultCountHeader(shown: hotels.length),
            // Match Result only ever means something for a property-style
            // search ("Zostel Kochi") — a plain city/location search has no
            // "hotel you searched for" to match against, so neither the
            // section nor its loading skeleton show at all for one.
            if (widget.searchedByHotelName) ...[
              if (sortedMatched.isNotEmpty)
                _buildSection(title: 'Match Result', hotels: sortedMatched, showViewAll: false)
              // Keep showing "still looking" for as long as there's any real
              // chance a match still turns up — not just while
              // _autoLoadContentForMatch itself is actively paging. A hotel
              // whose *name* already matched can already be sitting in
              // _contentById/_curatedById waiting on Rate (which polls on its
              // own schedule, independent of the content search and often
              // takes far longer) — ending the skeleton the moment the
              // content search gives up made it vanish and then have the
              // real card pop in later, unannounced, once Rate finally priced
              // it. Gated on _ratePollingActive rather than !_rateCompleted so
              // this stops the moment Rate actually gives up polling (timeout
              // or a transient failure), instead of shimmering forever any
              // time Rate never reaches a literal "completed" status.
              else if (_matchSearchInProgress || _ratePollingActive)
                _buildMatchSkeletonSection(),
              SizedBox(height: context.h(6)),
            ],
            if (sortedNearby.isNotEmpty)
              _buildSection(
                title: 'Near by',
                hotels: sortedNearby,
                // "View more" scrolls down to the full list that's already
                // rendered below Collections (see _buildNearbyExpandedList)
                // instead of navigating to a separate screen.
                onViewAll: () => _scrollToNearbyExpandedList(),
                viewAllLabel: 'View more',
              ),
            SizedBox(height: context.h(6)),
            if (sortedRecommended.isNotEmpty)
              _buildSection(
                title: 'Recommended Hotel',
                hotels: sortedRecommended,
                rowHeight: 85,
                cardBuilder: (hotel) => AkHotelRecommendedCard(hotel: hotel, onTap: () => _navigateToDetail(hotel)),
              ),
            SizedBox(height: context.h(6)),
            AkHotelCollectionsSection(
              hotels: sortedCollections.take(AkHotelCollectionsSection.minHotelsRequired).toList(),
              onSelect: _navigateToDetail,
            ),
            // if (sortedNearby.isNotEmpty) _buildNearbyExpandedList(sortedNearby),
            // One ListView child per card (not one big Column) so only the
            // cards on screen are built — the Column built every near-by
            // hotel, and queued a photo fetch for each, on every rebuild.
            if (sortedNearby.isNotEmpty) ..._buildNearbyExpandedItems(sortedNearby),
            if (_loadingMore || (_hasMoreContent && _contentLoading))
              Padding(
                padding: EdgeInsets.symmetric(vertical: context.gapLarge),
                child: Center(
                  child: SizedBox(
                    width: context.iconMedium,
                    height: context.iconMedium,
                    child: CircularProgressIndicator(strokeWidth: 2, color: context.tFg(_blue)),
                  ),
                ),
              ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AkHotelBottomBar(
            sortActive: _sortOption != null,
            filterActive: _isFilterApplied,
            onMapTap: () => _enterMapView([...sortedMatched, ...sortedRecommended, ...sortedNearby]),
            onSortTap: () => showAkHotelSortSheet(
              context: context,
              current: _sortOption,
              onSelected: (option) => setState(() => _sortOption = option),
            ),
            onFilterTap: _openFilterScreen,
            onAiTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TrishaChatScreen()),
            ),
          ),
        ),
      ],
    );
  }

  /// One "Title ... View all" row + its horizontal-scroll strip of
  /// [AkHotelSectionCard]s. "View all" only shows up once there's actually
  /// more to see than the strip's own preview. Defaults to navigating into
  /// [AkHotelViewAllScreen]; pass [onViewAll] (as "Near by" does) to do
  /// something else instead, e.g. expand inline on this same screen.
  Widget _buildSection({
    required String title,
    required List<HotelUiModel> hotels,
    bool showViewAll = true,
    double rowHeight = 240,
    Widget Function(HotelUiModel hotel)? cardBuilder,
    VoidCallback? onViewAll,
    String viewAllLabel = 'View all',
  }) {
    if (hotels.isEmpty) return const SizedBox.shrink();
    final viewAllVisible = showViewAll && hotels.length > 4;
    final buildCard = cardBuilder ?? (hotel) => AkHotelSectionCard(hotel: hotel, onTap: () => _navigateToDetail(hotel));

    return Padding(
      padding: EdgeInsets.only(bottom: context.gapMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.gapLarge),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.fs(18), fontWeight: FontWeight.w600, color: context.tFg(AppColors.navy)),
                  ),
                ),
                if (viewAllVisible)
                  GestureDetector(
                    onTap: onViewAll ?? () => _openViewAll(title, hotels),
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          viewAllLabel,
                          style: TextStyle(fontSize: context.fs(11), fontWeight: FontWeight.w600, color: context.tFg(AppColors.AppBlue)),
                        ),
                        Icon(Icons.chevron_right_rounded, size: context.w(15), color: context.tFg(AppColors.AppBlue)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: context.gapLarge),
          SizedBox(
            height: context.h(rowHeight),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: context.gapLarge),
              itemCount: hotels.length,
              separatorBuilder: (_, __) => SizedBox(width: context.gapMedium),
              itemBuilder: (context, index) {
                final hotel = hotels[index];
                // Only a card ListView.separated actually builds (visible +
                // Flutter's own cache-ahead) ever queues a backfill — see
                // _scheduleImageBackfill's doc comment for why this moved
                // here instead of the _matchedHotels/_restHotels getters.
                _scheduleImageBackfillForHotel(hotel.hotelCode);
                return buildCard(hotel);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// "Near by"'s View all, expanded — every near-by hotel as a full-width
  /// vertical list under the Collections section, instead of navigating
  /// into [AkHotelViewAllScreen]. Rendered as a plain [Column]: the page's
  /// own outer [ListView] already provides the vertical scroll, so this
  /// doesn't need (and must not have) a scrollable of its own.
  // ignore: unused_element
  Widget _buildNearbyExpandedList(List<HotelUiModel> hotels) {
    return Padding(
      key: _nearbyExpandedKey,
      padding: EdgeInsets.fromLTRB(context.gapLarge, context.h(6), context.gapLarge, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'All Near by Hotels',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: context.fs(18), fontWeight: FontWeight.w600, color: context.tFg(AppColors.navy)),
          ),
          SizedBox(height: context.gapLarge),
          for (final hotel in hotels) ...[
            Builder(builder: (context) {
              // Only a card that's actually about to render should queue an
              // image backfill — matches _buildSection's itemBuilder.
              _scheduleImageBackfillForHotel(hotel.hotelCode);
              // AkHotelSectionCard bottom-anchors its rating/price row with
              // Expanded, which needs a bounded height from its parent — the
              // horizontal strip and the View All grid both already supply
              // that (SizedBox/grid cell); a plain vertical Column doesn't,
              // so it must be given one explicitly here or the card's
              // internal Expanded has nothing bounded to expand into.
              return SizedBox(
                height: context.h(340),
                width: double.infinity,
                child: AkHotelSectionCard(hotel: hotel, onTap: () => _navigateToDetail(hotel), width: null),
              );
            }),
            SizedBox(height: context.gapMedium),
          ],
        ],
      ),
    );
  }

  /// [_buildNearbyExpandedList], split into separate rows for the page's
  /// outer [ListView] so it builds them lazily. Same header, card, height
  /// and spacing as before.
  /// Total properties for this search: Rate's own `total` (what the web
  /// shows, e.g. "999 properties"), falling back to how many it has priced
  /// so far, then to Content's total.
  int get _totalProperties {
    if (_rateTotal > 0) return _rateTotal;
    if (_rateById.isNotEmpty) return _rateById.length;
    return _contentTotal;
  }

  Widget _buildResultCountHeader({required int shown}) {
    final total = _totalProperties;
    if (total <= 0) return const SizedBox.shrink();
    String plural(int n) => n == 1 ? 'property' : 'properties';
    String label;
    String? sub;
    if (widget.searchedByHotelName) {
      // Property-style search ("Zostel Kochi"): the total is the hotels
      // *around* it, so name the searched hotel and count the rest in its
      // city (2nd part of "Zostel Kochi (Fort Kochi), Kochi, Kerala, IN").
      final hotelName = widget.location.name.isNotEmpty
          ? widget.location.name
          : _locationName.split(',').first.trim();
      final parts = widget.location.fullName.split(',');
      final city = parts.length > 1 ? parts[1].trim() : '';
      final inCity = city.isNotEmpty ? ' in $city' : '';
      final found = _matchedHotels.any((h) => h.numericPrice > 0);
      final stillSearching = _matchSearchInProgress || _ratePollingActive;
      final others = (total - (found ? 1 : 0)).clamp(0, total);

      label = (found || stillSearching)
          ? 'Results for $hotelName'
          : '$hotelName isn\'t available for these dates';
      sub = _isFilterApplied
          ? '$shown match your filters'
          : found
              ? '+ $others more ${plural(others)}$inCity'
              : '$total ${stillSearching ? '' : 'other '}${plural(total)}$inCity';
    } else {
      final place = _locationName.split(',').first.trim();
      label = '$total ${plural(total)}${place.isNotEmpty ? ' in $place' : ''}';
      sub = _isFilterApplied
          ? '$shown match your filters'
          : (shown < total ? 'Showing $shown · scroll for more' : null);
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(context.gapLarge, 0, context.gapLarge, context.gapMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w600, color: context.tFg(AppColors.navy)),
          ),
          if (sub != null)
            Text(
              sub,
              style: TextStyle(fontSize: context.fs(10), color: context.tFg(Colors.grey.shade600)),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildNearbyExpandedItems(List<HotelUiModel> hotels) {
    return [
      Padding(
        key: _nearbyExpandedKey,
        padding: EdgeInsets.fromLTRB(context.gapLarge, context.h(6), context.gapLarge, context.gapLarge),
        child: Text(
          'All Near by Hotels',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: context.fs(18), fontWeight: FontWeight.w600, color: context.tFg(AppColors.navy)),
        ),
      ),
      for (final hotel in hotels)
        Padding(
          key: ValueKey('nearby_${hotel.hotelCode}'),
          padding: EdgeInsets.fromLTRB(context.gapLarge, 0, context.gapLarge, context.gapMedium),
          child: Builder(builder: (context) {
            // Runs only when this card is actually built (scrolled near).
            _scheduleImageBackfillForHotel(hotel.hotelCode);
            return SizedBox(
              height: context.h(340),
              width: double.infinity,
              child: AkHotelSectionCard(hotel: hotel, onTap: () => _navigateToDetail(hotel), width: null),
            );
          }),
        ),
    ];
  }

  /// "Near by"'s "View more" — slides the page down until the full list
  /// (already rendered below Collections) comes into view, rather than
  /// toggling anything or navigating away.
  void _scrollToNearbyExpandedList([int attempt = 0]) {
    final target = _nearbyExpandedKey.currentContext;
    // if (target == null) return;
    if (target == null) {
      // The list is built lazily, so its header may not exist yet: step down
      // a screen at a time until it's built, then scroll to it.
      if (attempt >= 6 || !_scrollController.hasClients) return;
      final pos = _scrollController.position;
      final next = (pos.pixels + pos.viewportDimension).clamp(0.0, pos.maxScrollExtent);
      if (next == pos.pixels) return;
      _scrollController.jumpTo(next);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToNearbyExpandedList(attempt + 1));
      return;
    }
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
      alignment: 0,
    );
  }

  /// Same header + row shape as [_buildSection], but for the moment before
  /// there's any real "Match" data yet — see [_autoLoadContentForMatch] and
  /// [_matchSearchInProgress].
  Widget _buildMatchSkeletonSection() {
    return Padding(
      padding: EdgeInsets.only(bottom: context.gapMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.gapLarge),
            child: Text(
              'Match Result',
              style: TextStyle(fontSize: context.fs(18), fontWeight: FontWeight.w600, color: context.tFg(AppColors.navy)),
            ),
          ),
          SizedBox(height: context.gapLarge),
          SizedBox(
            height: context.h(240),
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: context.gapLarge),
              children: const [AkHotelSectionCardSkeleton()],
            ),
          ),
        ],
      ),
    );
  }

  void _openViewAll(String title, List<HotelUiModel> hotels) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AkHotelViewAllScreen(
          title: title,
          hotels: hotels,
          onSelectHotel: _navigateToDetail,
          locationName: _locationName,
          checkIn: widget.checkIn,
          checkOut: widget.checkOut,
          adults: widget.adults,
          children: widget.children,
          roomCount: widget.rooms.length,
        ),
      ),
    );
  }

  // ─────────────────────── MAP VIEW ────────────────────────────────────────

  void _enterMapView(List<HotelUiModel> hotels) {
    final withCoords = hotels.where((h) => h.lat != null && h.long != null).toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _HotelMapViewScreen(
          hotels: withCoords,
          location: widget.location,
          onHotelTap: _navigateToDetail,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-screen map route — pushed via Navigator.push so GoogleMap's
// PlatformView gets its own Scaffold body and renders tiles correctly on
// Android (rendering inside Expanded→Column in the parent Scaffold's body
// prevents tiles from loading).
// ─────────────────────────────────────────────────────────────────────────────

class _HotelMapViewScreen extends StatefulWidget {
  final List<HotelUiModel> hotels;
  final AkHotelLocationEntity location;
  final void Function(HotelUiModel) onHotelTap;

  const _HotelMapViewScreen({
    required this.hotels,
    required this.location,
    required this.onHotelTap,
  });

  @override
  State<_HotelMapViewScreen> createState() => _HotelMapViewScreenState();
}

class _HotelMapViewScreenState extends State<_HotelMapViewScreen> {
  GoogleMapController? _mapController;
  late final PageController _cardController;
  Set<Marker> _markers = {};
  int _selectedIndex = 0;
  bool _markersBuilding = false;

  @override
  void initState() {
    super.initState();
    _cardController = PageController(viewportFraction: 0.88);
    if (widget.hotels.isNotEmpty) _rebuildMarkers(0);
  }

  @override
  void dispose() {
    _cardController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _rebuildMarkers(int selectedIndex) async {
    if (_markersBuilding) return;
    _markersBuilding = true;
    final markers = <Marker>{};
    try {
      for (int i = 0; i < widget.hotels.length; i++) {
        final h = widget.hotels[i];
        if (h.lat == null || h.long == null) continue;
        final selected = i == selectedIndex;
        final bitmap = await _makePriceMarker(h.price, selected: selected);
        markers.add(Marker(
          markerId: MarkerId(h.hotelCode),
          position: LatLng(h.lat!, h.long!),
          icon: bitmap,
          zIndexInt: selected ? 1 : 0,
          onTap: () {
            final idx = widget.hotels.indexOf(h);
            if (idx >= 0) _selectHotel(idx);
          },
        ));
      }
    } catch (e, st) {
      debugPrint('Hotel map markers failed: $e\n$st');
    } finally {
      // Always clear the flag, or the loading spinner never goes away.
      _markersBuilding = false;
      if (mounted) setState(() => _markers = markers);
    }
  }

  void _selectHotel(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    if (_cardController.hasClients) {
      _cardController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
    final h = widget.hotels[index];
    if (h.lat != null && h.long != null && _mapController != null) {
      _mapController!.animateCamera(CameraUpdate.newLatLng(LatLng(h.lat!, h.long!)));
    }
    _rebuildMarkers(index);
  }

  Future<BitmapDescriptor> _makePriceMarker(String price, {required bool selected}) async {
    final dpr = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    final fontSize = 11.0 * dpr;
    final padH = 10.0 * dpr;
    final padV = 6.0 * dpr;
    final radius = 12.0 * dpr;
    final tailH = 6.0 * dpr;
    final tailW = 5.0 * dpr;

    final tp = TextPainter(
      text: TextSpan(
        text: price,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          // Bubble is always white/blue, so the text colour is fixed. No theme
          // lookup here: this first runs from initState, before Theme is usable.
          color: selected ? Colors.white : const Color(0xFF1E293B),
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();

    final bw = tp.width + padH * 2;
    final bh = tp.height + padV * 2;
    final totalH = bh + tailH;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bgColor = selected ? AppColors.AppBlue : Colors.white;

    final rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, bw, bh), Radius.circular(radius));

    canvas.drawRRect(
      rrect.shift(Offset(0, 1.5 * dpr)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 3 * dpr),
    );
    canvas.drawRRect(rrect, Paint()..color = bgColor);
    if (!selected) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = const Color(0xFFCBD5E1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0 * dpr,
      );
    }
    final tailPath = Path()
      ..moveTo(bw / 2 - tailW, bh)
      ..lineTo(bw / 2, totalH)
      ..lineTo(bw / 2 + tailW, bh)
      ..close();
    canvas.drawPath(tailPath, Paint()..color = bgColor);
    tp.paint(canvas, Offset(padH, padV));

    final img = await recorder.endRecording().toImage(bw.ceil(), totalH.ceil());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    return BitmapDescriptor.bytes(data.buffer.asUint8List(), imagePixelRatio: dpr);
  }

  @override
  Widget build(BuildContext context) {
    final hotels = widget.hotels;
    final initLat = widget.location.lat
        ?? (hotels.isNotEmpty ? hotels.first.lat : null)
        ?? 19.0760;
    final initLng = widget.location.long
        ?? (hotels.isNotEmpty ? hotels.first.long : null)
        ?? 72.8777;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: Stack(
        children: [
          // Full-screen map — direct child of Scaffold body, no Expanded/Column
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(initLat, initLng),
              zoom: 13,
            ),
            markers: _markers,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (ctrl) => _mapController = ctrl,
          ),

          // Bottom overlay: "View list" pill + hotel cards
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset + context.h(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: context.w(16), bottom: context.h(10)),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: GlassCard(borderRadius: BorderRadius.circular(context.r(20)), child: Container(
                      padding: EdgeInsets.symmetric(horizontal: context.w(14), vertical: context.h(8)),
                      decoration: BoxDecoration(
                        color: context.tBg(Colors.white),
                        borderRadius: BorderRadius.circular(context.r(20)),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.format_list_bulleted_rounded, size: context.w(16), color: context.tFg(AppColors.AppBlue)),
                          SizedBox(width: context.w(6)),
                          Text(
                            'View list',
                            style: TextStyle(fontSize: context.fs(13), fontWeight: FontWeight.w700, color: context.tFg(AppColors.AppBlue)),
                          ),
                        ],
                      ),
                    )),
                  ),
                ),
                SizedBox(
                  height: context.h(130),
                  child: PageView.builder(
                    controller: _cardController,
                    itemCount: hotels.length,
                    onPageChanged: (idx) {
                      if (idx == _selectedIndex) return;
                      setState(() => _selectedIndex = idx);
                      final h = hotels[idx];
                      if (h.lat != null && h.long != null && _mapController != null) {
                        _mapController!.animateCamera(CameraUpdate.newLatLng(LatLng(h.lat!, h.long!)));
                      }
                      _rebuildMarkers(idx);
                    },
                    itemBuilder: (context, idx) {
                      final h = hotels[idx];
                      final selected = idx == _selectedIndex;
                      return GestureDetector(
                        onTap: () => widget.onHotelTap(h),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: EdgeInsets.only(
                            left: context.w(idx == 0 ? 16 : 6),
                            right: context.w(idx == hotels.length - 1 ? 16 : 6),
                            bottom: context.h(12),
                            top: selected ? 0 : context.h(6),
                          ),
                          decoration: BoxDecoration(
                            color: context.tBg(Colors.white),
                            borderRadius: BorderRadius.circular(context.r(12)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: selected ? 0.18 : 0.10),
                                blurRadius: selected ? 12 : 6,
                                offset: const Offset(0, 3),
                              ),
                            ],
                            border: selected ? Border.all(color: context.tLine(AppColors.AppBlue), width: 1.5) : null,
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(context.r(12)),
                                  bottomLeft: Radius.circular(context.r(12)),
                                ),
                                child: h.image.isNotEmpty
                                    ? Image.network(
                                        h.image,
                                        width: context.w(110),
                                        height: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: context.w(110),
                                          color: context.tBg(const Color(0xFFEFF3FB)),
                                          child: Icon(Icons.hotel, color: context.tFg(Colors.grey.shade400), size: context.w(32)),
                                        ),
                                      )
                                    : Container(
                                        width: context.w(110),
                                        color: context.tBg(const Color(0xFFEFF3FB)),
                                        child: Icon(Icons.hotel, color: context.tFg(Colors.grey.shade400), size: context.w(32)),
                                      ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.all(context.w(10)),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Text(
                                        h.hotelName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w700, color: context.tFg(const Color(0xFF1E293B))),
                                      ),
                                      Text(
                                        h.address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: context.fs(10), color: context.tFg(const Color(0xFF64748B))),
                                      ),
                                      Row(
                                        children: [
                                          Icon(Icons.star_rounded, size: context.w(13), color: context.tFg(const Color(0xFFF59E0B))),
                                          SizedBox(width: context.w(2)),
                                          Text(
                                            h.reviewRating > 0 ? h.reviewRating.toStringAsFixed(1) : '${h.rating}.0',
                                            style: TextStyle(fontSize: context.fs(11), fontWeight: FontWeight.w600, color: context.tFg(const Color(0xFF1E293B))),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        h.price,
                                        style: TextStyle(fontSize: context.fs(13), fontWeight: FontWeight.w800, color: context.tFg(AppColors.AppBlue)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          if (_markersBuilding) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
