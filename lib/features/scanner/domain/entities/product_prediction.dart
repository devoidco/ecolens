// lib/features/scanner/domain/entities/product_prediction.dart
class ProductPrediction {
  final String? label; // e.g., "Aqua 1.5L", "Disposable glove", "Snack bag"
  final double confidence; // 0..1
  final List<MaterialPrediction>
  materials; // predicted materials for product + packaging
  final Map<String, dynamic>? extras; // optional raw model output

  ProductPrediction({
    required this.label,
    required this.confidence,
    required this.materials,
    this.extras,
  });
}

class MaterialPrediction {
  final String
  material; // "PET", "HDPE", "Glass", "Paper", "Cardboard", "Latex", "Nylon"
  final double fraction; // 0..1 portion of product mass (estimate)
  final double massGrams; // estimated grams for that material (optional)

  MaterialPrediction({
    required this.material,
    required this.fraction,
    required this.massGrams,
  });
}
