import 'dart:ui';

import 'package:wander_nova/views/home/presentation/widgets/home_top_widgets.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import '../../injection_container.dart';
import '../../common_widgets/custom_drawer.dart';
import '../ExclusiveDeals/presentation/bloc/exclusive_deals_bloc.dart';
import '../flight_popularDestination/presentation/screen/popular_destination.dart';
import '../home/presentation/screens/deals.dart';
import '../trending_route/presentation/screen/trending_routes.dart';
import 'insurance_search_card.dart';


class InsuranceScreen extends StatelessWidget {
  const InsuranceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const CustomDrawer(),
      backgroundColor: context.tPage(Colors.white),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // Main content
          Container(
            color: context.tBg(const Color(0xFFFFFFFF)),
            child: CustomScrollView(
              physics: context.scrollPhysics,
              slivers: [
                // Full-bleed hero + search form: no padding/margin at all so the
                // background image spans the whole screen width.
                // const SliverToBoxAdapter(child: SearchCard()),
                SliverToBoxAdapter(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const InsuranceSearchCard(),

                      // Figma: Rectangle 35
                      // Fill: #FFFFFF
                      // Layer Blur: 16
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -context.h(25),
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: 16,
                            sigmaY: 16,
                          ),
                          child: Container(
                            height: context.h(40),
                            decoration: BoxDecoration(
                              color: context.tBg(Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: context.h(18))),

                // Recent Searches — reads back whatever SearchCard already
                // saved to PreferencesManager; hides itself when there's none.
                // SliverToBoxAdapter(child: RecentSearchesSection()),

                SliverToBoxAdapter(child: SizedBox(height: context.h(24))),

                SliverToBoxAdapter(
                  child: BlocProvider<ExclusiveDealsBloc>(
                    create: (context) => sl<ExclusiveDealsBloc>(),
                    // child: const DealsSection(),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                      child: const HomeOffersCarousel(categories: ['insurance']),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: context.h(24))),

                const SliverToBoxAdapter(child: PopularDestinations()),
                SliverToBoxAdapter(child: SizedBox(height: context.h(15))),
                const SliverToBoxAdapter(child: TrendingPackages()),
              ],
            ),
          ),

          // ==================================================
          // FLOATING AI BUTTON - Fixed at bottom right
          // ==================================================
          Positioned(
            bottom: context.h(56), // Adjust as needed
            right: context.w(20), // Adjust as needed
            child: GestureDetector(
              onTap: () {
                // Handle AI button tap
                debugPrint("AI button tapped in InsuranceScreen");
                // Add your AI functionality here
              },
              child: Container(
                width: context.w(50),
                height: context.h(50),
                decoration: BoxDecoration(
                  color: context.tBg(Colors.white),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.tBg(Color(0xFFD6E6F9)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/Newgif/ai_frame.png',
                          width: context.w(63),
                          height: context.h(63),
                          fit: BoxFit.cover,
                        ),
                      ),
                      ClipOval(
                        child: Image.asset(
                          // 'assets/Newgif/home_ai.gif',
                          'assets/trisha/robo_ai.gif',
                          width: context.w(65),
                          height: context.h(65),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

