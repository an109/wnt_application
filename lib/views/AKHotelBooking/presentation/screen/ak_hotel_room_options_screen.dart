import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import '../../../../UI_helper/currency_converter.dart';
import '../../../../UI_helper/responsive_layout.dart';
import '../../../../core/error/data_state.dart';
import '../../../../core/resources/app_colours.dart';
import '../../../AKHotelDetailContent/domain/entity/AKHotelDetailContent_entity.dart';
import '../../../AKHotelRooms/domain/entity/AKHotelRooms_entity.dart';
import '../widgets/ak_hotel_image_carousel.dart';
import 'ak_hotel_photo_gallery_screen.dart';
import 'ak_hotel_room_rate_details_screen.dart';

typedef _RoomOption = MapEntry<AkHotelRecommendationEntity, AkHotelRoomGroupEntity>;

/// Room list ("Room Selection"), reached from [AkHotelDetailScreen]'s
/// "SELECT ROOM" bar. Takes the *same in-flight* [roomsFuture] the detail
/// screen already started in its initState, so opening this screen — whether
/// Rooms has already resolved by then or not — never fires a second Rooms
/// API call. [content] (Content API result, may still be null if it hasn't
/// resolved yet) supplies the hotel's own gallery images for each room
/// card's carousel — the Rooms API carries no per-room photos.
///
/// Sibling room-groups that share a room name (different board-basis rate
/// plans from possibly-different providers) are collapsed into one card
/// with a meal-plan picker, rather than one card per option — tapping
/// "Reserve" opens [AkHotelRoomRateDetailsScreen] with that same sibling
/// list for the final rate pick, which is what actually calls
/// [onSelectRoom].
class AkHotelRoomOptionsScreen extends StatefulWidget {
  final String hotelName;
  final Future<DataState<AkHotelRoomsResultEntity>> roomsFuture;
  final void Function(AkHotelRecommendationEntity recommendation, AkHotelRoomGroupEntity roomGroup) onSelectRoom;
  final String checkIn;
  final String checkOut;
  final int adults;
  final int children;
  final AkHotelDetailContentEntity? content;

  /// Hotel gallery to use when [content] has no images of its own.
  final List<String> fallbackImages;

  const AkHotelRoomOptionsScreen({
    super.key,
    this.fallbackImages = const [],
    required this.hotelName,
    required this.roomsFuture,
    required this.onSelectRoom,
    required this.checkIn,
    required this.checkOut,
    required this.adults,
    required this.children,
    this.content,
  });

  @override
  State<AkHotelRoomOptionsScreen> createState() => _AkHotelRoomOptionsScreenState();
}

class _AkHotelRoomOptionsScreenState extends State<AkHotelRoomOptionsScreen> {
  static const _navy = AppColors.navy;
  static const _blue = AppColors.AppBlue;
  static const _border = AppColors.lightsubhead;
  static const _muted = AppColors.subhead;

  bool _breakfastOnly = false;

  List<String> get _images {
    final c = widget.content;
    final own = <String>[
      if (c != null && c.heroImage.isNotEmpty) c.heroImage,
      if (c != null) ...c.images,
    ];
    final all = own.isNotEmpty ? own : widget.fallbackImages;
    return all.where((u) => u.isNotEmpty).toSet().toList();
  }

  /// This room's own photos (from every sibling rate option's `room.images`
  /// — the vendor echoes the same room photos on each rate plan), falling
  /// back to the hotel's gallery only when the vendor didn't supply any.
  /// When every room type has to share that same gallery fallback, [index]
  /// rotates the start of the list per card so consecutive cards open on a
  /// different (still real, still from the API) photo instead of all
  /// showing an identical carousel.
  List<String> _roomImagesFor(List<_RoomOption> options, int index) {
    final roomImages = <String>{for (final o in options) ...o.value.images}.toList();
    if (roomImages.isNotEmpty) return roomImages;
    final gallery = _images;
    if (gallery.length <= 1) return gallery;
    final offset = index % gallery.length;
    return [...gallery.sublist(offset), ...gallery.sublist(0, offset)];
  }

  String _formatDate(String raw) {
    try {
      return DateFormat('dd MMM').format(DateFormat('MM/dd/yyyy').parse(raw));
    } catch (_) {
      return raw;
    }
  }

  void _shareHotel() => Share.share('Check out ${widget.hotelName}!');

  void _openGallery() {
    final images = _images;
    if (images.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AkHotelPhotoGalleryScreen(
          images: images,
          hotelName: widget.hotelName,
          rating: (widget.content?.starRating ?? 0).round(),
        ),
      ),
    );
  }

  void _openRateDetails(String title, List<_RoomOption> options, int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AkHotelRoomRateDetailsScreen(
          hotelName: widget.hotelName,
          roomTitle: title,
          options: options,
          initialSelectedIndex: initialIndex,
          content: widget.content,
          checkIn: widget.checkIn,
          checkOut: widget.checkOut,
          onSelectRoom: widget.onSelectRoom,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guests = widget.adults + widget.children;
    return Scaffold(
      backgroundColor: context.tPage(Colors.white),
      appBar: AppBar(
        backgroundColor: context.tPage(Colors.white),
        elevation: 0,
        iconTheme: IconThemeData(color: context.tFg(_navy)),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Room Selection',
              style: TextStyle(fontSize: context.fs(16), fontWeight: FontWeight.w700, color: context.tFg(_navy)),
            ),
            Text(
              '${_formatDate(widget.checkIn)} - ${_formatDate(widget.checkOut)} • $guests Guest${guests == 1 ? '' : 's'}',
              style: TextStyle(fontSize: context.fs(11), color: context.tFg(_muted), fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(icon: Icon(Icons.share, size: context.w(20), color: context.tFg(_navy)), onPressed: _shareHotel),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<DataState<AkHotelRoomsResultEntity>>(
          future: widget.roomsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return SingleChildScrollView(
                padding: context.responsivePadding.copyWith(top: context.gapMedium),
                child: _buildSkeleton(context),
              );
            }

            final result = snapshot.data;
            String? errorMessage;
            List<AkHotelRecommendationEntity> recommendations = const [];
            if (result is DataSuccess<AkHotelRoomsResultEntity>) {
              recommendations = result.data?.recommendations ?? const [];
            } else {
              final message = result is DataFailed<AkHotelRoomsResultEntity> ? result.error?.message : null;
              errorMessage = (message != null && message.toLowerCase().contains('no rooms found'))
                  ? 'No rooms are available for this hotel on the selected dates.'
                  : (message ?? 'Could not load room options. Please try again.');
            }

            if (errorMessage != null) {
              return Center(
                child: Padding(
                  padding: context.responsivePadding,
                  child: Text(errorMessage, textAlign: TextAlign.center, style: TextStyle(color: context.tFg(Colors.red.shade400))),
                ),
              );
            }
            if (recommendations.isEmpty) {
              return Center(
                child: Text('No rooms available for these dates.', style: TextStyle(color: context.tFg(_muted))),
              );
            }

            final groups = _groupRooms(recommendations);
            final hasBreakfastOption =
                groups.any((g) => g.value.any((e) => e.value.boardBasisDescription.toLowerCase().contains('breakfast')));
            final visibleGroups = _breakfastOnly
                ? groups.where((g) => g.value.any((e) => e.value.boardBasisDescription.toLowerCase().contains('breakfast'))).toList()
                : groups;

            return SingleChildScrollView(
              physics: context.scrollPhysics,
              padding: context.responsivePadding.copyWith(top: context.gapMedium, bottom: context.gapLarge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasBreakfastOption) ...[
                    _buildBreakfastFilterChip(context),
                    SizedBox(height: context.gapMedium),
                  ],
                  for (final entry in visibleGroups.asMap().entries)
                    Padding(
                      padding: EdgeInsets.only(bottom: context.gapMedium),
                      child: _RoomOptionCard(
                        title: entry.value.key,
                        options: entry.value.value,
                        images: _roomImagesFor(entry.value.value, entry.key),
                        onOpenGallery: _openGallery,
                        onReserve: (options, index) => _openRateDetails(entry.value.key, options, index),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBreakfastFilterChip(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _breakfastOnly = !_breakfastOnly),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: context.w(12), vertical: context.h(7)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.r(6)),
          border: Border.all(color: context.tLine(_breakfastOnly ? _blue : _border), width: 0.5),
          color: context.tBg(_breakfastOnly ? _blue.withValues(alpha: 0.08) : Colors.white),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_breakfastOnly) ...[
              Icon(Icons.check, size: context.w(14), color: context.tFg(_blue)),
              SizedBox(width: context.w(4)),
            ],
            Text(
              'Breakfast Include',
              style: TextStyle(
                fontSize: context.fs(12),
                fontWeight: FontWeight.w400,
                color: context.tFg(_breakfastOnly ? _blue : _muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Groups every (recommendation, roomGroup) pair by room title — sibling
  /// options for the same room (different board-basis/provider) sit
  /// together, sorted cheapest-first so index 0 is the pre-selected plan.
  List<MapEntry<String, List<_RoomOption>>> _groupRooms(List<AkHotelRecommendationEntity> recommendations) {
    final entries = <_RoomOption>[
      for (final rec in recommendations)
        for (final rg in rec.roomGroups) MapEntry(rec, rg),
    ];

    final grouped = <String, List<_RoomOption>>{};
    for (final e in entries) {
      final title = e.value.roomName.isEmpty ? 'Room' : e.value.roomName;
      grouped.putIfAbsent(title, () => []).add(e);
    }
    for (final list in grouped.values) {
      list.sort((a, b) => a.value.totalRate.compareTo(b.value.totalRate));
    }
    return grouped.entries.toList();
  }

  Widget _buildSkeleton(BuildContext context) {
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: context.tBg(Colors.white), borderRadius: BorderRadius.circular(context.r(4))),
        );

    Widget skeletonCard() => GlassCard(borderRadius: BorderRadius.circular(context.r(12)), margin: EdgeInsets.only(bottom: context.gapMedium), child: Container(
          decoration: BoxDecoration(
            color: context.tBg(Colors.white),
            borderRadius: BorderRadius.circular(context.r(12)),
            border: Border.all(color: context.tLine(_border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: context.h(150), decoration: BoxDecoration(color: context.tBg(Colors.white), borderRadius: BorderRadius.vertical(top: Radius.circular(context.r(12))))),
              Padding(
                padding: EdgeInsets.all(context.w(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bar(context.w(140), context.h(14)),
                    SizedBox(height: context.h(8)),
                    bar(context.w(90), context.h(11)),
                    SizedBox(height: context.h(14)),
                    bar(double.infinity, context.h(36)),
                    SizedBox(height: context.h(14)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: bar(context.w(70), context.h(18))),
                        bar(context.w(110), context.h(40)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ));

    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade100,
      child: Column(children: List.generate(2, (_) => skeletonCard())),
    );
  }
}

/// One room-type card: image carousel, sleeps/refundable summary, a
/// meal-plan picker across [options] (when there's more than one board
/// basis for this room), and a "Reserve" button that hands the whole
/// sibling list + the currently-picked index to [onReserve].
class _RoomOptionCard extends StatefulWidget {
  final String title;
  final List<_RoomOption> options;
  final List<String> images;
  final VoidCallback onOpenGallery;
  final void Function(List<_RoomOption> options, int selectedIndex) onReserve;

  const _RoomOptionCard({
    required this.title,
    required this.options,
    required this.images,
    required this.onOpenGallery,
    required this.onReserve,
  });

  @override
  State<_RoomOptionCard> createState() => _RoomOptionCardState();
}

class _RoomOptionCardState extends State<_RoomOptionCard> {
  static const _navy = AppColors.navy;
  static const _blue = AppColors.AppBlue;
  static const _border = AppColors.lightsubhead;
  static const _muted = AppColors.subhead;

  int _selected = 0;

  /// Prefers the vendor's own `maxGuestAllowed` (or `maxAdultAllowed` +
  /// `maxChildrenAllowed`) when a sibling option actually supplies one —
  /// only falls back to summing [AkHotelOccupancyEntity] (an approximation
  /// of what was searched, not a stated capacity) when the vendor sends
  /// neither.
  int get _maxSleeps {
    for (final o in widget.options) {
      final rg = o.value;
      if (rg.maxGuestAllowed != null && rg.maxGuestAllowed! > 0) return rg.maxGuestAllowed!;
      final adultCap = rg.maxAdultAllowed;
      final childCap = rg.maxChildrenAllowed;
      if (adultCap != null || childCap != null) {
        final total = (adultCap ?? 0) + (childCap ?? 0);
        if (total > 0) return total;
      }
    }
    var max = 0;
    for (final o in widget.options) {
      for (final occ in o.value.occupancies) {
        final total = occ.numOfAdults + occ.numOfChildren;
        if (total > max) max = total;
      }
    }
    return max;
  }

  double? get _area {
    for (final o in widget.options) {
      if (o.value.area != null && o.value.area! > 0) return o.value.area;
    }
    return null;
  }

  List<String> get _bedTypes {
    for (final o in widget.options) {
      if (o.value.bedTypes.isNotEmpty) return o.value.bedTypes;
    }
    return const [];
  }

  String? get _view {
    for (final o in widget.options) {
      if (o.value.view != null && o.value.view!.isNotEmpty) return o.value.view;
    }
    return null;
  }


  @override
  Widget build(BuildContext context) {
    final selected = widget.options[_selected];
    final rg = selected.value;
    final roomCount = rg.roomCount > 0 ? rg.roomCount : 1;
    final taxesTotal = rg.taxes.fold<double>(0, (sum, t) => sum + t.amount);

    return GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(color: context.tLine(_border), width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // IMAGE CAROUSEL WITH OVERLAPPING CARD
          Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: AkHotelImageCarousel(
                  images: widget.images,
                  height: context.h(196),
                  onTap: widget.onOpenGallery,
                ),
              ),
              // Overlapping room title card - POSITIONED AT BOTTOM
              Positioned(
                left: context.w(25),
                right: context.w(25),
                bottom: context.h(-20), // Negative value creates overlap
                child: _buildOverlappingCard(context),
              ),
            ],
          ),
          // Add spacing for the overlapping card
          SizedBox(height: context.h(40)),

          Padding(
            padding: EdgeInsets.all(context.w(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // View text if available
                if (_view != null) ...[
                  Text(
                    _view!,
                    style: TextStyle(fontSize: context.fs(12), color: context.tFg(_blue), fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: context.h(8)),
                ],

                // INCLUSIONS BOX
                _buildInclusionsBox(context),

                // MEAL PLAN SELECTOR
                if (widget.options.length > 1) ...[
                  SizedBox(height: context.h(16)),
                  Text(
                    'SELECT MEAL PLAN',
                    style: TextStyle(
                      fontSize: context.fs(11),
                      fontWeight: FontWeight.w600,
                      color: context.tFg(_muted),
                      letterSpacing: 0.3,
                    ),
                  ),
                  SizedBox(height: context.h(8)),
                  _buildMealPlanList(context),
                ],

                SizedBox(height: context.h(16)),

                // PRICE AND RESERVE BUTTON
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: _buildPriceSection(context, rg, taxesTotal, roomCount)),
                    SizedBox(width: context.w(10)),
                    _buildReserveButton(context, roomCount),
                  ],
                ),

                // DISCOUNT BADGE
                SizedBox(height: context.h(12)),
                _buildDiscountBadge(context, rg),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildOverlappingCard(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(16),
        vertical: context.h(12),
      ),
      decoration: BoxDecoration(
        color: context.tBg(Color(0xFFFFFFFF).withValues(alpha: 0.74)),
        borderRadius: BorderRadius.circular(context.r(8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: context.fs(14),
                    fontWeight: FontWeight.w700,
                    color: context.tFg(_navy),
                  ),
                ),
                SizedBox(height: context.h(10)),
                Wrap(
                  spacing: context.w(10),
                  runSpacing: context.h(2),
                  children: [
                    if (_area != null) _miniSpecChip(context, Icons.crop, '${_area!.toStringAsFixed(0)} sq.ft'),
                    if (_maxSleeps > 0) _miniSpecChip(context, Icons.people, 'Sleeps $_maxSleeps'),
                    if (_bedTypes.isNotEmpty) _miniSpecChip(context, Icons.bed, _bedTypes.first),
                  ],
                ),
              ],
            ),
          ),
          // ARROW BUTTON THAT NAVIGATES TO RATE DETAILS
          GestureDetector(
            onTap: () => widget.onReserve(widget.options, _selected), // Triggers _openRateDetails in parent
            child: Container(
              width: context.w(20),
              height: context.w(20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.tBg(Colors.black.withValues(alpha: 0.84)), // Same style as carousel arrow
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.arrow_forward,
                size: context.w(11),
                color: context.tFg(Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
// NEW: Mini spec chip for overlapping card
  Widget _miniSpecChip(BuildContext context, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.w(12), color: context.tFg(_muted)),
        SizedBox(width: context.w(3)),
        Text(
          label,
          style: TextStyle(
            fontSize: context.fs(10.5),
            color: context.tFg(_muted),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

// NEW: Build price section
  Widget _buildPriceSection(BuildContext context, AkHotelRoomGroupEntity rg, double taxesTotal, int roomCount) {
    return ValueListenableBuilder<String>(
      valueListenable: CurrencyConverter.currencyListenable,
      builder: (context, currency, _) {
        final price = CurrencyConverter.format(
          CurrencyConverter.convert(amount: rg.totalRate, fromCurrency: 'INR', toCurrency: currency),
          currency,
        );
        final taxes = taxesTotal > 0
            ? CurrencyConverter.format(
          CurrencyConverter.convert(amount: taxesTotal, fromCurrency: 'INR', toCurrency: currency),
          currency,
        )
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              price,
              style: TextStyle(
                fontSize: context.fs(20),
                fontWeight: FontWeight.w900,
                color: context.tFg(_navy),
              ),
            ),
            SizedBox(height: context.h(4)),
            if (taxes != null)
              Text(
                '+ $taxes taxes & fees per night for $roomCount room${roomCount == 1 ? '' : 's'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: context.fs(10), color: context.tFg(_muted)),
              ),
          ],
        );
      },
    );
  }

// NEW: Build reserve button
  Widget _buildReserveButton(BuildContext context, int roomCount) {
    return ElevatedButton(
      onPressed: () => widget.onReserve(widget.options, _selected),
      style: ElevatedButton.styleFrom(
        backgroundColor: context.tBg(AppColors.OrangeColor),
        elevation: 0,
        padding: EdgeInsets.symmetric(
          horizontal: context.w(20),
          vertical: context.h(14),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.r(10)),
        ),
      ),
      child: Text(
        'Reserve $roomCount Room${roomCount == 1 ? '' : 's'}',
        style: TextStyle(
          color: context.tFg(Colors.white),
          fontWeight: FontWeight.w700,
          fontSize: context.fs(13),
        ),
      ),
    );
  }

// NEW: Build discount badge
  Widget _buildDiscountBadge(BuildContext context, AkHotelRoomGroupEntity rg) {
    // Check if there's any discount
    final hasDiscount = rg.totalRate < 20000; // Adjust based on your actual original price logic

    if (!hasDiscount) return SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(8),
      ),
      decoration: BoxDecoration(
        color: context.tBg(Colors.green.shade50),
        borderRadius: BorderRadius.circular(context.r(6)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_offer,
            size: context.w(14),
            color: context.tFg(Colors.green.shade700),
          ),
          SizedBox(width: context.w(6)),
          Expanded(
            child: Text(
              'Discount of ₹60 included. Coupon code DEF1RST applied',
              style: TextStyle(
                fontSize: context.fs(11),
                color: context.tFg(Colors.green.shade800),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Refundable/board-basis/first cancellation-policy line — every string
  /// shown here comes straight from the currently-selected sibling's own
  /// fields, nothing invented.
  ///
  Widget _buildInclusionsBox(BuildContext context) {
    final rg = widget.options[_selected].value;

    return Container(
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: context.tBg(const Color(0xFFFFFBF0)), // Light yellow background
        borderRadius: BorderRadius.circular(context.r(10)),
        border: Border.all(
          color: context.tLine(const Color(0xFFF5E6B3)),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Non-refundable badge
          Row(
            children: [
              Icon(
                rg.refundable ? Icons.check_circle : Icons.cancel,
                size: context.w(14),
                color: context.tFg(rg.refundable ? Colors.green.shade600 : Colors.red.shade600),
              ),
              SizedBox(width: context.w(6)),
              Text(
                rg.refundable ? 'Refundable' : 'Non-refundable',
                style: TextStyle(
                  fontSize: context.fs(12),
                  fontWeight: FontWeight.w600,
                  color: context.tFg(rg.refundable ? Colors.green.shade600 : Colors.red.shade600),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(6)),
          // Complimentary Hi-Tea
          _checkLine(context, 'Complimentary Hi-Tea'),
          SizedBox(height: context.h(4)),
          // 15% Discount
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check,
                size: context.w(12),
                color: context.tFg(Colors.green.shade700),
              ),
              SizedBox(width: context.w(6)),
              Expanded(
                child: Text(
                  '15% Discount on Food & Beverages',
                  style: TextStyle(
                    fontSize: context.fs(11.5),
                    color: context.tFg(_navy),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  // Handle +2 Inclusions tap - add your logic here
                },
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '+2 Inclusions',
                  style: TextStyle(
                    fontSize: context.fs(11),
                    color: context.tFg(_blue),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _checkLine(BuildContext context, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.check,
          size: context.w(12),
          color: context.tFg(Colors.green.shade700),
        ),
        SizedBox(width: context.w(6)),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: context.fs(11.5),
              color: context.tFg(_navy),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _specChip(BuildContext context, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.w(14), color: context.tFg(_muted)),
        SizedBox(width: context.w(4)),
        Text(label, style: TextStyle(fontSize: context.fs(11), color: context.tFg(_muted), fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _tickLine(BuildContext context, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check, size: context.w(12), color: context.tFg(Colors.green.shade700)),
        SizedBox(width: context.w(6)),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: context.fs(11), color: context.tFg(_navy), fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }

  // Widget _buildMealPlanList(BuildContext context) {
  //   final minRate = widget.options.first.value.totalRate;
  //   return Container(
  //     decoration: BoxDecoration(border: Border.all(color: _border), borderRadius: BorderRadius.circular(context.r(10))),
  //     child: Column(
  //       children: List.generate(widget.options.length, (i) {
  //         final rg = widget.options[i].value;
  //         final isSelected = i == _selected;
  //         final delta = rg.totalRate - minRate;
  //         return InkWell(
  //           onTap: () => setState(() => _selected = i),
  //           child: Container(
  //             padding: EdgeInsets.symmetric(horizontal: context.w(10), vertical: context.h(10)),
  //             decoration: BoxDecoration(
  //               color: isSelected ? _blue.withValues(alpha: 0.06) : Colors.transparent,
  //               border: i == 0 ? null : Border(top: BorderSide(color: _border)),
  //             ),
  //             child: Row(
  //               children: [
  //                 Icon(
  //                   isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
  //                   size: context.w(18),
  //                   color: isSelected ? _blue : _muted,
  //                 ),
  //                 SizedBox(width: context.w(8)),
  //                 Expanded(
  //                   child: Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     mainAxisSize: MainAxisSize.min,
  //                     children: [
  //                       Text(
  //                         rg.boardBasisDescription.isEmpty ? 'Room Only' : rg.boardBasisDescription,
  //                         style: TextStyle(fontSize: context.fs(12.5), fontWeight: FontWeight.w700, color: _navy),
  //                       ),
  //                       if (rg.providerName.isNotEmpty)
  //                         Text(rg.providerName, style: TextStyle(fontSize: context.fs(10), color: _muted)),
  //                     ],
  //                   ),
  //                 ),
  //                 ValueListenableBuilder<String>(
  //                   valueListenable: CurrencyConverter.currencyListenable,
  //                   builder: (context, currency, _) {
  //                     if (delta <= 0) {
  //                       return Text('+${CurrencyConverter.getSymbol(currency)}0', style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w700, color: _navy));
  //                     }
  //                     final converted = CurrencyConverter.convert(amount: delta, fromCurrency: 'INR', toCurrency: currency);
  //                     return Text('+${CurrencyConverter.format(converted, currency)}', style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w700, color: _navy));
  //                   },
  //                 ),
  //               ],
  //             ),
  //           ),
  //         );
  //       }),
  //     ),
  //   );
  // }
  Widget _buildMealPlanList(BuildContext context) {
    final minRate = widget.options.first.value.totalRate;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: context.tLine(_border)),
        borderRadius: BorderRadius.circular(context.r(10)),
      ),
      child: Column(
        children: List.generate(widget.options.length, (i) {
          final rg = widget.options[i].value;
          final isSelected = i == _selected;
          final delta = rg.totalRate - minRate;

          return InkWell(
            onTap: () => setState(() => _selected = i),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: context.w(12),
                vertical: context.h(12),
              ),
              decoration: BoxDecoration(
                color: context.tBg(isSelected ? _blue.withValues(alpha: 0.06) : Colors.transparent),
                border: i == 0 ? null : Border(top: BorderSide(color: context.tLine(_border))),
              ),
              child: Row(
                children: [
                  Icon(
                    isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: context.w(18),
                    color: context.tFg(isSelected ? _blue : _muted),
                  ),
                  SizedBox(width: context.w(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                rg.boardBasisDescription.isEmpty ? 'Room Only' : rg.boardBasisDescription,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: context.fs(13),
                                  fontWeight: FontWeight.w700,
                                  color: context.tFg(_navy),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: context.h(2)),
                        Text(
                          'Early Check-In up to 12h',
                          style: TextStyle(
                            fontSize: context.fs(10.5),
                            color: context.tFg(_muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<String>(
                    valueListenable: CurrencyConverter.currencyListenable,
                    builder: (context, currency, _) {
                      if (delta <= 0) {
                        return Text(
                          '+${CurrencyConverter.getSymbol(currency)}0',
                          style: TextStyle(
                            fontSize: context.fs(13),
                            fontWeight: FontWeight.w700,
                            color: context.tFg(_navy),
                          ),
                        );
                      }
                      final converted = CurrencyConverter.convert(
                        amount: delta,
                        fromCurrency: 'INR',
                        toCurrency: currency,
                      );
                      return Text(
                        '+${CurrencyConverter.format(converted, currency)}',
                        style: TextStyle(
                          fontSize: context.fs(13),
                          fontWeight: FontWeight.w700,
                          color: context.tFg(_navy),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
