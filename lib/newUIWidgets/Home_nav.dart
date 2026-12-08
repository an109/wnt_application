import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';

/// Home bottom bar from the "MAIN HOME" Figma frame: Home, Booking, the AI
/// button, Offer and Wishlist (indices 0–3, AI excluded).
///
/// Flat white bar that touches the bottom edge of the screen. The AI button
/// is lifted above the bar top as a floating center FAB. Pass an optional
/// [scrollController] to enable hide-on-scroll.
class CustomBottomNav extends StatefulWidget {
  final int currentIndex;
  final Function(int) onItemSelected;
  final VoidCallback? onCenterTap;
  final ScrollController? scrollController;

  /// Optional key on the center AI button (used by the festive Santa tour).
  final GlobalKey? aiButtonKey;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
    this.onCenterTap,
    this.scrollController,
    this.aiButtonKey,
  });

  // static const _items = [
  //   ('assets/icons/home.svg', 'Home'),
  //   // ('assets/icons/bookingnav.png', 'Booking'),
  //   ('assets/home/nav_trip.svg', 'Booking'),
  //   ('assets/home/nav_offer.svg', 'Offer'),
  //   ('assets/home/nav_wishlist.svg', 'Wishlist'),
  // ];
  static const _items = [
    // Format: (Unselected Icon Path, Selected Icon Path, Label)
    ('assets/icons/home.png', 'assets/icons/home_filled.png', 'Home'),
    ('assets/icons/bookingnav.png', 'assets/icons/booking_filled.png', 'Booking'),
    ('assets/icons/offernav.png', 'assets/icons/offer_filled.png', 'Offer'),
    ('assets/icons/wishlist.png', 'assets/icons/wishlist_filled.png', 'Wishlist'),
  ];

  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav>
    with SingleTickerProviderStateMixin {
  bool _visible = true;
  double _lastOffset = 0;

  /// Spins the AI image clockwise around its centre: one full turn per
  /// second, looping.
  late final AnimationController _aiSpin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void initState() {
    super.initState();
    widget.scrollController?.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting.
    if (MediaQuery.disableAnimationsOf(context)) {
      _aiSpin.stop();
    } else if (!_aiSpin.isAnimating) {
      _aiSpin.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant CustomBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _aiSpin.dispose();
    super.dispose();
  }

  void _onScroll() {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final offset = controller.offset;
    final delta = offset - _lastOffset;
    _lastOffset = offset;

    if (offset <= 8 && !_visible) {
      setState(() => _visible = true);
      return;
    }
    if (delta > 6 && _visible) {
      setState(() => _visible = false);
    } else if (delta < -6 && !_visible) {
      setState(() => _visible = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final barHeight = context.fx(68);
    // final aiSize = context.fx(65); // old thrisha.png orb diameter (AiScanButton sizes itself)
    final aiLift = context.fx(20);   // how far it peeks above the bar top
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    // The Stack gets extra height on top so the lifted AI button isn't clipped.
    final stackHeight = barHeight + aiLift;

    Widget item(int i) => Expanded(
      child: _NavItem(
        icon: CustomBottomNav._items[i].$1,
        selectedIcon: CustomBottomNav._items[i].$2, // Added this
        label: CustomBottomNav._items[i].$3,
        // label: CustomBottomNav._items[i].$2,
        selected: widget.currentIndex == i,
        onTap: () => widget.onItemSelected(i),
      ),
    );

    // ── AI button: outer white ring + inner gradient + orb ─────────────
    final aiButton = GestureDetector(
      onTap: widget.onCenterTap,
      // Old AI orb (thrisha.png) replaced by the Figma "scan" button below.
      // child: Container(
      //   width: aiSize,
      //   height: aiSize,
      //   decoration: BoxDecoration(
      //     shape: BoxShape.circle,
      //     color: Colors.white, // socket ring that blends with the bar
      //     // boxShadow: [
      //     //   BoxShadow(
      //     //     color: Colors.black.withOpacity(0.08),
      //     //     blurRadius: context.fx(10),
      //     //     offset: Offset(0, context.fx(4)),
      //     //   ),
      //     // ],
      //   ),
      //   // padding: EdgeInsets.all(context.fx(2)), // white ring thickness
      //   child: Container(
      //     // decoration: const BoxDecoration(
      //     //   shape: BoxShape.circle,
      //     //   gradient: LinearGradient(
      //     //     begin: Alignment.topLeft,
      //     //     end: Alignment.bottomRight,
      //     //     colors: [
      //     //       Color(0xFF5EB8FF),
      //     //       Color(0xFFD66BFF),
      //     //     ],
      //     //   ),
      //     // ),
      //     // padding: EdgeInsets.all(context.fx(3)),
      //     // Clockwise turn around the image's centre (RotationTransition
      //     // turns clockwise for increasing values); the white ring stays still.
      //     child: ClipOval(
      //       // child: Image.asset(
      //       //   TrishaStyle.orbAsset,
      //       child: Image.asset(
      //         'assets/trisha/thrisha.png',
      //         fit: BoxFit.cover,
      //         gaplessPlayback: true,
      //         filterQuality: FilterQuality.medium,
      //         errorBuilder: (_, __, ___) => Image.asset(
      //           'assets/Newgif/home_ai.gif',
      //           fit: BoxFit.cover,
      //         ),
      //       ),
      //     ),
      //   ),
      // ),
      child: const AiScanButton(),
    );

    // Dark mode: floating frosted-glass pill (Figma dark design).
    if (context.palette.isDark) {
      return _wrapHideOnScroll(_buildGlassBar(context, item));
    }

    // ── Flat white bar body ───────────────────────────────────────────
    final barBody = Container(
      width: double.infinity,
      height: barHeight,
      decoration: BoxDecoration(
        color: context.palette.isDark ? context.palette.glass : Colors.white,
        border: context.palette.isDark
            ? Border(top: BorderSide(color: context.palette.border))
            : null,
        // borderRadius: BorderRadius.only(
        //   topLeft: Radius.circular(28),
        //   topRight: Radius.circular(28),
        // ),
      ),
      child: Padding(
        // Lift labels so they clear the iOS home indicator.
        padding: EdgeInsets.only(bottom: isIOS ? context.fx(6) : 0),
        child: Row(
          children: [
            item(0),
            item(1),
            // Middle slot is reserved empty; the AI button is stacked over it.
            Expanded(child: SizedBox.shrink()),
            item(2),
            item(3),
          ],
        ),
      ),
    );

    // ── Combined bar (bar body + AI button above it) ──────────────────
    final bar = Container(
      width: double.infinity,
      height: stackHeight,
      color: Colors.transparent,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Bar sits at the bottom of the stack.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
                // boxShadow: [
                //   BoxShadow(
                //     color: Color(0x14000000),
                //     blurRadius: 12,
                //     offset: Offset(0, -2),
                //   ),
                // ],
              ),
              child: barBody,
            ),
          ),

          // AI button floats above the bar top, centered horizontally.
          Positioned(
            top: 0,
            // child: aiButton,
            // Keyed so Santa's home tour can spotlight the AI button.
            child: KeyedSubtree(key: widget.aiButtonKey, child: aiButton),
          ),
        ],
      ),
    );

    // ── iOS home-indicator overlay (drawn inside the white bar) ────────
    Widget withHomeIndicator = bar;
    if (isIOS) {
      withHomeIndicator = Stack(
        alignment: Alignment.bottomCenter,
        children: [
          bar,
          Positioned(
            bottom: context.fx(8),
            child: Container(
              width: context.fx(134),
              height: context.fx(5),
              decoration: BoxDecoration(
                color: context.palette.pick(const Color(0xFF3B3B3B), const Color(0xFFDADADF)),
                borderRadius: BorderRadius.circular(context.fx(3)),
              ),
            ),
          ),
        ],
      );
    }

    return _wrapHideOnScroll(withHomeIndicator);
  }

  /// Slides the bar out while scrolling down (when a controller is given).
  Widget _wrapHideOnScroll(Widget child) {
    if (widget.scrollController == null) return child;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOut,
      offset: _visible ? Offset.zero : const Offset(0, 1.3),
      child: child,
    );
  }

  /// Dark mode bar: a rounded glass pill floating above the bottom edge,
  /// with the AI button in a matching glass circle over its centre.
  Widget _buildGlassBar(BuildContext context, Widget Function(int) item) {
    // Figma "Frame 1": 74px tall, radius 44, padding 12/16, 22px above the
    // bottom edge (or the system gesture area, whichever is larger).
    final barHeight = context.fx(74);
    final aiSize = context.fx(74);
    final aiLift = context.fx(26); // how far the AI circle rises above the pill
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomGap = safeBottom > context.fx(22) ? safeBottom : context.fx(22);
    final side = context.fx(11);
    final iconBox = context.fx(AiScanIcon.useRoboGif ? 58 : 44);

    final pill = _Glass(
      radius: context.fx(44),
      dense: true,
      child: SizedBox(
        height: barHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.fx(16)),
          child: Row(
            children: [
              item(0),
              item(1),
              SizedBox(width: aiSize + context.fx(4)),
              item(2),
              item(3),
            ],
          ),
        ),
      ),
    );

    final aiButton = GestureDetector(
      onTap: widget.onCenterTap,
      child: KeyedSubtree(
        key: widget.aiButtonKey,
        child: _Glass(
          radius: aiSize / 2,
          child: SizedBox(
            width: aiSize,
            height: aiSize,
            child: Center(
              child: OverflowBox(
                maxWidth: iconBox,
                maxHeight: iconBox,
                child: AiScanIcon(size: iconBox),
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, bottomGap),
      child: SizedBox(
        height: barHeight + aiLift,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(left: 0, right: 0, bottom: 0, child: pill),
            Positioned(top: 0, child: aiButton),
          ],
        ),
      ),
    );
  }
}

/// Nav glass: the shared iOS-style liquid glass with Figma's settings
/// (rgba(255,255,255,0.1) fill, Frost 4, bright lit rim, inner depth glow,
/// colour fringes).
class _Glass extends StatelessWidget {
  final double radius;
  final Widget child;

  /// Less see-through (the pill), so labels stay readable over busy
  /// content; the AI circle stays clear.
  final bool dense;

  const _Glass({required this.radius, required this.child, this.dense = false});

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      borderRadius: BorderRadius.circular(radius),
      // Real shader glass: the bar floats outside the scroll view, so it
      // can refract the page scrolling under it.
      refract: true,
      frost: dense ? 8 : 4,
      // Pill: smoky, mostly opaque so labels stay readable; AI circle:
      // Figma's rgba(255,255,255,0.1).
      color: dense ? const Color(0x1AFFFFFF) : const Color(0x33FFFFFF),
      child: child,
    );
  }
}

// ======================================================================
// NAVIGATION ITEM
// ======================================================================

class _NavItem extends StatelessWidget {
  final String icon;
  final String selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Color itemColor = selected
        ? AppColors.AppBlue
        : p.pick(const Color(0xFF757575), Colors.white);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // SvgPicture.asset(
          //   icon,
          //   width: context.fx(24),
          //   height: context.fx(24),
          //   colorFilter: ColorFilter.mode(itemColor, BlendMode.srcIn),
          // ),
          Image.asset(
            selected ? selectedIcon : icon,
            width: context.fx(24),
            height: context.fx(24),
            // Removed colorFilter because PNGs usually have their own colors.
            // Dark mode: white outline icons so they stay visible.
            color: p.isDark && !selected ? Colors.white : null,
            colorBlendMode: p.isDark && !selected ? BlendMode.srcIn : null,
          ),
          SizedBox(height: context.fx(4)),
          Text(
            label,
            style: TextStyle(
              fontSize: context.ffs(11),
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: itemColor,
            ),
          ),
        ],
      ),
    );
  }
}
