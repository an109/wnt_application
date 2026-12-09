import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';

class AIFloatingButton extends StatefulWidget {
  final VoidCallback? onTap;
  final double? bottom;
  final double? right;
  final double? size;
  final String? frameImagePath;
  final String? gifImagePath;
  final Color? backgroundColor;
  final Color? shadowColor;
  final double? blurRadius;
  final bool showPulseAnimation;
  final bool showTooltip;
  final String? tooltipText;

  const AIFloatingButton({
    Key? key,
    this.onTap,
    this.bottom,
    this.right,
    this.size,
    this.frameImagePath = 'assets/Newgif/ai_frame.png',
    this.gifImagePath = 'assets/trisha/thrisha.png',
    this.backgroundColor = Colors.white,
    this.shadowColor = Colors.black26,
    this.blurRadius,
    this.showPulseAnimation = false,
    this.showTooltip = false,
    this.tooltipText = 'AI Assistant',
  }) : super(key: key);

  @override
  State<AIFloatingButton> createState() => _AIFloatingButtonState();
}

class _AIFloatingButtonState extends State<AIFloatingButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    if (widget.showPulseAnimation) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant AIFloatingButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showPulseAnimation == oldWidget.showPulseAnimation) return;
    if (widget.showPulseAnimation) {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonSize = widget.size ?? context.w(50);
    final bottomPosition = widget.bottom ?? context.h(56);
    final rightPosition = widget.right ?? context.w(20);

    final onTap =
        widget.onTap ??
        () {
          debugPrint("AI button tapped");
        };

    Widget button;
    if (context.isDarkMode) {
      // Dark: same clear liquid-glass circle + AI icon as the home nav
      // bar's AI button (no white disc behind the icon).
      final iconBox = buttonSize * 0.8;
      button = GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: buttonSize,
          height: buttonSize,
          child: LiquidGlass(
            refract: true,
            frost: 4,
            borderRadius: BorderRadius.circular(buttonSize / 2),
            color: const Color(0x33FFFFFF),
            child: Center(
              child: OverflowBox(
                maxWidth: iconBox,
                maxHeight: iconBox,
                child: AiScanIcon(size: iconBox),
              ),
            ),
          ),
        ),
      );
    } else {
      button = GestureDetector(
        onTap: onTap,
        child: Container(
          width: buttonSize,
          height: buttonSize,
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.shadowColor!,
                blurRadius: widget.blurRadius ?? context.h(10),
                offset: Offset(0, context.h(4)),
              ),
            ],
          ),
          // Old Trisha orb (thrisha.png) replaced by the AI scan icon below.
          // child: ClipOval(
          //   child: Image.asset(
          //     'assets/trisha/thrisha.png',
          //     width: buttonSize,
          //     height: buttonSize,
          //     fit: BoxFit.cover,
          //     gaplessPlayback: true,
          //     filterQuality: FilterQuality.medium,
          //   ),
          // ),
          alignment: Alignment.center,
          child: AiScanIcon(size: buttonSize * 0.9),
        ),
      );
    }

    // Add pulse animation if enabled
    if (widget.showPulseAnimation) {
      button = AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(scale: _pulseAnimation.value, child: child);
        },
        child: button,
      );
    }

    // Add tooltip if enabled
    if (widget.showTooltip) {
      button = Tooltip(
        message: widget.tooltipText ?? 'AI Assistant',
        child: button,
      );
    }

    return Positioned(
      bottom: bottomPosition,
      right: rightPosition,
      child: button,
    );
  }
}
