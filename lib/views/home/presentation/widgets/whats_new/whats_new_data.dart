import 'package:flutter/material.dart';

import '../../../../AKInsurance/presentation/screens/ins_home_screen.dart';
import '../../../../ReferCode/presentation/screen/refer_earn_screen.dart';
import '../../../../WalletStatus/presentation/screen/loyalty_tier_screen.dart';
import '../../../../visa/presentation/screen/visa_screen.dart';
import '../../../../wallet/wallet/screen/wallet_screen.dart';

// Every image below is either an asset path (`assets/whats_new/x.png`) or a
// network URL (`https://…`). If it is missing or fails to load, the icon next
// to it is shown instead, so a story never breaks.

/// One point in a slide's 2×2 feature grid.
class WhatsNewPoint {
  final IconData icon;
  final String title;
  final String text;

  const WhatsNewPoint(this.icon, this.title, this.text);
}

/// One full-screen page of a story: tag ribbon, title, subtitle, feature
/// grid and a hero picture at the bottom.
class WhatsNewSlide {
  final String tag;
  final String title;
  final String subtitle;
  final List<WhatsNewPoint> points;
  final List<Color> background;

  /// Picture at the bottom of the slide (transparent PNG works best,
  /// about 800×600). Falls back to [heroIcon].
  final String? heroImage;
  final IconData heroIcon;

  /// Optional full-screen background picture behind the text.
  final String? backgroundImage;

  const WhatsNewSlide({
    this.tag = 'INTRODUCING',
    required this.title,
    this.subtitle = '',
    this.points = const [],
    this.background = const [Color(0xFFE8F4FD), Color(0xFFB9D7F0)],
    this.heroImage,
    this.heroIcon = Icons.auto_awesome_rounded,
    this.backgroundImage,
  });
}

/// One circle in the "What's New" rail and the slides it opens.
class WhatsNewStory {
  /// Stable id; used to remember which stories the user has already seen.
  final String id;
  final String label;

  /// Square picture in the circle (about 300×300). Falls back to [icon] on
  /// [iconGradient].
  final String? thumbnail;

  /// true for an icon or illustration (drawn whole on a light circle with
  /// some padding); false for a photo (cropped to fill the circle).
  final bool thumbnailPadded;
  final IconData icon;
  final List<Color> iconGradient;

  final List<WhatsNewSlide> slides;

  /// Optional "Know More" button at the bottom of the viewer.
  final String? ctaLabel;
  final WidgetBuilder? ctaScreen;

  const WhatsNewStory({
    required this.id,
    required this.label,
    this.thumbnail,
    this.thumbnailPadded = false,
    required this.icon,
    required this.iconGradient,
    required this.slides,
    this.ctaLabel,
    this.ctaScreen,
  });
}

const _dir = 'assets/whats_new';

/// The stories shown on the home screen, in order. Add, remove or reorder
/// entries here; change an [WhatsNewStory.id] to show it as new again.
final List<WhatsNewStory> whatsNewStories = [
  const WhatsNewStory(
    id: 'dark_mode_v1',
    label: 'Introducing Dark Mode',
    thumbnail: 'assets/visa/visa_home_hero.webp',
    icon: Icons.dark_mode_rounded,
    iconGradient: [Color(0xFF2B2D42), Color(0xFF0B0B10)],
    slides: [
      WhatsNewSlide(
        title: 'Dark Mode',
        subtitle: 'Easy on your eyes, day or night',
        heroImage: '$_dir/dark_mode_hero.png',
        heroIcon: Icons.nightlight_round,
        background: [Color(0xFF3A3F55), Color(0xFF0B0B10)],
        points: [
          WhatsNewPoint(Icons.visibility_rounded, 'Comfortable',
              'Less glare when planning trips at night'),
          WhatsNewPoint(Icons.battery_charging_full_rounded, 'Saves battery',
              'Darker screens use less power'),
          WhatsNewPoint(Icons.toggle_on_rounded, 'One tap',
              'Switch it on from the menu'),
          WhatsNewPoint(Icons.save_rounded, 'Remembered',
              'Your choice stays after you reopen the app'),
        ],
      ),
      WhatsNewSlide(
        tag: 'HOW TO',
        title: 'Turn it on',
        subtitle: 'Open the ☰ menu on the home screen and switch on "Dark mode".',
        heroImage: '$_dir/dark_mode_howto.png',
        heroIcon: Icons.menu_rounded,
        background: [Color(0xFF3A3F55), Color(0xFF0B0B10)],
      ),
    ],
  ),
  WhatsNewStory(
    id: 'refer_earn_v1',
    label: 'Refer & Earn Rewards',
    thumbnail: 'assets/Newimage/reward.webp',
    // thumbnailPadded: true,
    icon: Icons.card_giftcard_rounded,
    iconGradient: const [Color(0xFFFFB36B), Color(0xFFFF6600)],
    ctaLabel: 'Refer Now',
    ctaScreen: (_) => const ReferEarnScreen(),
    slides: const [
      WhatsNewSlide(
        title: 'Refer & Earn',
        subtitle: 'Invite friends and get rewarded on every booking they make',
        heroImage: '$_dir/refer_hero.png',
        heroIcon: Icons.people_alt_rounded,
        background: [Color(0xFFFFF1E6), Color(0xFFFFCFA8)],
        points: [
          WhatsNewPoint(Icons.share_rounded, 'Share your code',
              'Send your referral code to friends'),
          WhatsNewPoint(Icons.person_add_alt_1_rounded, 'They sign up',
              'Friends join using your code'),
          WhatsNewPoint(Icons.flight_takeoff_rounded, 'They book',
              'Their first trip unlocks your reward'),
          WhatsNewPoint(Icons.account_balance_wallet_rounded, 'You earn',
              'Rewards land in your wallet'),
        ],
      ),
    ],
  ),
  WhatsNewStory(
    id: 'wallet_v1',
    label: 'WanderNova Wallet',
    thumbnail: 'assets/Newimage/ww.webp',
    // thumbnail: 'assets/NewIcons/wallet.png',
    // thumbnailPadded: true,
    icon: Icons.account_balance_wallet_rounded,
    iconGradient: const [Color(0xFF5FD0FF), Color(0xFF0066CB)],
    ctaLabel: 'Open Wallet',
    ctaScreen: (_) => const WalletScreen(),
    slides: const [
      WhatsNewSlide(
        title: 'WanderNova Wallet',
        subtitle: 'A faster way to pay for your trips',
        heroImage: '$_dir/wallet_hero.png',
        heroIcon: Icons.account_balance_wallet_rounded,
        points: [
          WhatsNewPoint(Icons.bolt_rounded, 'Faster checkout',
              'Pay from your balance in one tap'),
          WhatsNewPoint(Icons.add_card_rounded, 'Easy top-up',
              'Add money whenever you like'),
          WhatsNewPoint(Icons.redeem_rounded, 'Rewards',
              'Referral earnings are credited here'),
          WhatsNewPoint(Icons.receipt_long_rounded, 'Full history',
              'See every credit and debit'),
        ],
      ),
    ],
  ),
  WhatsNewStory(
    id: 'loyalty_v1',
    label: 'Loyalty Tiers & Perks',
    // thumbnail: 'assets/Newimage/loyalty.webp',
    thumbnail: 'assets/Newimage/loyalty_02.webp',
    // thumbnail: 'assets/NewIcons/credit.png',
    // thumbnailPadded: true,
    icon: Icons.workspace_premium_rounded,
    iconGradient: const [Color(0xFFFFE27A), Color(0xFFCD7F32)],
    ctaLabel: 'See My Tier',
    ctaScreen: (_) => const LoyaltyTierScreen(),
    slides: const [
      WhatsNewSlide(
        title: 'Loyalty Tiers',
        subtitle: 'The more you travel, the more you get',
        heroImage: '$_dir/loyalty_hero.png',
        heroIcon: Icons.workspace_premium_rounded,
        background: [Color(0xFFFFF8E1), Color(0xFFF3D9A4)],
        points: [
          WhatsNewPoint(Icons.looks_one_rounded, 'Bronze',
              'Start earning from your first booking'),
          WhatsNewPoint(Icons.looks_two_rounded, 'Silver',
              'Booking vouchers and priority support'),
          WhatsNewPoint(Icons.looks_3_rounded, 'Gold',
              'Bigger vouchers and lounge perks'),
          WhatsNewPoint(Icons.diamond_rounded, 'Platinum',
              'Upgrades and 24/7 concierge'),
        ],
      ),
    ],
  ),
  WhatsNewStory(
    id: 'visa_v1',
    label: 'Apply Visa Online',
    thumbnail: 'assets/Newimage/loyalty.webp',
    // thumbnail: 'assets/visa/visa_tough_1.jpg',
    icon: Icons.assignment_ind_rounded,
    iconGradient: const [Color(0xFF8E7BFF), Color(0xFF4B3BCF)],
    ctaLabel: 'Apply for Visa',
    ctaScreen: (_) => const VisaScreen(),
    slides: const [
      WhatsNewSlide(
        title: 'Visa with WanderNova',
        subtitle: 'Apply for your visa without leaving the app',
        heroImage: 'assets/visa/visa_home_hero.webp',
        heroIcon: Icons.public_rounded,
        background: [Color(0xFFEDEBFF), Color(0xFFC9C2FF)],
        points: [
          WhatsNewPoint(Icons.travel_explore_rounded, 'Pick a country',
              'Browse popular visa destinations'),
          WhatsNewPoint(Icons.upload_file_rounded, 'Upload documents',
              'Submit everything online'),
          WhatsNewPoint(Icons.track_changes_rounded, 'Track status',
              'Follow your application anytime'),
          WhatsNewPoint(Icons.support_agent_rounded, 'Expert help',
              'Our team checks your application'),
        ],
      ),
    ],
  ),
  WhatsNewStory(
    id: 'insurance_v1',
    label: 'Travel Insurance',
    thumbnail: 'assets/Newimage/insurance.webp',
    // thumbnailPadded: true,
    icon: Icons.health_and_safety_rounded,
    iconGradient: const [Color(0xFF5EE0A0), Color(0xFF1E9E5A)],
    ctaLabel: 'Get Insured',
    ctaScreen: (_) => const InsHomeScreen(),
    slides: const [
      WhatsNewSlide(
        title: 'Travel Insurance',
        subtitle: 'Travel worry-free with cover for the unexpected',
        heroImage: 'assets/Newimage/traveller.webp',
        heroIcon: Icons.health_and_safety_rounded,
        background: [Color(0xFFE6F8EE), Color(0xFFB7E8CC)],
        points: [
          WhatsNewPoint(Icons.local_hospital_rounded, 'Medical cover',
              'Emergency treatment while you travel'),
          WhatsNewPoint(Icons.luggage_rounded, 'Baggage cover',
              'Protection for lost or delayed bags'),
          WhatsNewPoint(Icons.event_busy_rounded, 'Trip cancellation',
              'Get covered if plans change suddenly'),
          WhatsNewPoint(Icons.bolt_rounded, 'Instant policy',
              'Buy online in a few taps'),
        ],
      ),
    ],
  ),
];
