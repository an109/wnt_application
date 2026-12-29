import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/injection_container.dart' as di;

import '../../../common_widgets/country_flag_image.dart';
import '../../../core/constants/urls.dart';
import '../../../core/utils/storage/shared_preference.dart';
import '../widgets/wander_logo.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// A country the splash screen offers. The currency is what the rest of the
/// app actually consumes, through [PreferencesManager.savePreferredCurrency].
class SplashCountry {
  const SplashCountry({
    required this.isoCode,
    required this.name,
    required this.flag,
    required this.currency,
    this.comingSoon = false,
  });

  final String isoCode;
  final String name;
  final String flag;
  final String currency;

  /// Listed in the dropdown, but not selectable yet.
  final bool comingSoon;

  static const india = SplashCountry(
    isoCode: 'IN',
    name: 'INDIA',
    flag: '\u{1F1EE}\u{1F1F3}',
    currency: 'INR',
  );

  static const all = <SplashCountry>[
    india,
    SplashCountry(
      isoCode: 'AE',
      name: 'UAE',
      flag: '\u{1F1E6}\u{1F1EA}',
      currency: 'AED',
      comingSoon: false,
      // comingSoon: true,
    ),
  ];
}

/// Second beat of the splash flow: the logo settles, then the country row and
/// the plane artwork ease in. Picking a country stores the matching currency
/// and calls [onContinue].
class ChooseCountryScreen extends StatefulWidget {
  const ChooseCountryScreen({super.key, required this.onContinue});

  /// Called with this screen's context once a country is stored, so the
  /// splash owns the decision about where the flow goes next.
  final void Function(BuildContext context) onContinue;

  @override
  State<ChooseCountryScreen> createState() => _ChooseCountryScreenState();
}

class _ChooseCountryScreenState extends State<ChooseCountryScreen>
    with SingleTickerProviderStateMixin {
  static const _entrance = Duration(milliseconds: 1250);

  final _rowKey = GlobalKey();

  late final AnimationController _controller;
  SplashCountry _country = SplashCountry.india;
  bool _isContinuing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _entrance)
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    if (_isContinuing) return;

    final anchor = _rowKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchor == null || overlay == null) return;

    final topLeft = anchor.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = anchor.localToGlobal(
      anchor.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );

    final picked = await showMenu<SplashCountry>(
      context: context,
      color: context.isDarkMode ? const Color(0xF21C1C1F) : Colors.white,
      elevation: context.isDarkMode ? 0 : 8,
      constraints: BoxConstraints(minWidth: anchor.size.width),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.w(14)),
        side: BorderSide(
          color: context.isDarkMode
              ? const Color(0x3380DAFF)
              : const Color(0xFFEDEDF0),
        ),
      ),
      // Hangs off the bottom edge of the row, like a dropdown should.
      position: RelativeRect.fromLTRB(
        topLeft.dx,
        bottomRight.dy + context.w(6),
        overlay.size.width - bottomRight.dx,
        0,
      ),
      items: [
        for (final country in SplashCountry.all)
          PopupMenuItem<SplashCountry>(
            value: country,
            enabled: true,
            height: context.w(42),
            padding: EdgeInsets.symmetric(horizontal: context.w(14)),
            child: _buildMenuRow(country),
          ),
      ],
    );
    if (picked == null || !mounted) return;

    if (picked.comingSoon) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${picked.name} is Coming Soon!'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _country = picked);
    // Let the row repaint with the new country before moving on.
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    await _continue();
  }

  Widget _buildMenuRow(SplashCountry country) {
    final isSelected = country.isoCode == _country.isoCode;
    final isComingSoon = country.comingSoon;

    return Row(
      children: [
        Opacity(
          opacity: isComingSoon ? 0.5 : 1,
          child: CountryFlagImage(
            isoCode: country.isoCode,
            width: context.w(24),
            height: context.w(16),
            borderRadius: context.w(2),
            fallbackFlag: country.flag,
          ),
        ),
        SizedBox(width: context.w(10)),
        Expanded(
          child: Text(
            country.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: context.fs(12.5),
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: 0.3,
              color: isComingSoon
                  ? context.tFg(AppColors.authInk).withValues(alpha: 0.45)
                  : isSelected
                  ? (context.isDarkMode
                      ? const Color(0xFF6CC4FF)
                      : AppColors.AppBlue)
                  : context.tFg(AppColors.authInk),
            ),
          ),
        ),
        if (isComingSoon)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.w(8),
              vertical: context.w(3),
            ),
            decoration: BoxDecoration(
              color: AppColors.OrangeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(context.w(20)),
            ),
            child: Text(
              'COMING SOON',
              style: TextStyle(
                fontSize: context.fs(8.5),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: context.tFg(AppColors.OrangeColor),
              ),
            ),
          )
        else if (isSelected)
          Icon(
            Icons.check_rounded,
            size: context.w(15),
            color: context.tFg(AppColors.AppBlue),
          ),
      ],
    );
  }

  Future<void> _continue() async {
    if (_isContinuing) return;
    setState(() => _isContinuing = true);

    final prefs = di.sl<PreferencesManager>();
    await prefs.saveSelectedCountry(_country.isoCode);
    Urls.setCountry(_country.isoCode);
    // India and UAE use separate servers: drop a session from the other one.
    await prefs.dropSessionFromOtherBackend();
    // The user chose explicitly, so stop re-detecting from their IP.
    await prefs.savePreferredCurrency(_country.currency);
    await prefs.setCurrencyAutoDetect(false);

    if (!mounted) return;
    widget.onContinue(context);
  }

  Animation<double> _step(double begin, double end) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: Curves.easeOutQuint),
    );
  }

  Widget _rise(Animation<double> animation, Widget child) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, inner) {
        final t = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, context.w(14) * (1 - t)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }

  /// The arc and plane arrive as if they were shed by the logo: they start
  /// small, up where the mark is, and glide down into place at the bottom.
  Widget _descendFromLogo(Animation<double> animation, Widget child) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, inner) {
        final t = animation.value.clamp(0.0, 1.0);
        final rest = 1 - t;
        return Opacity(
          opacity: Curves.easeOutSine.transform(t),
          child: Transform.translate(
            // At rest the art sits at the bottom; at t=0 it is lifted up to
            // roughly where the mark sits.
            offset: Offset(0, -context.hp(38) * rest),
            child: Transform.scale(
              scale: 0.45 + (0.55 * t),
              alignment: Alignment.bottomCenter,
              child: inner,
            ),
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.tPage(Colors.white),
      body: Stack(
        children: [
          // Plane and arc sit flush with the bottom edge.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _descendFromLogo(
              _step(0.18, 1.0),
              _darkArt(
                Image.asset(
                  WanderLogoLayers.countryBottomArt,
                  fit: BoxFit.fitWidth,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                SizedBox(height: context.h(104)),
                Center(
                  child: Hero(
                    tag: WanderLogo.heroTag,
                    child: WanderLogo.still(width: context.w(160)),
                  ),
                ),
                SizedBox(height: context.h(92)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.w(28)),
                  child: _rise(_step(0.30, 0.95), _buildCountryRow()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountryRow() {
    final dark = context.isDarkMode;
    final row = Container(
      key: _rowKey,
      height: context.w(58),
      padding: EdgeInsets.only(left: context.w(12), right: context.w(4)),
      decoration: BoxDecoration(
        color: dark ? null : const Color(0xFFE1F6FF),
        borderRadius: BorderRadius.circular(context.w(14)),
      ),
      child: Row(
        children: [
          CountryFlagImage(
            isoCode: _country.isoCode,
            width: context.w(28),
            height: context.w(20),
            borderRadius: context.w(3),
            fallbackFlag: _country.flag,
          ),
          SizedBox(width: context.w(10)),
          Expanded(
            flex: 3,
            child: Text(
              _country.name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.fs(15),
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
                color: dark ? Colors.white : AppColors.authInk,
              ),
            ),
          ),
          SizedBox(width: context.w(6)),
          Expanded(
            flex: 4,
            child: GestureDetector(
              onTap: _isContinuing ? null : _choose,
              child: Container(
                height: context.w(46),
                padding: EdgeInsets.symmetric(horizontal: context.w(10)),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: dark ? null : AppColors.AppBlue,
                  gradient: dark
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xE62A8FE0), Color(0xCC1462B8)],
                        )
                      : null,
                  border: dark
                      ? Border.all(color: const Color(0x5980DAFF), width: 0.8)
                      : null,
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(context.w(10)),
                  ),
                ),
                child: _isContinuing
                    ? SizedBox(
                        width: context.w(18),
                        height: context.w(18),
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'CHOOSE YOUR COUNTRY',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: context.fs(10),
                            fontWeight: FontWeight.w500,
                            color: context.tFg(Colors.white),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          GestureDetector(
            onTap: _isContinuing ? null : _choose,
            child: Container(
              height: context.w(46),
              width: context.w(40),
              decoration: BoxDecoration(
                color: dark ? const Color(0x1FFFFFFF) : Colors.white,
                border: dark
                    ? Border.all(color: const Color(0x33FFFFFF), width: 0.8)
                    : null,
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(context.w(10)),
                ),
              ),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: context.w(26),
                color: context.tFg(AppColors.OrangeColor),
              ),
            ),
          ),
        ],
      ),
    );
    if (!dark) return row;
    // Dark: the row is a pane of glass, lit at the rim, faintly blue.
    return LiquidGlass(
      borderRadius: BorderRadius.circular(context.w(14)),
      color: const Color(0x1A80DAFF),
      tint: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x2EFFFFFF), Color(0x08FFFFFF)],
      ),
      child: row,
    );
  }

  /// Dark mode: the bottom art is a white-background JPG. Invert its
  /// lightness and turn the hue back, so white becomes the page colour, the
  /// pale-blue dome a deep navy, while blue / orange brand text keeps its
  /// colour and dark ink turns light.
  Widget _darkArt(Widget art) {
    if (!context.isDarkMode) return art;
    final page = context.palette.background;
    final r = (page.r * 255), g = (page.g * 255), b = (page.b * 255);
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(<double>[
        0.574, -1.430, -0.144, 0, 255 + r,
        -0.426, -0.430, -0.144, 0, 255 + g,
        -0.426, -1.430, 0.856, 0, 255 + b,
        0, 0, 0, 1, 0,
      ]),
      child: art,
    );
  }
}
