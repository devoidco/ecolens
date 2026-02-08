// lib/features/scanner/domain/repositories/ai_repository.dart (Updated)
import 'dart:typed_data';
import '../entities/product_prediction.dart';
import '../entities/emission_estimate.dart';
import '../entities/receipt_item.dart';
import '../entities/multi_item_carbon_footprint.dart';

abstract class AIRepository {
  Future<ProductPrediction> predictFromImage(
    Uint8List imageBytes,
  ); // Add the type Uint8List
  Future<EmissionEstimate> estimateEmissions(ProductPrediction prediction);

  // NEW: OCR and processing methods
  Future<List<ReceiptItem>> extractItemsFromReceiptImage(
    Uint8List imageBytes, // Add the type Uint8List
  ); // OCR method
  Future<MultiItemCarbonFootprint> calculateMultiItemFootprint(
    List<ReceiptItem> items,
  );
}
