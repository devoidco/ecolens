import '../../domain/entities/product_prediction.dart';

class ProductPredictionModel extends ProductPrediction {
  ProductPredictionModel({
    required super.label,
    required super.confidence,
    required super.materials,
    super.extras,
  });

  factory ProductPredictionModel.fromJson(Map<String, dynamic> json) {
    final rawMaterials = json['materials'] as List? ?? [];

    return ProductPredictionModel(
      label: json['label'] ?? json['product_name'] ?? 'Unknown product',
      confidence: (json['confidence'] ?? 0.6).toDouble(),
      materials: rawMaterials.map((m) {
        return MaterialPrediction(
          material: m['material'] ?? 'Unknown',
          fraction: (m['fraction'] ?? 0.0).toDouble(),
          massGrams: (m['mass_grams'] ?? 0.0).toDouble(),
        );
      }).toList(),
      extras: json,
    );
  }
}
