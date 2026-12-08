import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/views/wishlist/wishlist_heart.dart';
import 'package:wander_nova/views/wishlist/wishlist_store.dart';
import 'package:shimmer/shimmer.dart';
import '../../../../UI_helper/responsive_layout.dart';
import '../../../../common_widgets/fast_network_image_cache_manager.dart';
import '../../../../core/resources/app_colours.dart';
import '../../../Hotel_api/domain/entities/hotel_ui_entity.dart';

/// Wide, landscape card just for the "Recommended Hotel" section — a
/// deliberately different shape from [AkHotelSectionCard] (image on the
/// left, text on the right, a single star + numeric rating instead of a
/// row of stars) to match the Figma reference for this one section. Every
/// value shown still comes straight from the same [HotelUiModel] as every
/// other card.
class AkHotelRecommendedCard extends StatefulWidget {
  final HotelUiModel hotel;
  final VoidCallback? onTap;

  const AkHotelRecommendedCard({super.key, required this.hotel, this.onTap});

  @override
  State<AkHotelRecommendedCard> createState() => _AkHotelRecommendedCardState();
}

class _AkHotelRecommendedCardState extends State<AkHotelRecommendedCard> {
  static const _navy = AppColors.black;
  static const _border = AppColors.lightsubhead;
  static const _muted = AppColors.subhead;
  static const _imageSize = 68.0;


  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final imageUrl = hotel.images.isNotEmpty ? hotel.images.first : hotel.image;
    final imageSize = context.w(_imageSize);

    return GestureDetector(
      onTap: widget.onTap,
      child: GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
        width: context.w(250),
        padding: EdgeInsets.all(context.w(10)),
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          borderRadius: BorderRadius.circular(context.r(14)),
          border: Border.all(color: context.tLine(_border), width: 0.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: imageSize,
              height: imageSize,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(context.r(10)),
                    child: imageUrl.isEmpty
                        ? Container(color: context.tBg(Colors.grey.shade200))
                        : CachedNetworkImage(
                            imageUrl: imageUrl,
                            cacheManager: FastNetworkImageCacheManager.instance,
                            fit: BoxFit.cover,
                            memCacheWidth: 300,
                            fadeInDuration: const Duration(milliseconds: 150),
                            placeholder: (context, url) => Shimmer.fromColors(
                              baseColor: Colors.grey.shade200,
                              highlightColor: Colors.grey.shade100,
                              child: Container(color: context.tBg(Colors.white)),
                            ),
                            errorWidget: (context, url, error) => Container(color: context.tBg(Colors.grey.shade200)),
                          ),
                  ),
                  Positioned(
                    top: context.h(4),
                    right: context.w(4),
                    child: WishlistHeart(
                      size: 11,
                      item: WishlistItem(
                  id: 'hotel_${widget.hotel.hotelCode.isNotEmpty ? widget.hotel.hotelCode : widget.hotel.hotelName}',
                  title: widget.hotel.hotelName,
                  subtitle: widget.hotel.address.isNotEmpty ? widget.hotel.address : widget.hotel.cityName,
                  images: widget.hotel.images.isNotEmpty ? widget.hotel.images : [widget.hotel.image],
                ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.w(10)),
            Expanded(
              child: SizedBox(
                height: imageSize,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                hotel.hotelName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: context.fs(14), fontWeight: FontWeight.w600, color: context.tFg(_navy)),
                              ),
                            ),
                            if (hotel.rating > 0) ...[
                              SizedBox(width: context.w(4)),
                              Icon(Icons.star_rounded, size: context.w(12), color: context.tFg(Colors.amber)),
                              Text(
                                hotel.rating.toDouble().toStringAsFixed(1),
                                style: TextStyle(fontSize: context.fs(10), fontWeight: FontWeight.w700, color: context.tFg(_navy)),
                              ),
                            ],
                          ],
                        ),
                        SizedBox(height: context.h(4)),
                        Row(
                          children: [
                            Icon(Icons.location_on, size: context.w(10), color: context.tFg(_muted)),
                            SizedBox(width: context.w(3)),
                            Expanded(
                              child: Text(
                                (hotel.address.isNotEmpty ? hotel.address : hotel.cityName)
                                    .replaceAll(', ', ',\u00A0'),
                                // One line: name + 2-line address + price
                                // overflowed the fixed-height column.
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: context.fs(8),
                                  color: context.tFg(_muted),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          hotel.price,
                          style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w600, color: context.tFg(AppColors.AppBlue)),
                        ),
                        SizedBox(width: context.w(3)),
                        Text(
                          '/night',
                          style: TextStyle(fontSize: context.fs(6), color: context.tFg(_muted), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      )),
    );
  }
}
