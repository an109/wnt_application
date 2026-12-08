import 'package:flutter/material.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';


class RouteCard extends StatelessWidget {
  final Map<String, dynamic> route;
  final VoidCallback? onTap; // Added onTap callback

  const RouteCard({
    super.key,
    required this.route,
    this.onTap, // Optional callback
  });

  @override
  Widget build(BuildContext context) {
    print('Building RouteCard for: ${route['from']} to ${route['to']}');

    return GestureDetector(
      onTap: () {
        print('RouteCard tapped: ${route['from']} to ${route['to']}');
        if (onTap != null) {
          onTap!();
        }
      },
      child: Container(
        width: context.wp(70),
        margin: EdgeInsets.only(right: context.wp(3)),
        padding: EdgeInsets.all(context.wp(2.5)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.borderRadius),
          border: Border.all(color: context.tLine(Colors.blue.shade200)),
          color: context.tBg(Colors.white),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: context.gapSmall,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Image with error handling
            ClipRRect(
              borderRadius: BorderRadius.circular(context.borderRadius - 4),
              child: Image.network(
                route['image'] ?? '', cacheWidth: (MediaQuery.devicePixelRatioOf(context) * 400).round(),
                height: context.hp(6.5),
                width: context.wp(12),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  print('Image load error: $error');
                  return Container(
                    height: context.hp(6.5),
                    width: context.wp(12),
                    color: context.tBg(Colors.grey[200]!),
                    child: Icon(
                      Icons.flight_takeoff,
                      size: context.iconMedium,
                      color: context.tFg(Colors.grey[400]!),
                    ),
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: context.hp(6.5),
                    width: context.wp(12),
                    color: context.tBg(Colors.grey[100]!),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),

            SizedBox(width: context.wp(2.5)),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Route
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          route['from'] ?? '',
                          style: TextStyle(
                            fontSize: context.bodySmall,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: context.wp(1)),
                      Icon(Icons.flight, size: context.iconSmall, color: context.tFg(Colors.blue)),
                      SizedBox(width: context.wp(1)),
                      Flexible(
                        child: Text(
                          route['to'] ?? '',
                          style: TextStyle(
                            fontSize: context.bodySmall,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: context.gapSmall / 2),

                  Text(
                    "${route['fromCode'] ?? ''} > ${route['toCode'] ?? ''}",
                    style: TextStyle(
                        fontSize: context.labelSmall,
                        color: context.tFg(Colors.grey[600]!)
                    ),
                  ),

                  SizedBox(height: context.gapSmall / 2),

                  Text(
                    route['date'] ?? '',
                    style: TextStyle(
                        fontSize: context.labelSmall - 1,
                        color: context.tFg(Colors.grey[500]!)
                    ),
                  ),
                ],
              ),
            ),

            // Price
            Text(
              route['price'] ?? '',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: context.titleSmall,
                color: context.tFg(Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Route Detail Bottom Sheet
class RouteDetailSheet extends StatelessWidget {
  final Map<String, dynamic> route;

  const RouteDetailSheet({super.key, required this.route});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.tBg(Colors.grey[300]!),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(height: context.gapLarge),

          // Header
          Padding(
            padding: context.horizontalPadding,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${route['from']} to ${route['to']}',
                      style:  TextStyle(
                        fontSize: context.titleLarge,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: context.tBg(route['bgColor']),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(route['icon'], size: 14, color: context.tFg(route['color'])),
                          const SizedBox(width: 4),
                          Text(
                            route['type'],
                            style: TextStyle(
                              fontSize: context.labelMedium,
                              color: context.tFg(route['color']),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.all(context.w(12)),
                  decoration: BoxDecoration(
                    color: context.tBg(route['bgColor']),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.trending_up,
                    size: context.iconLarge,
                    color: context.tFg(route['color']),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: context.gapLarge),

          // Journey Details
          Padding(
            padding: context.horizontalPadding,
            child: Container(
              padding: EdgeInsets.all(context.gapLarge),
              decoration: BoxDecoration(
                color: context.tBg(Colors.grey[50]!),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.tLine(Colors.grey[200]!)!),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Departure',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.tFg(Colors.grey),
                        ),
                      ),
                       Text(
                        'Arrival',
                        style: TextStyle(
                          fontSize: context.labelMedium,
                          color: context.tFg(Colors.grey),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        route['time'].split(' - ')[0],
                        style:  TextStyle(
                          fontSize: context.bodyLarge,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Icon(Icons.arrow_forward, size: 20, color: context.tFg(Colors.grey)),
                      Text(
                        route['time'].split(' - ')[1],
                        style:  TextStyle(
                          fontSize: context.bodyLarge,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          Text(
                            route['fromCode'],
                            style:  TextStyle(
                              fontSize: context.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            route['from'],
                            style: TextStyle(
                              fontSize: context.labelSmall,
                              color: context.tFg(Colors.grey[600]!),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          Text(
                            route['duration'],
                            style:  TextStyle(
                              fontSize: context.labelMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            route['stops'],
                            style: TextStyle(
                              fontSize: context.labelSmall,
                              color: context.tFg(Colors.grey[600]!),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          Text(
                            route['toCode'],
                            style:  TextStyle(
                              fontSize: context.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            route['to'],
                            style: TextStyle(
                              fontSize: context.labelSmall,
                              color: context.tFg(Colors.grey[600]!),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: context.gapLarge),

          // Operator Details
          Padding(
            padding: context.horizontalPadding,
            child: Container(
              padding: EdgeInsets.all(context.w(12)),
              decoration: BoxDecoration(
                color: context.tBg(Colors.blue.shade50),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.business, size: 20, color: context.tFg(route['color'])),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          route['type'] == 'Flights'
                              ? route['airline']
                              : route['type'] == 'Trains'
                              ? route['train']
                              : route['busType'],
                          style:  TextStyle(
                            fontWeight: FontWeight.w600,
                              fontSize: context.bodyMedium,
                          ),
                        ),
                        Text(
                          'Operator • ${route['type']}',
                          style: TextStyle(
                            fontSize: context.labelMedium,
                            color: context.tFg(Colors.grey[600]!),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                       Icon(Icons.star, size: context.iconSmall, color: context.tFg(Colors.amber)),
                      const SizedBox(width: 4),
                      Text(
                        '${route['rating']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: context.gapLarge),

          // Price and Book Button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                     Text(
                      'Total Price',
                      style: TextStyle(fontSize: context.labelMedium, color: context.tFg(Colors.grey)),
                    ),
                    Row(
                      children: [
                        Text(
                          route['originalPrice'],
                          style:  TextStyle(
                            fontSize: context.bodyLarge,
                            decoration: TextDecoration.lineThrough,
                            color: context.tFg(Colors.grey),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          route['price'],
                          style: TextStyle(
                            fontSize: context.titleLarge,
                            fontWeight: FontWeight.bold,
                            color: context.tFg(route['color']),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Save ${route['discount']}',
                      style:  TextStyle(
                        fontSize: context.labelMedium,
                        color: context.tFg(Colors.green),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Booking ${route['from']} to ${route['to']} trip!'),
                        backgroundColor: context.tBg(route['color']),
                        duration: const Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.tBg(route['color']),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.wp(8),
                      vertical: context.hp(2),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child:  Text(
                    'Book Now',
                    style: TextStyle(fontSize: context.bodyLarge, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: context.gapLarge),
        ],
      ),
    );
  }
}