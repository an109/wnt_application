import 'package:equatable/equatable.dart';

/// One line of the reward wallet: money earned from a referral, used on a booking, or returned.
class RewardTxnEntity extends Equatable {
  final String kind; // earned | used | returned
  final String amount;
  final String balanceAfter;
  final String description;
  final String bookingType;
  final String bookingRef;
  final String? bookingAmount;
  final String createdAt;

  const RewardTxnEntity({
    required this.kind,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    this.bookingType = '',
    this.bookingRef = '',
    this.bookingAmount,
    this.createdAt = '',
  });

  factory RewardTxnEntity.fromJson(Map<String, dynamic> j) => RewardTxnEntity(
    kind: (j['kind'] ?? 'earned').toString(),
    amount: (j['amount'] ?? '0').toString(),
    balanceAfter: (j['balance_after'] ?? '0').toString(),
    description: (j['description'] ?? '').toString(),
    bookingType: (j['booking_type'] ?? '').toString(),
    bookingRef: (j['booking_ref'] ?? '').toString(),
    bookingAmount: j['booking_amount']?.toString(),
    createdAt: (j['created'] ?? '').toString(),
  );

  @override
  List<Object?> get props => [kind, amount, balanceAfter, description, bookingRef, createdAt];
}

class ReferralEntity extends Equatable {
  final bool success;
  final String referralCode;
  final String referralLink;
  final int totalReferrals;
  final String totalEarned;

  /// Per-friend bonus for the referrer (₹) and whether referral bonuses are
  /// switched on. Null on backends that don't send them yet.
  final String? referrerBonus;
  final bool? bonusEnabled;

  /// Reward wallet: balance, total used, the share of a booking it can pay (%), and its history.
  final String rewardBalance;
  final String rewardUsed;
  final String redeemPercent;
  final List<RewardTxnEntity> rewards;

  const ReferralEntity({
    required this.success,
    required this.referralCode,
    required this.referralLink,
    required this.totalReferrals,
    required this.totalEarned,
    this.referrerBonus,
    this.bonusEnabled,
    this.rewardBalance = '0.00',
    this.rewardUsed = '0.00',
    this.redeemPercent = '10',
    this.rewards = const [],
  });

  @override
  List<Object?> get props => [
    success,
    referralCode,
    referralLink,
    totalReferrals,
    totalEarned,
    referrerBonus,
    bonusEnabled,
    rewardBalance,
    rewardUsed,
    redeemPercent,
    rewards,
  ];
}