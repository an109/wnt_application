import '../../../../core/constants/urls.dart';
import '../../domain/entities/trending_routes_entity.dart';

class TrendingRouteModel extends TrendingRouteEntity {
  const TrendingRouteModel({
    required String to,
    required String date,
    required String from,
    required num price,
    required String toCode,
    required String currency,
    required String fromCode,
    required String imageUrl,
  }) : super(
    to: to,
    date: date,
    from: from,
    price: price,
    toCode: toCode,
    currency: currency,
    fromCode: fromCode,
    imageUrl: imageUrl,
  );

  factory TrendingRouteModel.fromJson(Map<String, dynamic> json) {
    return TrendingRouteModel(
      to: json['to']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      from: json['from']?.toString() ?? '',
      price: _parsePrice(json['price']),
      toCode: json['to_code']?.toString() ?? '',
      currency: json['currency']?.toString() ?? '',
      fromCode: json['from_code']?.toString() ?? '',
      imageUrl: Urls.mediaUrl(json['image_url']?.toString()) ?? '',
    );
  }

  /// The server sends a number (India), a numeric string, or "" when no live
  /// fare is available yet (UAE). A non-number becomes 0, i.e. "no price",
  /// instead of failing the whole list with a type error.
  static num _parsePrice(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value.trim()) ?? 0;
    return 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'to': to,
      'date': date,
      'from': from,
      'price': price,
      'to_code': toCode,
      'currency': currency,
      'from_code': fromCode,
      'image_url': imageUrl,
    };
  }
}