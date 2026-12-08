import 'package:flutter/material.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

class AmenitiesSection extends StatefulWidget {
  final List<String> hotelFacilities;
  final Map<String, String> attractions;

  const AmenitiesSection({
    super.key,
    required this.hotelFacilities,
    required this.attractions,
  });

  @override
  State<AmenitiesSection> createState() => _AmenitiesSectionState();
}

class _AmenitiesSectionState extends State<AmenitiesSection> {
  // Store expanded state for each category
  final Map<String, bool> _expandedCategories = {};

  @override
  Widget build(BuildContext context) {
    print('AmenitiesSection: Building with ${widget.hotelFacilities.length} facilities');

    return Container(
      color: context.tBg(Colors.white),
      padding: context.responsivePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Amenities & Info',
            style: TextStyle(
              fontSize: context.headlineSmall,
              fontWeight: FontWeight.bold,
              color: context.tFg(Colors.black87),
            ),
          ),
          SizedBox(height: context.h(16)),
          _buildQuickAmenities(context),
          SizedBox(height: context.h(24)),
          _buildDetailedAmenities(context),
          if (widget.attractions.isNotEmpty) ...[
            SizedBox(height: context.h(24)),
            _buildAttractions(context),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickAmenities(BuildContext context) {
    final quickAmenities = widget.hotelFacilities.take(4).toList();

    return Wrap(
      spacing: context.w(12),
      runSpacing: context.h(12),
      children: quickAmenities.map((amenity) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check,
              size: context.sp(16),
              color: context.tFg(Colors.green[600]!),
            ),
            SizedBox(width: context.w(4)),
            Text(
              amenity,
              style: TextStyle(
                fontSize: context.sp(14),
                color: context.tFg(Colors.grey[800]!),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildDetailedAmenities(BuildContext context) {
    final categories = _categorizeFacilities();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: categories.entries.map((entry) {
        final categoryName = entry.key;
        final items = entry.value;
        final bool showButton = items.length > 5;

        // Initialize expanded state if not exists
        if (!_expandedCategories.containsKey(categoryName)) {
          _expandedCategories[categoryName] = false;
        }

        final bool isExpanded = _expandedCategories[categoryName]!;

        return Padding(
          padding: EdgeInsets.only(bottom: context.h(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                categoryName.toUpperCase(),
                style: TextStyle(
                  fontSize: context.sp(14),
                  fontWeight: FontWeight.bold,
                  color: context.tFg(Colors.black87),
                ),
              ),
              SizedBox(height: context.h(12)),
              // Show limited items if not expanded
              ...(showButton && !isExpanded
                  ? items.take(3).map((facility) => _buildAmenityRow(facility, context))
                  : items.map((facility) => _buildAmenityRow(facility, context))),
              if (showButton)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _expandedCategories[categoryName] = !isExpanded;
                    });
                  },
                  child: Padding(
                    padding: EdgeInsets.only(top: context.h(8)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isExpanded ? 'Read Less' : 'Read More',
                          style: TextStyle(
                            fontSize: context.sp(13),
                            fontWeight: FontWeight.w600,
                            color: context.tFg(const Color(0xff005B7F)),
                          ),
                        ),
                        SizedBox(width: context.w(4)),
                        Icon(
                          isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          size: context.sp(16),
                          color: context.tFg(const Color(0xff005B7F)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Map<String, List<String>> _categorizeFacilities() {
    final Map<String, List<String>> categories = {
      'General': [],
      'Services': [],
      'Parking': [],
      'Activities': [],
    };

    for (var facility in widget.hotelFacilities) {
      final lowerFacility = facility.toLowerCase();
      if (lowerFacility.contains('parking')) {
        categories['Parking']!.add(facility);
      } else if (lowerFacility.contains('service') ||
          lowerFacility.contains('cleaning') ||
          lowerFacility.contains('front desk')) {
        categories['Services']!.add(facility);
      } else if (lowerFacility.contains('fitness') ||
          lowerFacility.contains('pool') ||
          lowerFacility.contains('garden')) {
        categories['Activities']!.add(facility);
      } else {
        categories['General']!.add(facility);
      }
    }

    categories.removeWhere((key, value) => value.isEmpty);
    return categories;
  }

  Widget _buildAmenityRow(String amenity, BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(8)),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            size: context.sp(16),
            color: context.tFg(Colors.green[600]!),
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Text(
              amenity,
              style: TextStyle(
                fontSize: context.sp(14),
                color: context.tFg(Colors.grey[700]!),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttractions(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nearby Attractions',
          style: TextStyle(
            fontSize: context.headlineSmall,
            fontWeight: FontWeight.bold,
            color: context.tFg(Colors.black87),
          ),
        ),
        SizedBox(height: context.h(12)),
        ...widget.attractions.entries.take(10).map((entry) {
          return Padding(
            padding: EdgeInsets.only(bottom: context.h(8)),
            child: Row(
              children: [
                Icon(
                  Icons.location_on,
                  size: context.sp(16),
                  color: context.tFg(Colors.red[400]!),
                ),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Text(
                    '${entry.key} ${entry.value}',
                    style: TextStyle(
                      fontSize: context.sp(13),
                      color: context.tFg(Colors.grey[700]!),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }
}