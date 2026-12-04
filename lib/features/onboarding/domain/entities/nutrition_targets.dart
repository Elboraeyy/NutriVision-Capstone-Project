/// Calculated or user-customized daily nutrition & hydration targets.
class NutritionTargets {
  const NutritionTargets({
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.waterMl,
    this.isPersonalizedFromMetrics = false,
    this.isCustomOverride = false,
  });

  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final int waterMl;
  final bool isPersonalizedFromMetrics;
  final bool isCustomOverride;

  NutritionTargets copyWith({
    int? calories,
    int? proteinGrams,
    int? carbsGrams,
    int? fatGrams,
    int? waterMl,
    bool? isPersonalizedFromMetrics,
    bool? isCustomOverride,
  }) {
    return NutritionTargets(
      calories: calories ?? this.calories,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      waterMl: waterMl ?? this.waterMl,
      isPersonalizedFromMetrics:
          isPersonalizedFromMetrics ?? this.isPersonalizedFromMetrics,
      isCustomOverride: isCustomOverride ?? this.isCustomOverride,
    );
  }

  Map<String, dynamic> toJson() => {
    'calories': calories,
    'proteinGrams': proteinGrams,
    'carbsGrams': carbsGrams,
    'fatGrams': fatGrams,
    'waterMl': waterMl,
    'isPersonalizedFromMetrics': isPersonalizedFromMetrics,
    'isCustomOverride': isCustomOverride,
  };

  factory NutritionTargets.fromJson(Map<String, dynamic> json) {
    return NutritionTargets(
      calories: (json['calories'] as num?)?.toInt() ?? 2000,
      proteinGrams: (json['proteinGrams'] as num?)?.toInt() ?? 125,
      carbsGrams: (json['carbsGrams'] as num?)?.toInt() ?? 225,
      fatGrams: (json['fatGrams'] as num?)?.toInt() ?? 67,
      waterMl: (json['waterMl'] as num?)?.toInt() ?? 2000,
      isPersonalizedFromMetrics:
          json['isPersonalizedFromMetrics'] as bool? ?? false,
      isCustomOverride: json['isCustomOverride'] as bool? ?? false,
    );
  }
}
