// lib/features/scanner/data/repositories/ai_repository_impl.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:gryn/core/constants/api_constants.dart';
import '../../domain/entities/product_prediction.dart';
import '../../domain/entities/emission_estimate.dart';
import '../../domain/repositories/ai_repository.dart';
import '../datasources/groq_vision_datasource.dart';
import '../models/product_prediction_model.dart';
import '../../domain/entities/receipt_item.dart';
import '../../domain/entities/multi_item_carbon_footprint.dart';
import 'package:gryn/core/services/carbon_calculator.dart';

class AIRepositoryImpl implements AIRepository {
  final GroqVisionDatasource datasource;

  AIRepositoryImpl(this.datasource);

  @override
  Future<ProductPrediction> predictFromImage(imageBytes) async {
    final json = await datasource.analyzeImage(imageBytes);
    return ProductPredictionModel.fromJson(json);
  }

  @override
  Future<EmissionEstimate> estimateEmissions(
    ProductPrediction prediction, // Now expects a prediction with a category
  ) async {
    // NEW LOGIC: Use CarbonCalculator's factors from JSON based on prediction category
    // This assumes ProductPrediction has a field that maps to a category in the JSON.
    // Let's assume `prediction.label` is the best guess for the category.
    // You might need a more sophisticated mapping depending on your GROQ prompt and output.
    String category =
        prediction.label ?? 'general'; // Fallback if label is null

    // Get the emission factor from CarbonCalculator's loaded data
    // NOTE: This part now uses the public AI classification method
    // Use the public method from CarbonCalculator
    String matchedCategory = await CarbonCalculator.classifyItemWithAI(
      // Updated call
      category, // Use label as item name
      '', // No initial category hint for this specific use case
    );
    double factor = CarbonCalculator.getFactorForCategory(matchedCategory);

    // ... (rest of the method logic remains the same, using matchedCategory and factor)
    // For demonstration, let's assume we have a price in IDR passed separately or estimated.
    // Since it's not in ProductPrediction, we'll calculate a "per unit" estimate based on factor.
    // Let's assume 1 "unit" of this category (based on label) costs 1 EUR for calculation purposes.
    // This is a simplification. In practice, you'd need price information.
    double hypotheticalSpendEur = 1.0; // Placeholder
    double totalKgCO2e = hypotheticalSpendEur * factor;

    // Calculate compensation and impact using GROQ or fallback methods
    // Using fallback methods here as examples, you'd call the GROQ methods in CarbonCalculator
    // if you want AI-generated estimates based on the totalKgCO2e calculated.
    double treesRequired =
        await CarbonCalculator.estimateTreeCompensationGemini(totalKgCO2e);
    double deforestationM2 = await CarbonCalculator.estimateDeforestationGemini(
      totalKgCO2e,
    );
    // String fearFactor = await CarbonCalculator.generateFearFactorGROQ(
    //   totalKgCO2e,
    //   deforestationM2,
    // );

    // The breakdown doesn't make sense in this context as we are using a category factor,
    // not individual materials. We might just report the category and its factor.
    Map<String, double> breakdownKg = {
      matchedCategory:
          totalKgCO2e, // Assign the calculated CO2e to the identified category
    };

    // Placeholder for other calculations if needed
    const int treeCostIDR = 52000; // Example cost per tree
    final int compensationIDR = (treesRequired * treeCostIDR).round();
    // Approximate deforestation percentage calculation (simplified)
    const double baselineDeforestationM2 = 1000000.0; // Example baseline
    final double deforestationPercent =
        (deforestationM2 / baselineDeforestationM2) * 100;
    final int carbonCreditScore = (100 - (totalKgCO2e * 4))
        .clamp(0, 100)
        .round();

    return EmissionEstimate(
      totalKgCO2e: totalKgCO2e,
      breakdownKg: breakdownKg,
      summaryText:
          'Estimated from category: $matchedCategory (Factor: ${factor.toStringAsFixed(4)} kg/€)',
      treesRequired: treesRequired,
      compensationIDR: compensationIDR,
      deforestationM2: deforestationM2,
      deforestationPercent: deforestationPercent,
      carbonCreditScore: carbonCreditScore,
    );
  }

  // NEW: OCR Implementation using GROQ AI llama-4-scout-17b-16e-instruct
  @override
  Future<List<ReceiptItem>> extractItemsFromReceiptImage(
    Uint8List imageBytes,
  ) async {
    try {
      final base64Image = base64Encode(imageBytes);

      final response = await http.post(
        Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $groqApiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model':
              'meta-llama/llama-4-scout-17b-16e-instruct', // Use the specified model
          'messages': [
            {
              'role': 'system',
              'content': '''
You are an OCR assistant for retail receipts.
Analyze the image and return a JSON list of items.
Each item should have 'name', 'quantity', and 'price' fields.
Example format:
[
  {"name": "Aqua 1.5L", "quantity": 2, "price": 11000},
  {"name": "Silver Queen", "quantity": 1, "price": 18500}
]
If quantity is not explicitly listed, assume quantity is 1.
''',
            },
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text': 'Extract items from this receipt image.',
                },
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
                },
              ],
            },
          ],
          'temperature': 0.1, // Low for more deterministic output
          'max_tokens': 1000,
          'top_p': 1,
          'stream':
              false, // Use stream: true if you want streaming, but handle differently
          'stop': null,
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        String content = decoded['choices'][0]['message']['content'];
        content = content
            .trim()
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .replaceAll('\n', '');
        final List<dynamic> itemsJson = jsonDecode(content);

        return itemsJson
            .map(
              (json) => ReceiptItem(
                name: json['name'] as String,
                quantity:
                    (json['quantity'] as num?)?.toInt() ??
                    1, // Default to 1 if quantity is missing
                price: (json['price'] as num).toDouble(),
              ),
            )
            .toList();
      } else {
        throw Exception('GROQ API Error: ${response.body}');
      }
    } catch (e) {
      debugPrint("Error performing OCR on receipt image: $e");
      // Re-throw the error so the caller (e.g., notifier) can handle it
      rethrow;
    }
  }

  // NEW: Multi-item Carbon Footprint Calculation
  @override
  Future<MultiItemCarbonFootprint> calculateMultiItemFootprint(
    List<ReceiptItem>
    items, // This now refers to the domain entity with quantity
  ) async {
    // Pass the domain items directly to CarbonCalculator.calculateMulti
    // NOTE: This method is now async and needs to be awaited
    final footprint = await CarbonCalculator.calculateMulti(
      items,
    ); // <-- AWAIT HERE

    return MultiItemCarbonFootprint(
      itemResults:
          footprint.itemResults, // These are CarbonResult from the calculator
      totalPcfKg: footprint.totalPcfKg,
      totalTreesNeeded: footprint.totalTreesNeeded,
      totalDeforestationM2: footprint.totalDeforestationM2,
    );
  }
}
