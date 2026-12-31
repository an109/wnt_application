import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import '../../domain/entities/travel_stories_entity.dart';

/// Works out which place a travel story is about, for the label on its card.
///
/// The stories API has no city field, but titles name the place reliably:
/// "Best Places to Visit in Chennai…", "Delhi to Chennai by Flight…",
/// "Armenia Trip from UAE: Yerevan…". The place is read from the title:
/// - a "from X" phrase is the traveller's origin, not the story's place, so
///   it is ignored;
/// - in a route ("Delhi to Chennai") the destination wins;
/// - otherwise the first known place in the title is used.
/// When the title names no known place, a short place-like first tag is
/// used; failing that, no label is shown.
class StoryPlace {
  const StoryPlace._();

  static final Map<int, String?> _cache = {};

  static String? of(TravelStoryEntity story) =>
      _cache.putIfAbsent(story.id, () => _resolve(story));

  static String? _resolve(TravelStoryEntity story) {
    final title = story.title.replaceAll(_fromPhrase, ' ');
    final place = _placeIn(title);
    if (place != null) return place;

    // Fallback: a first tag such as "Armenia" (not a keyword phrase).
    final tags = story.tags ?? '';
    if (tags.trim().isEmpty) return null;
    final first = tags.split(',').first.trim();
    final words = first.split(RegExp(r'\s+'));
    final placeLike = first.isNotEmpty &&
        first.length <= 20 &&
        words.length <= 2 &&
        words.every((w) => RegExp(r'^[A-Z][A-Za-z\-]*$').hasMatch(w));
    return placeLike ? first : null;
  }

  /// "from UAE", "from New Delhi", "from the UAE".
  static final RegExp _fromPhrase = RegExp(
    r'\bfrom\s+(?:the\s+)?[A-Z][\w\-]*(?:\s+[A-Z][\w\-]*)?',
  );

  static String? _placeIn(String text) {
    _Hit? best;
    _Hit? routeEnd;
    for (final entry in _patterns) {
      final m = entry.value.firstMatch(text);
      if (m == null) continue;
      final hit = _Hit(entry.key, m.start, m.end);
      final before = text.substring(0, m.start);
      if (RegExp(r'\bto\s+$', caseSensitive: false).hasMatch(before)) {
        if (routeEnd == null || hit.betterThan(routeEnd)) routeEnd = hit;
      }
      if (best == null || hit.betterThan(best)) best = hit;
    }
    return (routeEnd ?? best)?.place;
  }

  static final List<MapEntry<String, RegExp>> _patterns = [
    for (final p in _places)
      MapEntry(
        p,
        RegExp('\\b${RegExp.escape(p)}\\b', caseSensitive: false),
      ),
  ];

  /// Places the stories cover. Ambiguous English words ("Nice", "Male")
  /// are left out so they are never read as a city.
  static const List<String> _places = [
    // UAE & Middle East
    'Dubai', 'Abu Dhabi', 'Sharjah', 'Ras Al Khaimah', 'Fujairah', 'Ajman',
    'Al Ain', 'Oman', 'Muscat', 'Salalah', 'Qatar', 'Doha', 'Bahrain',
    'Kuwait', 'Saudi Arabia', 'Riyadh', 'Jeddah', 'Mecca', 'Makkah',
    'Medina', 'Madinah', 'AlUla', 'Jordan', 'Amman', 'Petra', 'Egypt',
    'Cairo', 'Israel', 'Lebanon', 'Beirut', 'UAE',
    // Caucasus & Central Asia
    'Armenia', 'Yerevan', 'Azerbaijan', 'Baku', 'Georgia', 'Tbilisi',
    'Batumi', 'Kazakhstan', 'Almaty', 'Uzbekistan', 'Tashkent', 'Samarkand',
    'Kyrgyzstan', 'Bishkek',
    // Europe
    'Turkey', 'Istanbul', 'Cappadocia', 'Antalya', 'London', 'Paris',
    'Switzerland', 'Zurich', 'Geneva', 'Interlaken', 'Italy', 'Rome',
    'Venice', 'Milan', 'Florence', 'France', 'Germany', 'Berlin', 'Munich',
    'Spain', 'Barcelona', 'Madrid', 'Portugal', 'Lisbon', 'Greece',
    'Athens', 'Santorini', 'Mykonos', 'Netherlands', 'Amsterdam', 'Austria',
    'Vienna', 'Prague', 'Czech Republic', 'Budapest', 'Hungary', 'Croatia',
    'Iceland', 'Norway', 'Sweden', 'Finland', 'Denmark', 'Scotland',
    'Ireland', 'Russia', 'Moscow', 'Europe', 'United Kingdom', 'UK',
    // Asia & Oceania
    'Maldives', 'Sri Lanka', 'Colombo', 'Nepal', 'Kathmandu', 'Bhutan',
    'Thimphu', 'Thailand', 'Bangkok', 'Phuket', 'Pattaya', 'Krabi',
    'Singapore', 'Malaysia', 'Kuala Lumpur', 'Langkawi', 'Indonesia', 'Bali',
    'Vietnam', 'Hanoi', 'Ho Chi Minh', 'Da Nang', 'Cambodia', 'Siem Reap',
    'Philippines', 'Manila', 'Japan', 'Tokyo', 'Kyoto', 'Osaka',
    'South Korea', 'Korea', 'Seoul', 'Busan', 'Jeju', 'China', 'Beijing',
    'Shanghai', 'Hong Kong', 'Macau', 'Taiwan', 'Australia', 'Sydney',
    'Melbourne', 'New Zealand', 'Mauritius', 'Seychelles',
    // Africa & Americas
    'Kenya', 'Tanzania', 'Zanzibar', 'South Africa', 'Cape Town', 'Morocco',
    'Marrakech', 'USA', 'New York', 'Las Vegas', 'Canada', 'Toronto',
    'Vancouver', 'Mexico', 'Brazil',
    // India
    'New Delhi', 'Delhi', 'Mumbai', 'Bangalore', 'Bengaluru', 'Chennai',
    'Hyderabad', 'Kolkata', 'Pune', 'Ahmedabad', 'Jaipur', 'Udaipur',
    'Jodhpur', 'Jaisalmer', 'Rajasthan', 'Goa', 'Kerala', 'Munnar',
    'Alleppey', 'Kochi', 'Cochin', 'Ooty', 'Kodaikanal', 'Coorg', 'Mysore',
    'Manali', 'Shimla', 'Kasol', 'Himachal', 'Ladakh', 'Leh', 'Kashmir',
    'Srinagar', 'Gulmarg', 'Rishikesh', 'Haridwar', 'Uttarakhand', 'Nainital',
    'Mussoorie', 'Varanasi', 'Agra', 'Lucknow', 'Amritsar', 'Chandigarh',
    'Darjeeling', 'Sikkim', 'Gangtok', 'Meghalaya', 'Shillong', 'Assam',
    'Guwahati', 'Andaman', 'Lakshadweep', 'Pondicherry', 'Puducherry',
    'Madurai', 'Hampi', 'Indore', 'Bhopal', 'Nagpur', 'Coimbatore',
    'Bhubaneswar', 'Puri', 'Tirupati', 'Kanyakumari', 'Gujarat', 'Shoja',
    'Jibhi', 'Tirthan', 'Spiti', 'Kasauli', 'Dharamshala', 'McLeodganj',
    'Ujjain', 'Omkareshwar', 'Kashi', 'Ayodhya', 'Mathura', 'Vrindavan',
    'Kedarnath', 'Badrinath', 'Auli', 'Jim Corbett', 'Lonavala', 'Mahabaleshwar',
    'Gokarna', 'Wayanad', 'Andaman and Nicobar', 'Port Blair', 'Havelock',
    'Kutch', 'Dwarka', 'Somnath', 'Pushkar', 'Mount Abu', 'Khajuraho',
    'Rameswaram', 'Shirdi', 'Nashik', 'Aurangabad', 'Ellora', 'Ajanta',
    'India',
    // Regions
    'Schengen', 'Scandinavia', 'Balkans',
  ];
}

class _Hit {
  final String place;
  final int start;
  final int end;

  const _Hit(this.place, this.start, this.end);

  /// Earlier in the title wins; at the same spot the longer name wins
  /// ("New Delhi" over "Delhi", "South Korea" over "Korea").
  bool betterThan(_Hit other) {
    if (start != other.start) {
      // A name inside a longer one that started earlier never wins.
      if (start > other.start && end <= other.end) return false;
      if (other.start > start && other.end <= end) return true;
      return start < other.start;
    }
    return (end - start) > (other.end - other.start);
  }
}

/// Frosted pill naming the story's place, for the top-left of a story card.
/// Shows nothing when [StoryPlace] finds no place.
class StoryPlaceLabel extends StatelessWidget {
  final TravelStoryEntity story;

  const StoryPlaceLabel({super.key, required this.story});

  @override
  Widget build(BuildContext context) {
    final place = StoryPlace.of(story);
    if (place == null || place.isEmpty) return const SizedBox.shrink();

    final radius = BorderRadius.circular(context.fx(20));
    return Semantics(
      label: 'Story about $place',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              padding: EdgeInsets.fromLTRB(
                context.fx(6),
                context.fx(4),
                context.fx(9),
                context.fx(4),
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: radius,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    size: context.fx(12),
                    color: Colors.white,
                  ),
                  SizedBox(width: context.fx(3)),
                  Flexible(
                    child: Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.ffs(11),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
