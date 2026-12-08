import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../utils/visa_theme.dart';

/// Rotary month picker of the "Flexible Date" design: drag the dial, the
/// month under the orange pointer is selected.
class VisaMonthDial extends StatefulWidget {
  final List<DateTime> months;
  final int selected;
  final ValueChanged<int> onChanged;

  const VisaMonthDial({super.key, required this.months, required this.selected, required this.onChanged});

  @override
  State<VisaMonthDial> createState() => _VisaMonthDialState();
}

class _VisaMonthDialState extends State<VisaMonthDial> {
  static const _step = math.pi / 6; // 30° per month
  late double _rotation = widget.selected * _step;

  void _drag(DragUpdateDetails d, Size size) {
    final center = Offset(size.width / 2, size.height * 0.62);
    final before = d.localPosition - d.delta - center;
    final after = d.localPosition - center;
    var delta = after.direction - before.direction;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;
    setState(() {
      _rotation = (_rotation - delta).clamp(0.0, (widget.months.length - 1) * _step);
    });
    final index = (_rotation / _step).round();
    if (index != widget.selected) widget.onChanged(index);
  }

  void _settle() => setState(() => _rotation = widget.selected * _step);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      final size = Size(c.maxWidth, 300);
      return GestureDetector(
        onPanUpdate: (d) => _drag(d, size),
        onPanEnd: (_) => _settle(),
        child: CustomPaint(
          size: size,
          painter: context.isDarkMode
              ? _DarkDialPainter(
                  months: widget.months,
                  rotation: _rotation,
                  selected: widget.selected,
                  page: context.tPage(Colors.white),
                )
              : _DialPainter(months: widget.months, rotation: _rotation, selected: widget.selected),
        ),
      );
    });
  }
}

class _DialPainter extends CustomPainter {
  final List<DateTime> months;
  final double rotation;
  final int selected;

  _DialPainter({required this.months, required this.rotation, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.62);
    final outer = size.width * 0.46;
    final ring = outer * 0.74;

    // Outer faint disc and the light-blue ring.
    canvas.drawCircle(center, outer, Paint()..color = const Color(0xFFF4FAFE));
    canvas.drawCircle(
      center,
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = const Color(0xFFCDEBF8),
    );
    canvas.drawCircle(center, ring * 0.72, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      ring * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFE5F3FA),
    );

    // Ticks: one long tick per month, small ones between.
    const step = math.pi / 6;
    for (var i = 0; i < months.length * 5; i++) {
      final a = -math.pi / 2 + i * step / 5 - rotation;
      final major = i % 5 == 0;
      final p1 = center + Offset(math.cos(a), math.sin(a)) * (outer - (major ? 14 : 8));
      final p2 = center + Offset(math.cos(a), math.sin(a)) * (outer - 2);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = major ? VisaColors.primary : const Color(0xFF9BD8F3)
          ..strokeWidth = major ? 1.6 : 1,
      );
    }

    // Month labels.
    for (var i = 0; i < months.length; i++) {
      final a = -math.pi / 2 + i * step - rotation;
      final pos = center + Offset(math.cos(a), math.sin(a)) * (outer + 14);
      final isSel = i == selected;
      final tp = TextPainter(
        text: TextSpan(
          text: DateFormat('MMM').format(months[i]).toUpperCase(),
          style: visaText(isSel ? 12 : 10,
              weight: isSel ? FontWeight.w700 : FontWeight.w500,
              color: isSel ? VisaColors.title : VisaColors.text),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(a + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Orange pointer up to the selected month.
    final tip = center + Offset(0, -(outer + 2));
    final pointer = Paint()
      ..color = VisaColors.cta
      ..strokeWidth = 2;
    canvas.drawLine(center + Offset(0, -ring * 0.45), tip, pointer);
    final head = Path()
      ..moveTo(tip.dx, tip.dy - 8)
      ..lineTo(tip.dx - 6, tip.dy + 4)
      ..lineTo(tip.dx + 6, tip.dy + 4)
      ..close();
    canvas.drawPath(head, Paint()..color = VisaColors.cta);

    // Centre knob.
    final knob = ring * 0.42;
    canvas.drawCircle(
      center,
      knob,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFF6CC7F0), Color(0xFFF07A2D)],
          stops: [0.0, 0.75],
        ).createShader(Rect.fromCircle(center: center, radius: knob)),
    );
    canvas.drawCircle(center - Offset(knob * 0.3, knob * 0.3), knob * 0.18, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.rotation != rotation || old.selected != selected;
}

/// Dark "Flexible Date" dial: dashed month track, blue ticks, a glowing
/// violet-rimmed disc, grey face and a blue→orange pointer and knob.
class _DarkDialPainter extends CustomPainter {
  final List<DateTime> months;
  final double rotation;
  final int selected;
  final Color page;

  _DarkDialPainter({required this.months, required this.rotation, required this.selected, required this.page});

  static const _blue = Color(0xFF3A9BE0);
  static const _orange = Color(0xFFF0742D);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.62);
    final outer = size.width * 0.44;
    final track = outer + 16; // dashed ring the month labels sit on
    final solid = outer - 16; // thin solid ring inside the ticks
    const step = math.pi / 6;

    // Dashed outer track.
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x80FFFFFF);
    const dashCount = 140;
    for (var i = 0; i < dashCount; i++) {
      final a = i * 2 * math.pi / dashCount;
      canvas.drawArc(Rect.fromCircle(center: center, radius: track), a, math.pi / dashCount, false, dash);
    }

    // Thin solid ring.
    canvas.drawCircle(
      center,
      solid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x8CFFFFFF),
    );

    // Selected window: from the selected month to the next one.
    final selRect = Rect.fromCircle(center: center, radius: outer + 4);
    canvas.drawArc(
      selRect,
      -math.pi / 2 - step * 0.35,
      step * 1.35,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = const Color(0x66245A85),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outer + 8),
      -math.pi / 2 - step * 0.35,
      step * 1.35,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF2F7FBF),
    );

    // Ticks between the solid and dashed rings.
    for (var i = 0; i < months.length * 5; i++) {
      final a = -math.pi / 2 + i * step / 5 - rotation;
      final major = i % 5 == 0;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + dir * (major ? outer - 4 : outer - 1),
        center + dir * (outer + 8),
        Paint()
          ..color = major ? _blue : const Color(0x8CB9C6E8)
          ..strokeWidth = major ? 2 : 1,
      );
    }

    // Month labels on the dashed track, each cutting a gap in the dashes.
    for (var i = 0; i < months.length; i++) {
      final a = -math.pi / 2 + i * step - rotation;
      final pos = center + Offset(math.cos(a), math.sin(a)) * track;
      final isSel = i == selected;
      final near = (i - selected).abs() <= 2;
      final tp = TextPainter(
        text: TextSpan(
          text: DateFormat('MMM').format(months[i]).toUpperCase(),
          style: visaText(isSel ? 12 : 10.5,
              weight: isSel || near ? FontWeight.w700 : FontWeight.w500,
              color: Colors.white)
              .copyWith(color: near ? Colors.white : const Color(0x99FFFFFF)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(a + math.pi / 2);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: tp.width + 8, height: tp.height - 2),
        Paint()..color = page,
      );
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Glowing disc with a violet rim.
    final disc = solid - 14;
    canvas.drawCircle(
      center,
      disc + 4,
      Paint()
        ..color = const Color(0xAA5A5FD0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(center, disc, Paint()..color = const Color(0xFF343437));
    canvas.drawCircle(
      center,
      disc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..shader = const SweepGradient(
          colors: [Color(0xFF8C90D8), Color(0xFF4B4FB0), Color(0xFF8C90D8), Color(0xFF4B4FB0), Color(0xFF8C90D8)],
        ).createShader(Rect.fromCircle(center: center, radius: disc)),
    );

    // Grey face with a white rim.
    final face = disc * 0.8;
    canvas.drawCircle(center, face, Paint()..color = const Color(0xFF5E5E61));
    canvas.drawCircle(
      center,
      face,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );

    // Knob and its lavender ring.
    final knob = face * 0.4;
    canvas.drawCircle(
      center,
      knob * 1.55,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFFDDE1F7),
    );

    // Pointer: blue at the knob fading to orange at the tip.
    final tip = center + Offset(0, -(track + 6));
    canvas.drawLine(
      center,
      tip + const Offset(0, 8),
      Paint()
        ..strokeWidth = 3
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [_blue, _blue, _orange],
          stops: [0.0, 0.45, 1.0],
        ).createShader(Rect.fromPoints(center, tip)),
    );
    final head = Path()
      ..moveTo(tip.dx, tip.dy - 10)
      ..lineTo(tip.dx - 7, tip.dy + 8)
      ..lineTo(tip.dx + 7, tip.dy + 8)
      ..close();
    canvas.drawPath(head, Paint()..color = _orange);

    canvas.drawCircle(
      center,
      knob,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3AA6EE), Color(0xFF7FA0B8), _orange, _orange],
          stops: [0.0, 0.3, 0.7, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: knob)),
    );
    // Small crescent highlight.
    final moon = center + Offset(knob * 0.15, -knob * 0.05);
    canvas.drawCircle(
      moon,
      knob * 0.17,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _DarkDialPainter old) =>
      old.rotation != rotation || old.selected != selected || old.page != page;
}
