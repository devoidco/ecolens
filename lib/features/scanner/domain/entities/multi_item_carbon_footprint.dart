// lib/features/scanner/domain/entities/multi_item_carbon_footprint.dart
import 'package:gryn/core/services/carbon_calculator.dart';

class MultiItemCarbonFootprint {
  final List<CarbonResult> itemResults;
  final double totalPcfKg;
  final double totalTreesNeeded;
  final double totalDeforestationM2;

  MultiItemCarbonFootprint({
    required this.itemResults,
    required this.totalPcfKg,
    required this.totalTreesNeeded,
    required this.totalDeforestationM2,
  });
}
