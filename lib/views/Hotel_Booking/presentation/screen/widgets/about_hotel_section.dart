import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

class AboutHotelSection extends StatefulWidget {
  final String description;
  final String hotelName;

  const AboutHotelSection({
    super.key,
    required this.description,
    required this.hotelName,
  });

  @override
  State<AboutHotelSection> createState() => _AboutHotelSectionState();
}

class _AboutHotelSectionState extends State<AboutHotelSection> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.description.isEmpty) {
      return const SizedBox.shrink();
    }

    print('AboutHotelSection: Building for ${widget.hotelName}');

    // Strip HTML tags and clean the description
    final String cleanDescription = _stripHtmlTags(widget.description);

    return GlassCard(borderRadius: BorderRadius.circular(context.r(12)), child: Container(
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: context.h(10),
            offset: Offset(0, context.h(2)),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(context.w(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'ABOUT HOTEL',
                  style: TextStyle(
                    fontSize: context.fs(16),
                    fontWeight: FontWeight.bold,
                    color: context.tFg(Colors.grey[800]!),
                    letterSpacing: context.w(0.5),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.h(16)),
            Text(
              widget.hotelName,
              style: TextStyle(
                fontSize: context.fs(16),
                fontWeight: FontWeight.bold,
                color: context.tFg(Colors.black87),
              ),
            ),
            SizedBox(height: context.h(12)),
            _buildDescriptionText(cleanDescription),
            if (_isTextTooLong(cleanDescription)) ...[
              SizedBox(height: context.h(8)),
              _buildReadMoreButton(),
            ],
          ],
        ),
      ),
    ));
  }

  Widget _buildDescriptionText(String description) {
    final textSpan = TextSpan(
      text: description,
      style: TextStyle(
        fontSize: context.fs(14),
        color: context.tFg(Colors.grey[700]!),
        height: 1.6,
      ),
    );

    if (_isExpanded || !_isTextTooLong(description)) {
      return Text.rich(textSpan);
    }

    // Show truncated version
    return LayoutBuilder(
      builder: (context, constraints) {
        final textPainter = TextPainter(
          text: textSpan,
          maxLines: 4,
          textDirection: TextDirection.ltr,
        );

        textPainter.layout(maxWidth: constraints.maxWidth);

        if (textPainter.didExceedMaxLines) {
          return Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: description.substring(0, _findTruncationPoint(description)),
                  style: textSpan.style,
                ),
                TextSpan(
                  text: '...',
                  style: textSpan.style?.copyWith(
                    color: context.tFg(Colors.grey[600]!),
                  ),
                ),
              ],
            ),
            maxLines: 4,
            overflow: TextOverflow.clip,
          );
        }

        return Text.rich(textSpan);
      },
    );
  }

  Widget _buildReadMoreButton() {
    return GestureDetector(
      onTap: () {
        print('AboutHotelSection: Read ${_isExpanded ? 'Less' : 'More'} tapped');
        setState(() {
          _isExpanded = !_isExpanded;
        });
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(8),
          vertical: context.h(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _isExpanded ? 'Read Less' : 'Read More',
              style: TextStyle(
                fontSize: context.fs(13),
                color: context.tFg(Colors.blue.shade700),
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: context.w(4)),
            Icon(
              _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: context.w(16),
              color: context.tFg(Colors.blue.shade700),
            ),
          ],
        ),
      ),
    );
  }

  bool _isTextTooLong(String text) {
    // Consider text too long if it has more than 300 characters or 4+ lines
    return text.length > 300;
  }

  int _findTruncationPoint(String text) {
    // Find a good breaking point (space or period) around 300 characters
    if (text.length <= 300) return text.length;

    // Try to find a period first
    int lastPeriod = text.lastIndexOf('.', 300);
    if (lastPeriod > 250) return lastPeriod + 1;

    // Otherwise find last space
    int lastSpace = text.lastIndexOf(' ', 300);
    if (lastSpace > 250) return lastSpace;

    return 300;
  }

  String _stripHtmlTags(String html) {
    String text = html;

    // Remove HTML tags
    text = text.replaceAll(RegExp(r'<[^>]*>'), ' ');

    // Remove multiple spaces
    text = text.replaceAll(RegExp(r'\s+'), ' ');

    // Decode common HTML entities
    text = text.replaceAll('&nbsp;', ' ');
    text = text.replaceAll('&amp;', '&');
    text = text.replaceAll('&lt;', '<');
    text = text.replaceAll('&gt;', '>');
    text = text.replaceAll('&quot;', '"');
    text = text.replaceAll('&#39;', "'");

    // Remove section labels but keep content
    text = text.replaceAll(RegExp(r'HeadLine\s*:'), '');
    text = text.replaceAll(RegExp(r'Location\s*:'), '');
    text = text.replaceAll(RegExp(r'Rooms\s*:'), '');
    text = text.replaceAll(RegExp(r'Dining\s*:'), '');
    text = text.replaceAll(RegExp(r'Amenities?\s*:'), '');

    // Trim whitespace
    return text.trim();
  }
}