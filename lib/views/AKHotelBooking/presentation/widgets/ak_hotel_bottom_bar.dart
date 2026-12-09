import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import '../../../../UI_helper/responsive_layout.dart';
import '../../../../core/resources/app_colours.dart';

/// Floating "Map / Sort / Filter" bar + AI orb, styled after
/// FlightSearchScreen's `_buildOneWayActionBar` (same pill shape, divider,
/// shadow and `assets/Newgif/home_ai.gif` orb) so hotel results and flight
/// results share one visual language for their bottom chrome.
class AkHotelBottomBar extends StatelessWidget {
  final VoidCallback onMapTap;
  final VoidCallback onSortTap;
  final VoidCallback onFilterTap;
  final VoidCallback onAiTap;
  final bool sortActive;
  final bool filterActive;

  const AkHotelBottomBar({
    super.key,
    required this.onMapTap,
    required this.onSortTap,
    required this.onFilterTap,
    required this.onAiTap,
    this.sortActive = false,
    this.filterActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          context.w(16),
          context.h(6),
          context.w(16),
          context.h(20),
        ),
        child: Row(
          children: [
            Expanded(
              child: _barShell(
                context,
                child: Row(
                  children: [
                    Expanded(
                      child: _barButton(
                        context,
                        iconPath: 'assets/Newimage/mapIcon.png',
                        label: 'Map',
                        onTap: onMapTap,
                      ),
                    ),
                    _divider(context),
                    Expanded(
                      child: _barButton(
                        context,
                        iconPath: 'assets/NewIcons/sort.png',
                        label: 'Sort',
                        active: sortActive,
                        onTap: onSortTap,
                      ),
                    ),
                    _divider(context),
                    Expanded(
                      child: _barButton(
                        context,
                        iconPath: 'assets/NewIcons/filter.png',
                        label: 'Filter',
                        active: filterActive,
                        onTap: onFilterTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: context.w(12)),
            GestureDetector(
              onTap: onAiTap,
              child: _aiShell(context, child: Container(
                width: context.w(48),
                height: context.h(48),
                decoration: BoxDecoration(
                  color: context.tBg(Colors.white),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4)),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.tBg(Color(0xFFD6E6F9)),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      // 'assets/trisha/trisha_orb.gif',
                      'assets/trisha/robo_ai.gif',
                      width: context.w(62),
                      height: context.h(62),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              )),
            ),
          ],
        ),
      ),
    );
  }

  /// Map / Sort / Filter pill. Light: white card as before. Dark: liquid
  /// glass lens like the home nav (floats outside the scroll view).
  Widget _barShell(BuildContext context, {required Widget child}) {
    final radius = BorderRadius.circular(context.r(30));
    if (context.isDarkMode) {
      return LiquidGlass(
        refract: true,
        frost: 8,
        borderRadius: radius,
        color: const Color(0xA61C1C1F),
        child: SizedBox(height: context.h(44.8), child: child),
      );
    }
    return Container(
      height: context.h(44.8),
      decoration: BoxDecoration(
        color: context.tBg(AppColors.white),
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xff2B3A67).withValues(alpha: 0.12),
            blurRadius: context.w(15),
            offset: Offset(0, context.h(4)),
          ),
        ],
      ),
      child: child,
    );
  }

  /// AI orb. Dark: the same clear liquid-glass circle + AI icon as the
  /// home nav bar's AI button (no white/blue disc behind it).
  Widget _aiShell(BuildContext context, {required Widget child}) {
    if (!context.isDarkMode) return child;
    final size = context.w(48);
    final iconBox = size * 0.8;
    return SizedBox(
      width: size,
      height: size,
      child: LiquidGlass(
        refract: true,
        frost: 4,
        borderRadius: BorderRadius.circular(size / 2),
        color: const Color(0x33FFFFFF),
        child: Center(
          child: OverflowBox(
            maxWidth: iconBox,
            maxHeight: iconBox,
            child: AiScanIcon(size: iconBox),
          ),
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) {
    return Container(width: 1, height: context.h(20), color: context.isDarkMode ? const Color(0x33FFFFFF) : const Color(0xffE6ECFF));
  }

  Widget _barButton(
    BuildContext context, {
    // required IconData icon,
    required String iconPath,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final color = active ? AppColors.AppBlue : AppColors.black;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            iconPath,
            width: context.w(16),
            height: context.w(16),
            fit: BoxFit.contain,
            // Dark mode: tint the black glyphs to match the label.
            color: context.isDarkMode ? context.tFg(color) : null,
          ),
          SizedBox(width: context.w(6)),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.fs(12),
                fontWeight: FontWeight.w700,
                color: context.tFg(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
