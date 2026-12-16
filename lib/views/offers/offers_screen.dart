import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/common_widgets/app_loader.dart';
import 'package:wander_nova/common_widgets/fast_network_image_cache_manager.dart';
import 'package:wander_nova/core/error/data_state.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/core/services/bank_offer_service.dart';
import 'package:wander_nova/injection_container.dart';

import '../../newUIWidgets/Home_nav.dart';
import '../MainApi/domain/entities/general_setting_entity.dart';
import '../MainApi/domain/usecase/get_promo_codes_usecase.dart';
import '../MyBookings/Screen/MyBooking_Screen.dart';
import '../TrishaAI/presentation/screen/trisha_chat_screen.dart';
import '../wishlist/wishlist_screen.dart';
import '../ExclusiveDeals/domain/entities/exclusive_deal_entity.dart';
import '../ExclusiveDeals/presentation/bloc/exclusive_deals_bloc.dart';
import '../ExclusiveDeals/presentation/bloc/exclusive_deals_event.dart';
import '../ExclusiveDeals/presentation/bloc/exclusive_deals_state.dart';
import '../ExclusiveDeals/presentation/screen/dealDetails_Screen.dart';
import '../home/presentation/widgets/home_sections.dart' show HomeCroppedImage;

// "Offers" screen from the Figma file (node 2760:14566, 412px frame, hence
// `context.fx`). Everything comes from the Exclusive Deals API.

const Color _grey = Color(0xFF757575);
const Color _stroke = Color(0xFFCCCCCC);

/// Offer categories as the API names them, in display order.
enum OfferCategory {
  flight('flight', 'Flights', 'Flight Offers'),
  hotel('hotel', 'Hotels', 'Hotel Offers'),
  holidays('holidays', 'Holiday', 'Holiday Offers'),
  visa('visa', 'Visa', 'Visa Offers');

  final String apiKey;
  final String chipLabel;
  final String sectionTitle;

  const OfferCategory(this.apiKey, this.chipLabel, this.sectionTitle);

  static OfferCategory? of(ExclusiveDealEntity deal) {
    final key = (deal.category.isNotEmpty ? deal.category : deal.ownerTab)
        .toLowerCase();
    for (final c in values) {
      if (key == c.apiKey ||
          key.startsWith(c.apiKey) ||
          c.apiKey.startsWith(key)) {
        return c;
      }
    }
    return null;
  }

  /// Small 3D icon for the chip — crops of the same sprite sheets the home
  /// service grid uses.
  Widget icon() {
    switch (this) {
      case OfferCategory.flight:
        return const HomeCroppedImage(
          asset: 'assets/home/services_row1.webp',
          width: 20,
          height: 20,
          imageWidthFactor: 5.0895,
          imageHeightFactor: 1.6941,
          leftFactor: -0.1469,
          topFactor: -0.3765,
        );
      case OfferCategory.hotel:
        return const HomeCroppedImage(
          asset: 'assets/home/services_row1.webp',
          width: 20,
          height: 20,
          imageWidthFactor: 5.0895,
          imageHeightFactor: 1.6941,
          leftFactor: -1.4116,
          topFactor: -0.3471,
        );
      case OfferCategory.holidays:
        return const HomeCroppedImage(
          asset: 'assets/home/services_row1.webp',
          width: 20,
          height: 20,
          imageWidthFactor: 5.0895,
          imageHeightFactor: 1.6941,
          leftFactor: -2.6175,
          topFactor: -0.4059,
        );
      case OfferCategory.visa:
        return const HomeCroppedImage(
          asset: 'assets/home/services_row2.webp',
          width: 20,
          height: 20.6,
          imageWidthFactor: 3.9512,
          imageHeightFactor: 1.2857,
          leftFactor: -0.1951,
          topFactor: -0.2143,
        );
    }
  }
}

/// First readable line of an offer — its short description, else the first
/// bullet of the full terms, else the discount text.
String offerSummary(ExclusiveDealEntity deal) {
  final short = deal.shortDescription.trim();
  if (short.isNotEmpty) return short;
  final discount = deal.discountText.trim();
  if (discount.isNotEmpty) return discount;
  for (final line in deal.description.split(RegExp(r'[\r\n]+'))) {
    final text = line.replaceFirst(RegExp(r'^[\s*•\-]+'), '').trim();
    if (text.isNotEmpty) return text;
  }
  return '';
}

/// Which offer category a promo code belongs to, from the admin's category
/// tag ('flight_booking', 'hotel_booking', 'holiday_booking', ...). Null for
/// categories this screen has no tab for (e.g. transport) — those show under
/// "All" only.
OfferCategory? promoCategory(PromoCodeEntity promo) {
  final c = promo.category.toLowerCase();
  if (c.contains('flight')) return OfferCategory.flight;
  if (c.contains('hotel')) return OfferCategory.hotel;
  if (c.contains('holiday')) return OfferCategory.holidays;
  if (c.contains('visa')) return OfferCategory.visa;
  return null;
}

/// "10% OFF" / "₹500 OFF".
String promoDiscountLabel(PromoCodeEntity promo) {
  final raw = promo.discountValue.trim();
  final value = raw.endsWith('.00') ? raw.substring(0, raw.length - 3) : raw;
  if (value.isEmpty || value == '0') return '';
  return promo.discountType == 'percent' ? '$value% OFF' : '₹$value OFF';
}

/// A bank offer together with the booking types it was listed for.
class _BankOfferEntry {
  final BankOffer offer;
  final Set<OfferCategory> categories;

  _BankOfferEntry(this.offer) : categories = {};
}

/// Bank-offer booking types to fetch, per offer category.
const Map<OfferCategory, String> _bankOfferTypes = {
  OfferCategory.flight: 'flight',
  OfferCategory.hotel: 'hotel',
  OfferCategory.visa: 'visa',
};

/// Active offers, newest first.
List<ExclusiveDealEntity> latestOffers(List<ExclusiveDealEntity> deals) {
  return deals.where((d) => d.isActive && d.title.trim().isNotEmpty).toList()
    ..sort((a, b) => b.created.compareTo(a.created));
}

void _openDeal(BuildContext context, ExclusiveDealEntity deal) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => DealDetailsScreen(deal: deal)),
  );
}

void _copyCoupon(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  HapticFeedback.selectionClick();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Coupon code $code copied'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

class OffersScreen extends StatefulWidget {
  /// Offer to lead the banner with (the one tapped on the home screen).
  final int? focusDealId;

  /// Shown as a tab inside [HomeScreen], which owns the single bottom nav.
  final bool inHomeShell;

  const OffersScreen({super.key, this.focusDealId, this.inHomeShell = false});

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  /// `null` = "All".
  OfferCategory? _filter;
  OfferCategory? _exclusiveTab;

  List<PromoCodeEntity> _promos = const [];
  List<_BankOfferEntry> _bankOffers = const [];

  @override
  void initState() {
    super.initState();
    _loadPromosAndBankOffers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = context.read<ExclusiveDealsBloc>();
      if (bloc.state is! ExclusiveDealsLoaded) {
        bloc.add(const LoadExclusiveDeals());
      }
    });
  }

  Future<void> _refresh() async {
    final bloc = context.read<ExclusiveDealsBloc>();
    bloc.add(const LoadExclusiveDeals());
    await Future.wait([
      _loadPromosAndBankOffers(),
      bloc.stream
          .firstWhere((s) => s is! ExclusiveDealsLoading)
          .timeout(const Duration(seconds: 20), onTimeout: () => bloc.state),
    ]);
  }

  /// Promo codes and bank offers load on their own (not through the shared
  /// GeneralSettingsBloc, whose state the booking screens rely on). A failure
  /// just leaves that section out.
  Future<void> _loadPromosAndBankOffers() async {
    await Future.wait([_loadPromos(), _loadBankOffers()]);
  }

  Future<void> _loadPromos() async {
    try {
      final result = await sl<GetPromoCodesUsecase>()();
      if (!mounted || result is! DataSuccess<List<PromoCodeEntity>>) return;
      final promos = (result.data ?? const <PromoCodeEntity>[])
          .where((p) => p.code.trim().isNotEmpty)
          .toList();
      setState(() => _promos = promos);
    } catch (e) {
      debugPrint('Offers: promo codes failed: $e');
    }
  }

  Future<void> _loadBankOffers() async {
    final service = BankOfferService();
    final byId = <int, _BankOfferEntry>{};
    await Future.wait(
      _bankOfferTypes.entries.map((e) async {
        try {
          final list = await service.fetchOffers(type: e.value);
          for (final offer in list) {
            byId
                .putIfAbsent(offer.id, () => _BankOfferEntry(offer))
                .categories
                .add(e.key);
          }
        } catch (err) {
          debugPrint('Offers: bank offers (${e.value}) failed: $err');
        }
      }),
    );
    if (!mounted) return;
    setState(() => _bankOffers = byId.values.toList());
  }

  void _onNavTap(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MyBookingScreen()),
        );
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const WishlistScreen()),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.isDarkMode ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: context.tPage(Colors.white),
        extendBody: true,
        // bottomNavigationBar: SafeArea(
        //   top: false,
        //   child: Padding(
        //     padding: EdgeInsets.only(bottom: context.h(12)),
        //     child: CustomBottomNav(
        //       currentIndex: 2,
        //       onItemSelected: _onNavTap,
        //       onCenterTap: () => Navigator.of(context).push(
        //         MaterialPageRoute(builder: (_) => const TrishaChatScreen()),
        //       ),
        //     ),
        //   ),
        // ),
        bottomNavigationBar: widget.inHomeShell
            ? null
            : CustomBottomNav(
                currentIndex: 2,
                onItemSelected: _onNavTap,
                onCenterTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TrishaChatScreen()),
                ),
              ),
        body: BlocBuilder<ExclusiveDealsBloc, ExclusiveDealsState>(
          builder: (context, state) {
            if (state is ExclusiveDealsLoaded) {
              return RefreshIndicator(
                onRefresh: _refresh,
                color: AppColors.AppBlue,
                child: _buildContent(context, latestOffers(state.deals)),
              );
            }
            if (state is ExclusiveDealsError) {
              return _ErrorState(
                message: state.message,
                onRetry: () => context.read<ExclusiveDealsBloc>().add(
                  const LoadExclusiveDeals(),
                ),
              );
            }
            return const AppLoadingView(message: 'Loading offers…');
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<ExclusiveDealEntity> offers) {
    final gutter = context.fx(16);
    // Exclusive Offers tabs only make sense for categories with deals.
    final dealCategories = [
      for (final c in OfferCategory.values)
        if (offers.any((d) => OfferCategory.of(d) == c)) c,
    ];
    final categories = [
      for (final c in OfferCategory.values)
        if (dealCategories.contains(c) ||
            _promos.any((p) => promoCategory(p) == c) ||
            _bankOffers.any((b) => b.categories.contains(c)))
          c,
    ];
    final shown = _filter == null
        ? offers
        : offers.where((d) => OfferCategory.of(d) == _filter).toList();
    final shownPromos = _filter == null
        ? _promos
        : _promos.where((p) => promoCategory(p) == _filter).toList();
    final shownBankOffers = [
      for (final b in _bankOffers)
        if (_filter == null || b.categories.contains(_filter)) b.offer,
    ];

    final dealsByCategory = {
      for (final c in OfferCategory.values)
        c: shown.where((d) => OfferCategory.of(d) == c).toList(),
    };

    // Banner: the offer tapped on home first, then the newest — 3 at most,
    // and only offers that have their own creative from the API.
    final focus = offers.where(
      (d) => d.id == widget.focusDealId && d.imageUrl.isNotEmpty,
    );
    final bannerDeals = [
      ...focus,
      ...shown.where(
        (d) => d.id != widget.focusDealId && d.imageUrl.isNotEmpty,
      ),
    ].take(3).toList();

    final holidayDeals = shown
        .where(
          (d) =>
              OfferCategory.of(d) == OfferCategory.holidays &&
              d.imageUrl.isNotEmpty,
        )
        .toList();

    final exclusiveTab = dealCategories.contains(_exclusiveTab)
        ? _exclusiveTab
        : (dealCategories.contains(_filter)
              ? _filter
              : (dealCategories.isEmpty ? null : dealCategories.first));
    final exclusiveDeals = offers
        .where(
          (d) => OfferCategory.of(d) == exclusiveTab && d.imageUrl.isNotEmpty,
        )
        .toList();

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              MediaQuery.paddingOf(context).top + context.fx(36),
              gutter,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Offers',
                  style: TextStyle(
                    fontSize: context.ffs(24),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.black),
                  ),
                ),
                SizedBox(height: context.fx(2)),
                Text(
                  'Unmissable deals for unforgettable journeys',
                  style: TextStyle(
                    fontSize: context.ffs(12),
                    fontWeight: FontWeight.w500,
                    color: context.tFg(_grey),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: context.fx(20))),
        SliverToBoxAdapter(
          child: SizedBox(
            height: context.fx(32),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: gutter),
              children: [
                _CategoryChip(
                  label: 'All',
                  icon: Icon(
                    Icons.grid_view_rounded,
                    size: context.fx(16),
                    color: context.tFg(_filter == null ? Colors.white : AppColors.AppBlue),
                  ),
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                for (final c in categories) ...[
                  SizedBox(width: context.fx(12)),
                  _CategoryChip(
                    label: c.chipLabel,
                    icon: c.icon(),
                    selected: _filter == c,
                    onTap: () => setState(() {
                      _filter = c;
                      _exclusiveTab = c;
                    }),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: context.fx(24))),
        if (shown.isEmpty && shownPromos.isEmpty && shownBankOffers.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(context.fx(32)),
              child: Text(
                'No offers in this category right now.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: context.ffs(13), color: context.tFg(_grey)),
              ),
            ),
          )
        else ...[
          // Sections come and go as promo codes / bank offers arrive and the
          // filter changes, so each carries a key. The card lists are short,
          // so they are plain Columns rather than lazy SliverLists (a lazy
          // list here tripped RenderSliverList's scroll-offset assertion).
          if (bannerDeals.isNotEmpty)
            SliverToBoxAdapter(
              key: const ValueKey('offers-banner'),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: _OfferBannerCarousel(
                  key: ValueKey(
                    'banner-$_filter-${bannerDeals.map((d) => d.id).join(',')}',
                  ),
                  deals: bannerDeals,
                ),
              ),
            ),
          for (final c in OfferCategory.values)
            if (dealsByCategory[c]!.isNotEmpty)
              _CardSection(
                key: ValueKey('deals-${c.name}'),
                title: c.sectionTitle,
                cards: [
                  for (final d in dealsByCategory[c]!)
                    _CouponCard(key: ValueKey('deal-${d.id}'), deal: d),
                ],
              ),
          if (shownPromos.isNotEmpty)
            _CardSection(
              key: const ValueKey('promos'),
              title: 'Promo Codes',
              cards: [
                for (final p in shownPromos)
                  _PromoCodeCard(key: ValueKey('promo-${p.code}'), promo: p),
              ],
            ),
          if (shownBankOffers.isNotEmpty)
            _CardSection(
              key: const ValueKey('bank-offers'),
              title: 'Bank Offers',
              cards: [
                for (final o in shownBankOffers)
                  _BankOfferCard(key: ValueKey('bank-${o.id}'), offer: o),
              ],
            ),
          if (holidayDeals.isNotEmpty) ...[
            SliverToBoxAdapter(child: SizedBox(height: context.fx(32))),
            const SliverToBoxAdapter(
              child: _SectionTitle('Holiday Destinations'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: context.fx(160),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  itemCount: holidayDeals.length,
                  separatorBuilder: (_, __) => SizedBox(width: context.fx(14)),
                  itemBuilder: (context, i) =>
                      _DestinationOfferCard(deal: holidayDeals[i]),
                ),
              ),
            ),
          ],
        ],
        if (dealCategories.isNotEmpty) ...[
          SliverToBoxAdapter(child: SizedBox(height: context.fx(36))),
          SliverToBoxAdapter(
            child: _ExclusiveHeader(
              categories: dealCategories,
              selected: exclusiveTab,
              onSelect: (c) => setState(() => _exclusiveTab = c),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: context.fx(20))),
          SliverToBoxAdapter(
            child: SizedBox(
              height: context.fx(140),
              child: exclusiveDeals.isEmpty
                  ? Center(
                      child: Text(
                        'No exclusive offers here yet.',
                        style: TextStyle(
                          fontSize: context.ffs(12),
                          color: context.tFg(_grey),
                        ),
                      ),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: gutter),
                      itemCount: exclusiveDeals.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(width: context.fx(14)),
                      itemBuilder: (context, i) =>
                          _ExclusiveOfferCard(deal: exclusiveDeals[i]),
                    ),
            ),
          ),
        ],
        // Room for the floating bottom bar.
        SliverToBoxAdapter(child: SizedBox(height: context.fx(140))),
      ],
    );
  }
}

// ===========================================================================
// Pieces
// ===========================================================================

/// A titled section of cards, laid out eagerly as one box (the lists are a
/// handful of cards each).
class _CardSection extends StatelessWidget {
  final String title;
  final List<Widget> cards;

  const _CardSection({super.key, required this.title, required this.cards});

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(top: context.fx(32)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(title),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.fx(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) SizedBox(height: context.fx(16)),
                    cards[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.fx(16),
        0,
        context.fx(16),
        context.fx(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: context.ffs(18),
          fontWeight: FontWeight.w500,
          color: context.tFg(Colors.black),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    return GestureDetector(
      onTap: onTap,
      child: _glass(context, AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: context.fx(10)),
        alignment: Alignment.center,
        decoration: dark
            ? BoxDecoration(borderRadius: BorderRadius.circular(context.fx(16)))
            : BoxDecoration(
          color: selected ? AppColors.AppBlue : Colors.white,
          borderRadius: BorderRadius.circular(context.fx(16)),
          border: selected ? null : Border.all(color: context.tLine(_stroke)),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x3D000000),
                    blurRadius: 3,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            SizedBox(width: context.fx(6)),
            Text(
              label,
              style: TextStyle(
                fontSize: context.ffs(12),
                fontWeight: FontWeight.w500,
                color: dark
                    ? (selected ? Colors.white : const Color(0xFFB5B5BA))
                    : (selected ? Colors.white : _grey),
              ),
            ),
          ],
        ),
      )),
    );
  }

  /// Dark: liquid-glass chip, tinted blue when selected (same as the
  /// My Bookings service chips).
  Widget _glass(BuildContext context, Widget chip) {
    if (!context.isDarkMode) return chip;
    return LiquidGlass(
      borderRadius: BorderRadius.circular(context.fx(16)),
      color: const Color(0x00000000),
      intensity: selected ? 1 : 0.7,
      tint: selected
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xCC2F7FD8), Color(0x991E5FB0)],
            )
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x26FFFFFF), Color(0x0DFFFFFF), Color(0x1AFFFFFF)],
              stops: [0.0, 0.55, 1.0],
            ),
      child: chip,
    );
  }
}

/// Text coupon card: ticket icon, title, one-line description, and the
/// dashed coupon strip with a copy button.
class _CouponCard extends StatelessWidget {
  final ExclusiveDealEntity deal;

  const _CouponCard({super.key, required this.deal});

  @override
  Widget build(BuildContext context) {
    final code = deal.couponCode.trim();
    final summary = offerSummary(deal);

    return GlassCard(borderRadius: BorderRadius.circular(context.fx(12)), child: Material(
      color: context.isDarkMode ? const Color(0x14FFFFFF) : Colors.white  /* dark: see-through glass */,
      borderRadius: BorderRadius.circular(context.fx(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.fx(12)),
        onTap: () => _openDeal(context, deal),
        child: Container(
          padding: EdgeInsets.all(context.fx(12)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.fx(12)),
            border: Border.all(color: context.tLine(_stroke)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: context.fx(20),
                    color: context.tFg(AppColors.AppBlue),
                  ),
                  SizedBox(width: context.fx(8)),
                  Expanded(
                    child: Text(
                      deal.title.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.ffs(14),
                        fontWeight: FontWeight.w500,
                        color: context.tFg(AppColors.AppBlue),
                      ),
                    ),
                  ),
                ],
              ),
              if (summary.isNotEmpty) ...[
                SizedBox(height: context.fx(4)),
                Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.ffs(10), color: context.tFg(_grey)),
                ),
              ],
              if (code.isNotEmpty) ...[
                SizedBox(height: context.fx(12)),
                _CouponStrip(code: code),
              ],
            ],
          ),
        ),
      ),
    ));
  }
}

class _CouponStrip extends StatelessWidget {
  final String code;

  const _CouponStrip({required this.code});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(color: context.tLine(_stroke), radius: context.fx(8)),
      child: SizedBox(
        height: context.fx(32),
        child: Row(
          children: [
            SizedBox(width: context.fx(14)),
            Expanded(
              child: Text(
                code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.ffs(12),
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.4,
                  color: context.tFg(AppColors.OrangeColor),
                ),
              ),
            ),
            _CopyButton(code: code),
          ],
        ),
      ),
    );
  }
}

class _CopyButton extends StatelessWidget {
  final String code;
  final bool filled;

  const _CopyButton({required this.code, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.copy_rounded,
      size: context.fx(16),
      color: context.tFg(AppColors.AppBlue),
    );
    return Semantics(
      button: true,
      label: 'Copy coupon code $code',
      child: InkWell(
        borderRadius: BorderRadius.circular(context.fx(6)),
        onTap: () => _copyCoupon(context, code),
        child: Padding(
          padding: EdgeInsets.all(context.fx(8)),
          child: filled
              ? GlassCard(borderRadius: BorderRadius.circular(context.fx(6)), child: Container(
                  padding: EdgeInsets.all(context.fx(5)),
                  decoration: BoxDecoration(
                    color: context.tBg(Colors.white),
                    borderRadius: BorderRadius.circular(context.fx(6)),
                  ),
                  child: icon,
                ))
              : icon,
        ),
      ),
    );
  }
}

/// Top banner: each offer's own creative from the API (no bundled artwork),
/// auto-advancing, with the pill page indicator. Tap opens the offer.
class _OfferBannerCarousel extends StatefulWidget {
  final List<ExclusiveDealEntity> deals;

  const _OfferBannerCarousel({super.key, required this.deals});

  @override
  State<_OfferBannerCarousel> createState() => _OfferBannerCarouselState();
}

class _OfferBannerCarouselState extends State<_OfferBannerCarousel> {
  final PageController _controller = PageController();
  Timer? _autoPlay;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _autoPlay?.cancel();
    if (widget.deals.length < 2) return;
    _autoPlay = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.animateToPage(
        (_page + 1) % widget.deals.length,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoPlay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deals = widget.deals;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: context.fx(185),
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.dragDetails != null) _startAutoPlay();
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: deals.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => Padding(
                padding: EdgeInsets.symmetric(horizontal: context.fx(6)),
                child: Semantics(
                  button: true,
                  label: deals[i].title.trim(),
                  child: GestureDetector(
                    onTap: () => _openDeal(context, deals[i]),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(context.fx(12)),
                      child: _OfferImage(url: deals[i].imageUrl),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (deals.length > 1) ...[
          SizedBox(height: context.fx(16)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < deals.length; i++) ...[
                if (i > 0) SizedBox(width: context.fx(5)),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: context.fx(i == _page ? 22 : 6),
                  height: context.fx(6),
                  decoration: BoxDecoration(
                    color: context.tBg(i == _page
                        ? AppColors.AppBlue
                        : AppColors.AppBlue.withValues(alpha: 0.24)),
                    borderRadius: BorderRadius.circular(context.fx(6)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Promo code from the admin dashboard: discount, description, minimum
/// booking amount and the copyable code.
class _PromoCodeCard extends StatelessWidget {
  final PromoCodeEntity promo;

  const _PromoCodeCard({super.key, required this.promo});

  @override
  Widget build(BuildContext context) {
    final code = promo.code.trim().toUpperCase();
    final discount = promoDiscountLabel(promo);
    final category = promoCategory(promo);
    final description = promo.description.trim();
    final title = discount.isEmpty
        ? (category == null ? 'Promo code' : category.sectionTitle)
        : '$discount${category == null ? '' : ' on ${category.chipLabel}'}';

    return GlassCard(borderRadius: BorderRadius.circular(context.fx(12)), child: Container(
      padding: EdgeInsets.all(context.fx(12)),
      decoration: BoxDecoration(
        color: context.isDarkMode ? const Color(0x14FFFFFF) : Colors.white  /* dark: see-through glass */,
        borderRadius: BorderRadius.circular(context.fx(12)),
        border: Border.all(color: context.tLine(_stroke)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.sell_outlined,
                size: context.fx(20),
                color: context.tFg(AppColors.AppBlue),
              ),
              SizedBox(width: context.fx(8)),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.ffs(14),
                    fontWeight: FontWeight.w500,
                    color: context.tFg(AppColors.AppBlue),
                  ),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            SizedBox(height: context.fx(4)),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.ffs(10), color: context.tFg(_grey)),
            ),
          ],
          if (promo.minPurchase > 0) ...[
            SizedBox(height: context.fx(4)),
            Text(
              promo.minPurchaseHint,
              style: TextStyle(fontSize: context.ffs(10), color: context.tFg(_grey)),
            ),
          ],
          SizedBox(height: context.fx(12)),
          _CouponStrip(code: code),
        ],
      ),
    ));
  }
}

/// Bank / card offer: bank logo and name, the offer, minimum amount and the
/// code (if it has one).
class _BankOfferCard extends StatelessWidget {
  final BankOffer offer;

  const _BankOfferCard({super.key, required this.offer});

  @override
  Widget build(BuildContext context) {
    final code = offer.code.trim();
    final text = offer.displayText.trim();
    final logo = offer.logoUrl ?? '';
    final fallbackLogo = Icon(
      Icons.account_balance_rounded,
      size: context.fx(18),
      color: context.tFg(_grey),
    );

    return GlassCard(borderRadius: BorderRadius.circular(context.fx(12)), child: Container(
      padding: EdgeInsets.all(context.fx(12)),
      decoration: BoxDecoration(
        color: context.isDarkMode ? const Color(0x14FFFFFF) : Colors.white  /* dark: see-through glass */,
        borderRadius: BorderRadius.circular(context.fx(12)),
        border: Border.all(color: context.tLine(_stroke)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlassCard(borderRadius: BorderRadius.circular(context.fx(8)), child: Container(
                width: context.fx(36),
                height: context.fx(36),
                padding: EdgeInsets.all(context.fx(5)),
                decoration: BoxDecoration(
                  color: Colors.white  /* keep-light: bank logos need white */,
                  borderRadius: BorderRadius.circular(context.fx(8)),
                  border: Border.all(color: context.tLine(_stroke), width: 0.5),
                ),
                child: logo.isEmpty
                    ? fallbackLogo
                    : CachedNetworkImage(
                        imageUrl: logo,
                        fit: BoxFit.contain,
                        errorWidget: (_, __, ___) => fallbackLogo,
                      ),
              )),
              SizedBox(width: context.fx(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (offer.bankName.trim().isNotEmpty)
                      Text(
                        offer.bankName.trim().toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.ffs(10),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: context.tFg(_grey),
                        ),
                      ),
                    Text(
                      offer.title.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.ffs(14),
                        fontWeight: FontWeight.w500,
                        color: context.tFg(AppColors.AppBlue),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (text.isNotEmpty) ...[
            SizedBox(height: context.fx(6)),
            Text(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.ffs(10), color: context.tFg(_grey)),
            ),
          ],
          if (offer.minAmount > 0) ...[
            SizedBox(height: context.fx(4)),
            Text(
              'Min. booking amount: ₹${offer.minAmount.toStringAsFixed(0)}',
              style: TextStyle(fontSize: context.ffs(10), color: context.tFg(_grey)),
            ),
          ],
          if (code.isNotEmpty) ...[
            SizedBox(height: context.fx(12)),
            _CouponStrip(code: code),
          ],
        ],
      ),
    ));
  }
}

/// Destination card: the photo side of the offer creative, the destination
/// name and the discount pill.
class _DestinationOfferCard extends StatelessWidget {
  final ExclusiveDealEntity deal;

  const _DestinationOfferCard({required this.deal});

  /// "Malaysia Holiday Packages – Flat 25% Off" → "MALAYSIA".
  String get _destination {
    final country = deal.country.trim();
    if (country.isNotEmpty) return country.toUpperCase();
    final title = deal.title.trim();
    final cut = RegExp(
      r'\s+(holiday|package|tour)|\s+[–\-]',
      caseSensitive: false,
    ).firstMatch(title);
    return (cut == null ? title : title.substring(0, cut.start)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final discount = deal.discountText.trim();
    return GestureDetector(
      onTap: () => _openDeal(context, deal),
      child: GlassCard(borderRadius: BorderRadius.circular(context.fx(12)), child: Container(
        width: context.fx(132),
        decoration: BoxDecoration(
          color: context.isDarkMode ? const Color(0x14FFFFFF) : Colors.white  /* dark: see-through glass */,
          borderRadius: BorderRadius.circular(context.fx(12)),
          border: Border.all(color: context.tLine(_stroke)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            SizedBox(
              height: context.fx(100),
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _OfferImage(
                    url: deal.imageUrl,
                    alignment: Alignment.centerRight,
                  ),
                  Positioned(
                    top: context.fx(6),
                    right: context.fx(6),
                    child: Container(
                      width: context.fx(20),
                      height: context.fx(20),
                      decoration: BoxDecoration(
                        color: context.tBg(Color(0xFFFF383C)),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.local_offer,
                        size: context.fx(11),
                        color: context.tFg(Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.fx(6)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _destination,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.ffs(12),
                        fontWeight: FontWeight.w500,
                        color: context.tFg(Colors.black),
                      ),
                    ),
                    if (discount.isNotEmpty) ...[
                      SizedBox(height: context.fx(6)),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.fx(8),
                          vertical: context.fx(3),
                        ),
                        decoration: BoxDecoration(
                          color: context.tBg(const Color(0xFFE8EDFF)),
                          borderRadius: BorderRadius.circular(context.fx(10)),
                        ),
                        child: Text(
                          discount,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.ffs(9),
                            fontWeight: FontWeight.w600,
                            color: context.tFg(const Color(0xFF3D5AFE)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      )),
    );
  }
}

class _ExclusiveHeader extends StatelessWidget {
  final List<OfferCategory> categories;
  final OfferCategory? selected;
  final ValueChanged<OfferCategory> onSelect;

  const _ExclusiveHeader({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: context.fx(16)),
        Text(
          'Exclusive\nOffers',
          style: TextStyle(
            fontSize: context.ffs(18),
            fontWeight: FontWeight.w500,
            height: 1.25,
            color: context.tFg(Colors.black),
          ),
        ),
        SizedBox(width: context.fx(14)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: context.fx(32),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.only(right: context.fx(16)),
                  itemCount: categories.length,
                  separatorBuilder: (_, __) => SizedBox(width: context.fx(10)),
                  itemBuilder: (context, i) => _CategoryChip(
                    label: categories[i].chipLabel,
                    icon: categories[i].icon(),
                    selected: categories[i] == selected,
                    onTap: () => onSelect(categories[i]),
                  ),
                ),
              ),
              SizedBox(height: context.fx(8)),
              Padding(
                padding: EdgeInsets.only(right: context.fx(16)),
                child: const _StarsDivider(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Gold line with three stars in the middle, under the Exclusive Offers tabs.
class _StarsDivider extends StatelessWidget {
  const _StarsDivider();

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFF5B91E);
    Widget line(Alignment from) => Expanded(
      child: Container(
        height: 1.5,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: from,
            end: -from,
            // keep-light: gold divider reads on both themes.
            colors: [gold.withValues(alpha: 0), gold],
          ),
        ),
      ),
    );
    return Row(
      children: [
        line(Alignment.centerLeft),
        SizedBox(width: context.fx(6)),
        for (final s in const [8.0, 11.0, 8.0])
          Icon(Icons.star_rounded, size: context.fx(s), color: gold),
        SizedBox(width: context.fx(6)),
        line(Alignment.centerRight),
      ],
    );
  }
}

/// The offer creative as-is (it already carries its headline and discount),
/// with the coupon strip from the design along the bottom.
class _ExclusiveOfferCard extends StatelessWidget {
  final ExclusiveDealEntity deal;

  const _ExclusiveOfferCard({required this.deal});

  @override
  Widget build(BuildContext context) {
    final code = deal.couponCode.trim();
    return GestureDetector(
      onTap: () => _openDeal(context, deal),
      child: Container(
        width: context.fx(202),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.fx(12)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(context.fx(12)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _OfferImage(url: deal.imageUrl),
              if (code.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      context.fx(12),
                      context.fx(10),
                      context.fx(4),
                      context.fx(4),
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [context.tBg(Color(0xCC000000)), context.tBg(Color(0x00000000))],
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.ffs(12),
                              fontWeight: FontWeight.w700,
                              color: context.tFg(AppColors.OrangeColor),
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.OrangeColor,
                            ),
                          ),
                        ),
                        _CopyButton(code: code, filled: true),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfferImage extends StatelessWidget {
  final String url;
  final Alignment alignment;

  const _OfferImage({required this.url, this.alignment = Alignment.center});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: context.tBg(const Color(0xFFEFF6FF)),
      alignment: Alignment.center,
      child: Icon(
        Icons.local_offer_outlined,
        color: context.tFg(AppColors.AppBlue.withValues(alpha: 0.5)),
      ),
    );
    if (url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: FastNetworkImageCacheManager.instance,
      fit: BoxFit.cover,
      alignment: alignment,
      // The creatives are ~1500px wide; decode only what a card needs.
      memCacheWidth: 600,
      placeholder: (_, __) => Container(color: context.tBg(Colors.grey.shade200)),
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.fx(32)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: context.fx(40), color: context.tFg(_grey)),
            SizedBox(height: context.fx(12)),
            Text(
              'Couldn’t load offers',
              style: TextStyle(
                fontSize: context.ffs(16),
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: context.fx(6)),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.ffs(12), color: context.tFg(_grey)),
            ),
            SizedBox(height: context.fx(16)),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(backgroundColor: context.tBg(AppColors.AppBlue)),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    const dash = 5.0, gap = 4.0;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}
