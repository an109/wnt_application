import 'package:flutter/material.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:wander_nova/views/home/presentation/widgets/home_top_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import '../../../common_widgets/custom_drawer.dart';
import '../../../core/resources/app_colours.dart';
import '../../../injection_container.dart';
import '../../../hotelUIwidget/hotel_collections_section.dart';
import '../../../hotelUIwidget/hotel_luxe_packages_section.dart';
import '../../../hotelUIwidget/hotel_recent_searches_section.dart';
import '../../../hotelUIwidget/hotel_recently_viewed_section.dart';
import '../../../newUIWidgets/AIbutton.dart';
import '../../ExclusiveDeals/presentation/bloc/exclusive_deals_bloc.dart';
import '../../TrishaAI/presentation/screen/trisha_chat_screen.dart';
// import '../../flight_popularDestination/presentation/screen/popular_destination.dart';
import '../section/exclusive_deals/hotel_search_card.dart';


class HotelBookingScreen extends StatefulWidget {
  const HotelBookingScreen({super.key});

  @override
  State<HotelBookingScreen> createState() => _HotelBookingScreenState();
}

class _HotelBookingScreenState extends State<HotelBookingScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<HotelSearchSummary?> _summaryNotifier = ValueNotifier(null);
  final GlobalKey<HotelSearchCardState> _searchCardKey = GlobalKey();
  bool _showStickyHeader = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _summaryNotifier.dispose();
    super.dispose();
  }

  void _onScroll() {
    final show = _scrollController.offset > 280;
    if (show != _showStickyHeader) {
      setState(() => _showStickyHeader = show);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ExclusiveDealsBloc>(
      create: (context) => sl<ExclusiveDealsBloc>(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.isDarkMode ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: context.tPage(Colors.white),
      drawer: const CustomDrawer(),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            physics: context.scrollPhysics,
            slivers: [
              SliverToBoxAdapter(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    HotelSearchCard(key: _searchCardKey, summaryNotifier: _summaryNotifier),
                  ],
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: context.h(12))),
              const SliverToBoxAdapter(child: HotelRecentSearchesSection()),
              SliverToBoxAdapter(child: SizedBox(height: context.h(20))),
              const SliverToBoxAdapter(child: HotelCollectionsSection()),
              SliverToBoxAdapter(child: SizedBox(height: context.h(24))),
              const SliverToBoxAdapter(child: HotelRecentlyViewedSection()),
              SliverToBoxAdapter(child: SizedBox(height: context.h(24))),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                  child: const HomeOffersCarousel(categories: ['hotel']),
                ),
              ),
              // SliverToBoxAdapter(child: SizedBox(height: context.h(24))),
              // const SliverToBoxAdapter(child: PopularDestinations()),
              SliverToBoxAdapter(child: SizedBox(height: context.h(24))),
              const SliverToBoxAdapter(child: HotelLuxePackagesSection()),
              SliverToBoxAdapter(child: SizedBox(height: context.h(32))),
            ],
          ),
          _StickySearchHeader(
            visible: _showStickyHeader,
            summaryNotifier: _summaryNotifier,
            onBack: () => Navigator.of(context).maybePop(),
            onEdit: () => HotelSearchCard.showAsDrawer(context),
            onSearch: () => _searchCardKey.currentState?.triggerSearch(),
          ),
          AIFloatingButton(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TrishaChatScreen()),
              );
            },
          ),
        ],
      ),
      ),
      ),
    );
  }
}

class _StickySearchHeader extends StatelessWidget {
  final bool visible;
  final ValueNotifier<HotelSearchSummary?> summaryNotifier;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onSearch;

  const _StickySearchHeader({
    required this.visible,
    required this.summaryNotifier,
    required this.onBack,
    required this.onEdit,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      top: visible ? 0 : -(context.statusBarHeight + 200),
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(top: context.statusBarHeight),
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
          boxShadow: visible
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2))]
              : [],
        ),
        child: ValueListenableBuilder<HotelSearchSummary?>(
          valueListenable: summaryNotifier,
          builder: (context, summary, _) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: context.fx(16), vertical: context.fx(12)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: onBack,
                        behavior: HitTestBehavior.opaque,
                        child: Icon(Icons.arrow_back, size: context.fx(22), color: context.tFg(Colors.black)),
                      ),
                      SizedBox(width: context.fx(12)),
                      Text(
                        'Hotel',
                        style: TextStyle(
                          fontSize: context.ffs(18),
                          fontWeight: FontWeight.w600,
                          color: context.tFg(Colors.black),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: context.fx(10)),
                  GestureDetector(
                    onTap: onEdit,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: context.fx(12), vertical: context.fx(10)),
                      decoration: BoxDecoration(
                        border: Border.all(color: context.tLine(const Color(0xFFE0E0E0))),
                        borderRadius: BorderRadius.circular(context.fx(12)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.arrow_back, size: context.fx(18), color: context.tFg(Colors.grey.shade600)),
                          SizedBox(width: context.fx(10)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  summary?.destination ?? '',
                                  style: TextStyle(
                                    fontSize: context.ffs(14),
                                    fontWeight: FontWeight.w600,
                                    color: context.tFg(Colors.black),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: context.fx(2)),
                                Text(
                                  '${summary?.dates ?? ''} | ${summary?.guests ?? ''}',
                                  style: TextStyle(
                                    fontSize: context.ffs(11),
                                    color: context.tFg(Colors.grey.shade600),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          // Icon(Icons.edit_outlined, size: context.fx(18), color: AppColors.AppBlue),
                          Image.asset(
                            'assets/NewIcons/edit.png',
                            width: context.w(16),
                            height: context.w(16),
                            color: context.tFg(AppColors.AppBlue),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: context.fx(10)),
                  SizedBox(
                    width: double.infinity,
                    height: context.fx(44),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.tBg(AppColors.orange),
                        foregroundColor: context.tFg(Colors.white),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(context.fx(22)),
                        ),
                      ),
                      onPressed: onSearch,
                      child: Text(
                        'SEARCH',
                        style: TextStyle(
                          fontSize: context.ffs(14),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
