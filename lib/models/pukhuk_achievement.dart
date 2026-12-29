/// Achievement definition aligned with `@digitalcanopy/achievements` schema IDs.
class PukHukAchievement {
  final String id;
  final String packageSchemaId;
  final String title;
  final String description;
  final String iconName;
  final int targetValue;
  final String statKey;
  final String rewardLabel;
  final String rewardPuckSkin;
  final String rewardTableSkin;

  const PukHukAchievement({
    required this.id,
    required this.packageSchemaId,
    required this.title,
    required this.description,
    required this.iconName,
    required this.targetValue,
    required this.statKey,
    required this.rewardLabel,
    required this.rewardPuckSkin,
    required this.rewardTableSkin,
  });

  double progressFraction(int currentValue) {
    if (targetValue <= 0) return 0.0;
    return (currentValue / targetValue).clamp(0.0, 1.0);
  }

  static const List<PukHukAchievement> coreMilestones = [
    PukHukAchievement(
      id: 'FIRST_HUK',
      packageSchemaId: '@digitalcanopy/achievements:puk_huk.first_huk',
      title: 'First Huk',
      description: 'Complete your first ranked or sparring match.',
      iconName: 'emoji_events',
      targetValue: 1,
      statKey: 'totalGames',
      rewardLabel: 'Classic Chrome Puck',
      rewardPuckSkin: 'classic',
      rewardTableSkin: 'classic_maple',
    ),
    PukHukAchievement(
      id: 'RAZOR_EDGE_HANGER',
      packageSchemaId: '@digitalcanopy/achievements:puk_huk.razor_edge_hanger',
      title: 'Razor-Edge Hanger',
      description: 'Land a 4-point hanger overhanging the far lip.',
      iconName: 'gps_fixed',
      targetValue: 1,
      statKey: 'hangerCount',
      rewardLabel: 'Tournament Gold Puck',
      rewardPuckSkin: 'gold',
      rewardTableSkin: 'classic_maple',
    ),
    PukHukAchievement(
      id: 'SHUTOUT_SWEEP',
      packageSchemaId: '@digitalcanopy/achievements:puk_huk.shutout_sweep',
      title: 'Shutout Sweep',
      description: 'Win 5 matches in a single streak.',
      iconName: 'whatshot',
      targetValue: 5,
      statKey: 'bestWinStreak',
      rewardLabel: 'Cyber Neon Deck',
      rewardPuckSkin: 'cyber_neon',
      rewardTableSkin: 'cyber_neon',
    ),
    PukHukAchievement(
      id: 'PRECISION_SLOW_ROLL',
      packageSchemaId: '@digitalcanopy/achievements:puk_huk.precision_slow_roll',
      title: 'Precision Slow Roll',
      description: 'Slide a puck at least 3.4 m down the lane.',
      iconName: 'social_distance',
      targetValue: 340,
      statKey: 'longestDistanceCm',
      rewardLabel: 'Alpine Ice Table',
      rewardPuckSkin: 'alpine_ice',
      rewardTableSkin: 'alpine_ice',
    ),
    PukHukAchievement(
      id: 'ELO_CONTENDER_1400',
      packageSchemaId: '@digitalcanopy/achievements:puk_huk.elo_contender_1400',
      title: 'ELO Contender 1400',
      description: 'Climb to 1400 ELO on the ranked ladder.',
      iconName: 'workspace_premium',
      targetValue: 1400,
      statKey: 'elo',
      rewardLabel: 'Obsidian Edge Puck',
      rewardPuckSkin: 'obsidian',
      rewardTableSkin: 'cyber_neon',
    ),
  ];
}
