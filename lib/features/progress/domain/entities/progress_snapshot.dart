import 'insight_summary.dart';
import 'nutrition_tip.dart';
import 'nutrient_comparison.dart';
import 'weekly_nutrient_day.dart';

/// Complete progress and insights snapshot for a selected time horizon.
class ProgressSnapshot {
  const ProgressSnapshot({
    required this.range,
    required this.dailyTitle,
    required this.statusChipLabel,
    required this.dateAndSourceLabel,
    required this.comparisons,
    required this.estimateDisclosure,
    required this.weekRangeLabel,
    required this.weeklyDays,
    required this.missingDataLegend,
    required this.dataScopeLabel,
    required this.chartExplanation,
    required this.suggestion,
    required this.pattern,
    required this.transparencyTitle,
    required this.transparencyDescription,
    this.tips = const [],
  });

  final ProgressRange range;
  final String dailyTitle;
  final String statusChipLabel;
  final String dateAndSourceLabel;
  final List<NutrientComparison> comparisons;
  final String estimateDisclosure;
  final String weekRangeLabel;
  final List<WeeklyNutrientDay> weeklyDays;
  final String missingDataLegend;
  final String dataScopeLabel;
  final String chartExplanation;
  final InsightSuggestion suggestion;
  final ProgressPattern pattern;
  final String transparencyTitle;
  final String transparencyDescription;

  /// Personal tips from the user's own data (at most three, most useful
  /// first); empty when there is nothing true to say yet.
  final List<NutritionTip> tips;

  ProgressSnapshot withTips(List<NutritionTip> value) => ProgressSnapshot(
    range: range,
    dailyTitle: dailyTitle,
    statusChipLabel: statusChipLabel,
    dateAndSourceLabel: dateAndSourceLabel,
    comparisons: comparisons,
    estimateDisclosure: estimateDisclosure,
    weekRangeLabel: weekRangeLabel,
    weeklyDays: weeklyDays,
    missingDataLegend: missingDataLegend,
    dataScopeLabel: dataScopeLabel,
    chartExplanation: chartExplanation,
    suggestion: suggestion,
    pattern: pattern,
    transparencyTitle: transparencyTitle,
    transparencyDescription: transparencyDescription,
    tips: value,
  );
}
