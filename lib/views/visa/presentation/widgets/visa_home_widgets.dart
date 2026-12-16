import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../Visa_popularDestinaton/domain/entities/visa_destination_entity.dart';
import '../utils/visa_rules.dart';
import '../utils/visa_theme.dart';
import 'visa_flag.dart';

/// One option of a filter dropdown; a null [value] means "any".
class VisaFilterOption<T> {
  final T? value;
  final String label;
  final int count;
  const VisaFilterOption(this.value, this.label, this.count);
}

/// White pill filter of the Visa home hero (Figma 1892:7340).
class VisaFilterChip extends StatelessWidget {
  final String iconAsset;
  final double iconWidth;
  final double iconHeight;
  final String label;
  final String value;
  final bool active;
  final void Function(BuildContext chipContext) onTap;

  const VisaFilterChip({
    super.key,
    required this.iconAsset,
    required this.label,
    required this.value,
    required this.onTap,
    this.active = false,
    this.iconWidth = 20,
    this.iconHeight = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (chipContext) => GestureDetector(
        onTap: () => onTap(chipContext),
        child: GlassCard(borderRadius: BorderRadius.circular(24), child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: context.isDarkMode ? const Color(0x1FFFFFFF) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: active
                    ? VisaColors.primary
                    : (context.isDarkMode ? const Color(0x33FFFFFF) : Colors.white)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(iconAsset,
                  width: iconWidth,
                  height: iconHeight,
                  colorFilter: context.isDarkMode ? const ColorFilter.mode(Colors.white70, BlendMode.srcIn) : null),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 60.5, maxWidth: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: visaText(8, weight: FontWeight.w600, color: VisaColors.text),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: visaText(12, weight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 5),
                        RotatedBox(
                          quarterTurns: 1,
                          child: SvgPicture.asset(
                            'assets/visa/ic_chevron.svg',
                            colorFilter: context.isDarkMode ? const ColorFilter.mode(Colors.white70, BlendMode.srcIn) : null,
                            width: 3.85,
                            height: 6.51,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        )),
      ),
    );
  }
}

/// Dropdown of a filter chip (Figma "Visa type" / "type" / "Docume…").
Future<VisaFilterOption<T>?> showVisaFilterMenu<T>(
  BuildContext chipContext,
  List<VisaFilterOption<T>> options,
  T? selected,
) {
  final box = chipContext.findRenderObject() as RenderBox;
  final overlay = Overlay.of(chipContext).context.findRenderObject() as RenderBox;
  final topLeft = box.localToGlobal(Offset(0, box.size.height + 6), ancestor: overlay);
  return showMenu<VisaFilterOption<T>>(
    context: chipContext,
    color: chipContext.isDarkMode ? const Color(0xFF1C1C1F) : Colors.white,
    elevation: 6,
    constraints: const BoxConstraints(minWidth: 150, maxWidth: 230),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    position: RelativeRect.fromRect(
      topLeft & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      for (final o in options)
        PopupMenuItem<VisaFilterOption<T>>(
          value: o,
          height: 34,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: o.label,
                  style: visaText(10,
                      weight: o.value == selected ? FontWeight.w600 : FontWeight.w500,
                      color: o.value == selected ? VisaColors.primary : VisaColors.title),
                ),
                TextSpan(text: '  (${o.count})', style: visaText(10, color: VisaColors.text)),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Horizontal row of round destination photos (Figma 1811:7636).
class VisaPopularCircles extends StatelessWidget {
  final List<VisaPopularDestinationEntity> destinations;
  final ValueChanged<VisaPopularDestinationEntity> onTap;

  const VisaPopularCircles({super.key, required this.destinations, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: destinations.length,
        separatorBuilder: (_, __) => const SizedBox(width: 18),
        itemBuilder: (_, i) {
          final d = destinations[i];
          return GestureDetector(
            onTap: () => onTap(d),
            child: SizedBox(
              width: 54,
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    margin: const EdgeInsets.only(top: 4),
                    padding: EdgeInsets.all(context.isDarkMode ? 2 : 0),
                    decoration: context.isDarkMode
                        // Dark: thin glass ring instead of a drop shadow.
                        ? BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0x1AFFFFFF),
                            border: Border.all(color: const Color(0x4DFFFFFF)),
                          )
                        : const BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 4))],
                          ),
                    child: ClipOval(child: _photo(d.cardImage)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    d.shortName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: visaText(12),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _photo(String url, {String? fallbackAsset}) {
  if (url.isEmpty) {
    return fallbackAsset != null
        ? Image.asset(fallbackAsset, fit: BoxFit.cover)
        : Container(color: const Color(0xFFCBD5E1));
  }
  return CachedNetworkImage(
    imageUrl: url,
    fit: BoxFit.cover,
    placeholder: (_, __) => Container(color: const Color(0xFFE2E8F0)),
    errorWidget: (_, __, ___) => fallbackAsset != null
        ? Image.asset(fallbackAsset, fit: BoxFit.cover)
        : Container(color: const Color(0xFFCBD5E1)),
  );
}

/// "Even The Toughest Visas. Made Simpler" carousel (Figma 1807:7504).
class VisaToughCarousel extends StatefulWidget {
  final List<VisaPopularDestinationEntity> destinations;
  final ValueChanged<VisaPopularDestinationEntity> onOpen;

  const VisaToughCarousel({super.key, required this.destinations, required this.onOpen});

  @override
  State<VisaToughCarousel> createState() => _VisaToughCarouselState();
}

class _VisaToughCarouselState extends State<VisaToughCarousel> {
  static const _fallbacks = [
    'assets/visa/visa_tough_1.jpg',
    'assets/visa/visa_tough_2.jpg',
    'assets/visa/visa_tough_3.jpg',
  ];
  late final PageController _controller;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 224 / 412, initialPage: _initialPage);
    _page = _initialPage;
  }

  int get _initialPage => widget.destinations.length > 1 ? 1 : 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return ClipRect(
      child: SizedBox(
        height: 400,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: 120,
              left: 0,
              right: 0,
              height: 244,
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.destinations.length,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _card(widget.destinations[i], _fallbacks[i % _fallbacks.length]),
                ),
              ),
            ),
            // Curved edges that make the strip look like a lens.
            Positioned(
              top: 0,
              left: (width - 770) / 2 + 11.5,
              width: 770,
              height: 135,
              child: IgnorePointer(
                child: context.isDarkMode
                    ? _darkDome(top: true)
                    : SvgPicture.asset('assets/visa/visa_curve_top.svg', width: 770, height: 135),
              ),
            ),
            Positioned(
              top: 352,
              left: (width - 770) / 2,
              width: 770,
              height: 135,
              child: IgnorePointer(
                child: context.isDarkMode
                    ? _darkDome(top: false)
                    : SvgPicture.asset('assets/visa/visa_curve_bottom.svg', width: 770, height: 135),
              ),
            ),
            Positioned(
              top: 85,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Text(
                    'Even The Toughest Visas.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.marcellusSc(fontSize: 14, height: 20 / 14, letterSpacing: 2.1, color: context.tFg(Colors.black)),
                  ),
                  Text(
                    'Made Simpler',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.marcellusSc(fontSize: 14, height: 20 / 14, letterSpacing: 2.4, color: context.tFg(Colors.black)),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 368,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  onTap: widget.destinations.isEmpty
                      ? null
                      : () => widget.onOpen(widget.destinations[_page]),
                  child: SizedBox(
                    width: 92,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: context.tLine(VisaColors.primary), width: 0.5)),
                          ),
                          child: Text('KNOW MORE',
                              style: visaText(11, weight: FontWeight.w600, color: VisaColors.primary)),
                        ),
                        Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xD6FFFFFF),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: const Color(0x3D000000), width: 2),
                            boxShadow: const [BoxShadow(color: VisaColors.primaryLight, blurRadius: 8.1)],
                          ),
                          child: Transform.rotate(
                            angle: 1.5708,
                            child: SvgPicture.asset('assets/visa/ic_arrow_small.svg', width: 12, height: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Dark replacement for the white lens curves: page-black ovals that
  /// carve the curved top/bottom edges of the strip; the bottom one gets
  /// a thin cyan rim glow like the dark design.
  Widget _darkDome({required bool top}) {
    final page = context.tPage(Colors.white);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: page,
        shape: top
            ? const OvalBorder()
            : const OvalBorder(side: BorderSide(color: Color(0x9980DAFF), width: 1.2)),
        shadows: top ? null : const [BoxShadow(color: Color(0x5580DAFF), blurRadius: 8)],
      ),
      child: const SizedBox(width: 770, height: 135),
    );
  }

  Widget _card(VisaPopularDestinationEntity d, String fallback) {
    final processing = d.fastestProcessing;
    return GestureDetector(
      onTap: () => widget.onOpen(d),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: context.tBg(const Color(0xFFCBD5E1))),
            _photo(d.cardImage, fallbackAsset: fallback),
            if (context.isDarkMode)
              // Dark design: full photo, with the lower part frosted so the
              // flag/name read like the reference's blurred reflection.
              //
              // Blurs a copy of the photo itself rather than using a
              // BackdropFilter: a backdrop blur also samples what lies
              // outside the card (the black page and the gaps between
              // cards), which smeared black streaks into the card edges.
              Positioned.fill(
                child: ClipRect(
                  clipper: const _BottomStripClipper(110),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6, tileMode: TileMode.clamp),
                    child: _photo(d.cardImage, fallbackAsset: fallback),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.center,
                  colors: [context.tBg(Color(0x99000000)), context.tBg(Color(0x00000000))],
                ),
              ),
            ),
            Positioned(
              top: 156,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  VisaFlag(countryCode: d.countryCode, size: 24),
                  const SizedBox(height: 6),
                  Text(d.shortName.toUpperCase(),
                      style: visaText(12, weight: FontWeight.w700, color: Colors.white)),
                  Text(
                    processing == null ? 'VISA MADE EASY' : 'VISA IN ${processing.humanized.toUpperCase()}',
                    style: TextStyle(
                      fontFamily: 'CaveatBrush',
                      fontSize: 10,
                      letterSpacing: 2,
                      color: context.tFg(Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clips to the bottom [height] pixels of the child.
class _BottomStripClipper extends CustomClipper<Rect> {
  final double height;
  const _BottomStripClipper(this.height);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, size.height - height, size.width, size.height);

  @override
  bool shouldReclip(_BottomStripClipper old) => old.height != height;
}
