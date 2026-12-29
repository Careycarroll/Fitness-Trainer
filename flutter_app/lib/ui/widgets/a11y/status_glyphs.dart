import 'package:flutter/material.dart';

import '../../../engine/fatigue_budget_engine.dart';
import '../../../engine/readiness_engine.dart';

/// Opt-in colorblind-friendly icon/glyph redundancy helpers (`#272`).
IconData fatigueZoneIcon(FatigueZone zone) => switch (zone) {
      FatigueZone.fresh => Icons.check_circle_outline,
      FatigueZone.productive => Icons.trending_up,
      FatigueZone.nearCap => Icons.warning_amber_rounded,
      FatigueZone.overBudget => Icons.error_outline,
    };

IconData mrvZoneIcon(LiveMrvZone zone, {bool willExceed = false}) {
  if (zone == LiveMrvZone.overMrv) return Icons.dangerous_outlined;
  if (willExceed || zone == LiveMrvZone.nearMrv) {
    return Icons.warning_amber_rounded;
  }
  return switch (zone) {
    LiveMrvZone.belowMev => Icons.arrow_downward_rounded,
    LiveMrvZone.productive => Icons.check_circle_outline,
    LiveMrvZone.nearMrv => Icons.warning_amber_rounded,
    LiveMrvZone.overMrv => Icons.dangerous_outlined,
  };
}

IconData readinessTierIcon(ReadinessTier tier) => switch (tier) {
      ReadinessTier.peak => Icons.bolt,
      ReadinessTier.normal => Icons.check_circle_outline,
      ReadinessTier.fatigued => Icons.trending_down,
      ReadinessTier.recovery => Icons.bedtime_outlined,
    };
