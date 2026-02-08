// lib/features/scanner/domain/entities/emission_estimate.dart
class EmissionEstimate {
  final double totalKgCO2e;

  final Map<String, double> breakdownKg;

  final String summaryText;

  // ✅ NEW — Compensation
  final double treesRequired;
  final int compensationIDR;

  // ✅ NEW — Impact
  final double deforestationM2;
  final double deforestationPercent;
  final int carbonCreditScore;

  EmissionEstimate({
    required this.totalKgCO2e,
    required this.breakdownKg,
    required this.summaryText,
    required this.treesRequired,
    required this.compensationIDR,
    required this.deforestationM2,
    required this.deforestationPercent,
    required this.carbonCreditScore,
  });
}
