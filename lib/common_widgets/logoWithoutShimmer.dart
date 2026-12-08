
import 'package:flutter/material.dart';
// import 'package:flutter_animate/flutter_animate.dart'; // Import package - REMOVED
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// A custom widget that replicates the Wander Nova logo style with a shiny glow effect using flutter_animate.
class Logo extends StatelessWidget {
  /// You can change the scale of the logo by adjusting this multiplier.
  final double scaleFactor;

  const Logo({super.key, this.scaleFactor = 1.0});

  // Define the specific colors extracted from the image
  static const Color _kBlueColor = Color(0xFF0054A0);
  static const Color _kOrangeColor = Color(0xFFFF7200);
  static const Color _kTealColor = Color(0xFF009999);

  // Shadow style for the main text to match the image
  static const List<Shadow> _kTextShadow = [
    Shadow(
      offset: Offset(1.5, 1.5),
      blurRadius: 2.0,
      color: Color.fromRGBO(0, 0, 0, 0.25),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Main Title: "WANDER NOVA"
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            children: [
              TextSpan(
                text: "WANDER ",
                style: TextStyle(
                  color: context.tFg(_kBlueColor),
                  fontSize: context.fs(29) * scaleFactor,
                  fontFamily: 'Serif',
                  fontWeight: FontWeight.bold,
                  shadows: _kTextShadow,
                ),
              ),
              TextSpan(
                text: "NOVA",
                style: TextStyle(
                  color: context.tFg(_kOrangeColor),
                  fontSize: context.fs(29) * scaleFactor,
                  fontFamily: 'Serif',
                  fontWeight: FontWeight.bold,
                  shadows: _kTextShadow,
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: 2.5 * scaleFactor),

        // Subtitle: "TRAVEL WITH US"
        Text(
          "TRAVEL WITH US",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.tFg(_kTealColor),
            fontSize: context.fs(12.8) * scaleFactor,
            letterSpacing: 3.5,
            fontWeight: FontWeight.normal,
            fontFamily: 'Roboto',
          ),
        ),
      ],
    );
  }
}