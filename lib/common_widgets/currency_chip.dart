import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wander_nova/UI_helper/currency_converter.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';

import '../views/currency/presentation/screen/currency_screen.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// Flag + currency symbol chip from the Figma top bars (home, flight…).
///
/// Static display of the saved preferred currency — not a picker. Rebuilds
/// on `CurrencyConverter.currencyListenable` so the flag and symbol follow
/// whatever the user picks in the drawer's currency setting.
class CurrencyChip extends StatelessWidget {
  const CurrencyChip({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: CurrencyConverter.currencyListenable,
      builder: (context, currency, _) {
        final symbol = CurrencyConverter.getSymbol(currency);
        final flagUrl = CurrencyConverter.getFlagUrl(currency);

        void open() => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CurrencyScreen()),
            );

        Widget flag(double w, double h) => ClipRRect(
              borderRadius: BorderRadius.circular(context.fx(2)),
              child: CachedNetworkImage(
                imageUrl: flagUrl,
                width: context.fx(w),
                height: context.fx(h),
                fit: BoxFit.cover,
                placeholder: (_, __) =>
                    SizedBox(width: context.fx(w), height: context.fx(h)),
                errorWidget: (_, __, ___) => Text(
                  CurrencyConverter.getFlag(currency),
                  style: TextStyle(fontSize: context.ffs(14)),
                ),
              ),
            );

        // Dark (Figma): frosted glass chip, blue symbol and chevron.
        if (context.isDarkMode) {
          const blue = Color(0xFF4BA8F5);
          return GestureDetector(
            onTap: open,
            child: FrostedPanel(
              borderRadius: BorderRadius.circular(context.fx(10)),
              colors: const [Color(0x8C2C2C2E), Color(0xA61A1A1C)],
              child: Container(
                height: context.fx(38),
                padding: EdgeInsets.symmetric(horizontal: context.fx(10)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    flag(22, 16),
                    SizedBox(width: context.fx(8)),
                    Text(
                      symbol,
                      style: TextStyle(
                        color: blue,
                        fontSize: context.ffs(17),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: context.fx(2)),
                    Icon(Icons.keyboard_arrow_down_rounded,
                        color: blue, size: context.fx(20)),
                  ],
                ),
              ),
            ),
          );
        }

        return GestureDetector(
          onTap: open,
          child: Container(
            height: context.fx(33),
            padding: EdgeInsets.symmetric(horizontal: context.fx(6)),
            decoration: BoxDecoration(
              color: context.tBg(Colors.white),
              border: Border.all(color: context.tLine(Color(0xFFCCCCCC)), width: 0.5),
              borderRadius: BorderRadius.circular(context.fx(6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(context.fx(2)),
                  child: CachedNetworkImage(
                    imageUrl: flagUrl,
                    width: context.fx(20),
                    height: context.fx(14),
                    fit: BoxFit.cover,
                    placeholder: (_, __) => SizedBox(
                      width: context.fx(20),
                      height: context.fx(14),
                    ),
                    errorWidget: (_, __, ___) => Text(
                      CurrencyConverter.getFlag(currency),
                      style: TextStyle(fontSize: context.ffs(14)),
                    ),
                  ),
                ),
                SizedBox(width: context.fx(4)),
                Text(
                  symbol,
                  style: TextStyle(
                    color: context.tFg(AppColors.AppBlue),
                    fontSize: context.ffs(12),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: context.fx(2)),
                RotatedBox(
                  quarterTurns: 1,
                  child: SvgPicture.asset(
                    'assets/home/chevron_down.svg',
                    width: context.fx(4),
                    height: context.fx(8),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
