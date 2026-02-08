// carbon_calculator.dart
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http; // Import http package
import '../constants/api_constants.dart'; // Assuming this file exists with your GROQ key
import 'package:gryn/features/scanner/domain/entities/receipt_item.dart';
import 'package:gryn/features/scanner/domain/entities/multi_item_carbon_footprint.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class CarbonResult {
  final String itemName;
  final double priceIdr;
  final String matchedSector; // This will now be the AI-determined sector
  final double emissionFactor;
  final double pcfKg;
  final double treesNeeded;
  final double deforestationM2;
  final double confidence;
  final String dataSource;

  CarbonResult({
    required this.itemName,
    required this.priceIdr,
    required this.matchedSector,
    required this.emissionFactor,
    required this.pcfKg,
    required this.treesNeeded,
    required this.deforestationM2,
    required this.confidence,
    required this.dataSource,
  });
}

class CarbonCalculator {
  static Map<String, dynamic> _factors = {};
  static Map<String, dynamic> _metadata = {};

  // ignore: non_constant_identifier_names
  static final double IDR_TO_EUR = 0.000057;
  // ignore: non_constant_identifier_names
  static final double INFLATION_2019_TO_2024 = 1.15;

  static final List<Map<String, String>> _safetySettings = [
    {"category": "HARM_CATEGORY_HARASSMENT", "threshold": "BLOCK_NONE"},
    {"category": "HARM_CATEGORY_HATE_SPEECH", "threshold": "BLOCK_NONE"},
    {"category": "HARM_CATEGORY_SEXUALLY_EXPLICIT", "threshold": "BLOCK_NONE"},
    {"category": "HARM_CATEGORY_DANGEROUS_CONTENT", "threshold": "BLOCK_NONE"},
  ];

  static Future<void> initialize() async {
    final String data = await rootBundle.loadString(
      'assets/data/gryn_scientific_factors.json',
    );
    final Map<String, dynamic> jsonData = jsonDecode(data);

    _metadata = jsonData['metadata'] ?? {};
    _factors = Map<String, dynamic>.from(jsonData['factors'] ?? {});

    debugPrint('✅ Loaded ${_factors.length} scientific emission factors');
    debugPrint('   Database: ${_metadata['database'] ?? 'Unknown'}');
  }

  // gemini version
  static Future<String> classifyItemWithAI(
    String itemName,
    String initialCategory,
  ) async {
    try {
      final List<String> availableSectors = _factors.keys.toList();
      String sectorsListString = availableSectors.join('\n');

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );

      final String fullPrompt =
          '''
IMPORTANT: You are an expert environmental economist. Your task is to classify a product based *solely* on its name into ONE of the specific economic sectors defined in the EXIOBASE 3.8.2 database for Indonesia.

CRITICAL RULES:
1.  You MUST return ONLY the name of the sector from the provided list. Do not return anything else.
2.  If the product name is "$itemName", you must choose the most appropriate sector from the list below.
3.  If you are unsure, pick the closest possible match from the list.
4.  If the product does not clearly fit any specific sector, return the fallback sector "general".

Here is the list of available sectors:
$sectorsListString

EXAMPLES:
- Input: "Coca Cola", Output: "Manufacture of beverages"
- Input: "Aqua 1.5L", Output: "Collection, purification and distribution of water (41)"
- Input: "Silver Queen", Output: "Processing of Food products nec"

Now, classify the following product name: "$itemName". Hint (optional): "$initialCategory".
''';

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": fullPrompt},
              ],
            },
          ],
          "safetySettings": _safetySettings,
          "generationConfig": {
            "temperature": 0.0,
            "maxOutputTokens":
                200, // <--- NAIKKAN JADI 200 AGAR AMAN DARI MAX_TOKENS
          },
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // --- SAFE PARSING START (DIPERBAIKI) ---
        // Cek kandidat
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty) {
          debugPrint("AI Classification: No candidates returned.");
          return _findBestFactorKey(initialCategory, itemName);
        }

        final candidate = decoded['candidates'][0];

        // Cek Content dan Parts
        // Masalah Anda sebelumnya: candidate['content'] ada, tapi ['parts'] tidak ada
        if (candidate['content'] == null ||
            candidate['content']['parts'] == null ||
            (candidate['content']['parts'] as List).isEmpty) {
          debugPrint(
            "AI Classification Empty (Finish Reason: ${candidate['finishReason']}). Using fallback.",
          );
          return _findBestFactorKey(initialCategory, itemName);
        }

        String content = candidate['content']['parts'][0]['text'];
        // --- SAFE PARSING END ---

        content = content
            .trim()
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .replaceAll('\n', '')
            .replaceAll('"', '')
            .replaceAll("'", "");

        debugPrint(
          "DEBUG: Gemini AI Trimmed Response for '$itemName': '$content'",
        );

        bool isValid = availableSectors.contains(content);

        if (isValid) {
          return content;
        } else {
          debugPrint(
            "AI Classification Warning: Returned '$content' not in list. Falling back.",
          );
          return _findBestFactorKey(initialCategory, itemName);
        }
      } else {
        debugPrint(
          "AI Classification Error (Status ${response.statusCode}): ${response.body}",
        );
        return _findBestFactorKey(initialCategory, itemName);
      }
    } catch (e) {
      debugPrint("Error calling Gemini for classification: $e");
      return _findBestFactorKey(initialCategory, itemName);
    }
  }

  static Future<CarbonResult> calculate(
    String itemName,
    double priceIdr,
    String initialCategory, // This can be passed as a hint, but AI will decide
  ) async {
    // Use AI to determine the most appropriate sector
    // Call the renamed public method
    String matchedSector = await classifyItemWithAI(
      itemName,
      initialCategory,
    ); // Updated call

    // Get the emission factor from the JSON data based on the AI-determined sector
    double factor = getFactorForCategory(matchedSector);

    // Apply scientific adjustments
    double spendEur = priceIdr * IDR_TO_EUR;
    double spendEur2019 = spendEur / INFLATION_2019_TO_2024;

    // Core calculation
    double pcfKg = spendEur2019 * factor;
    double treesNeeded = pcfKg / 22.0;
    double deforestationM2 = pcfKg * 0.0001; // Placeholder

    return CarbonResult(
      itemName: itemName,
      priceIdr: priceIdr,
      matchedSector: matchedSector, // <-- Use the AI-determined sector
      emissionFactor: factor,
      pcfKg: pcfKg,
      treesNeeded: treesNeeded,
      deforestationM2: deforestationM2,
      confidence: _calculateConfidence(
        matchedSector,
      ), // Use AI sector for confidence
      dataSource: _metadata['database']?.toString() ?? 'Unknown',
    );
  }

  // Calculate for a list of items
  // This now calls the async calculate method
  static Future<MultiItemCarbonFootprint> calculateMulti(
    List<ReceiptItem> items,
  ) async {
    final results = <CarbonResult>[];
    double totalPcfKg = 0;
    double totalTreesNeeded = 0;
    double totalDeforestationM2 = 0;

    for (final item in items) {
      // Use quantity to scale the calculation
      // IMPORTANT: Make the calculate call await here
      final singleItemResult = await calculate(
        item.name,
        item.price,
        item.category ?? item.name.split(' ')[0],
      );
      // Scale the PCF by quantity
      final scaledPcfKg = singleItemResult.pcfKg * item.quantity;
      final scaledTreesNeeded = singleItemResult.treesNeeded * item.quantity;
      final scaledDeforestationM2 =
          singleItemResult.deforestationM2 * item.quantity;

      final scaledResult = CarbonResult(
        itemName: singleItemResult.itemName,
        priceIdr:
            singleItemResult.priceIdr *
            item.quantity, // Total price for quantity
        matchedSector: singleItemResult.matchedSector, // AI-determined sector
        emissionFactor:
            singleItemResult.emissionFactor, // Factor remains per unit
        pcfKg: scaledPcfKg,
        treesNeeded: scaledTreesNeeded,
        deforestationM2: scaledDeforestationM2,
        confidence: singleItemResult.confidence,
        dataSource: singleItemResult.dataSource,
      );

      results.add(scaledResult);
      totalPcfKg += scaledPcfKg;
      totalTreesNeeded += scaledTreesNeeded;
      totalDeforestationM2 += scaledDeforestationM2;
    }

    return MultiItemCarbonFootprint(
      itemResults: results,
      totalPcfKg: totalPcfKg,
      totalTreesNeeded: totalTreesNeeded,
      totalDeforestationM2: totalDeforestationM2,
    );
  }

  // OLD HEURISTIC LOGIC - Kept as fallback
  static String _findBestFactorKey(String sector, String itemName) {
    // 1. Direct match on sector
    if (_factors.containsKey(sector)) {
      return sector; // Return the matched key
    }

    // 2. Keyword matching logic (simplified example)
    final lowerSector = sector.toLowerCase();
    final lowerItemName = itemName.toLowerCase();

    // Example: Check if sector name is a substring of item name or vice-versa
    if (_factors.containsKey(lowerSector)) {
      return lowerSector;
    }

    // Iterate factors for potential keyword match
    for (final factorKey in _factors.keys) {
      final lowerFactorKey = factorKey.toLowerCase();
      if (lowerItemName.contains(lowerFactorKey) ||
          lowerFactorKey.contains(lowerItemName)) {
        return factorKey; // Return the original case-sensitive key
      }
    }

    // 3. Category fallback
    if (sector.isEmpty || sector == 'general') {
      final lowerItemName = itemName.toLowerCase();
      if (lowerItemName.contains('food') ||
          lowerItemName.contains('snack') ||
          lowerItemName.contains('drink')) {
        if (_factors.containsKey('Manufacture of beverages')) {
          return 'Manufacture of beverages';
        }
        if (_factors.containsKey('Processing of Food products nec')) {
          return 'Processing of Food products nec';
        }
      }
    }

    // 4. Global median as last resort
    return _factors.containsKey('global_median')
        ? 'global_median'
        : 'general'; // Fallback key
  }

  static double getFactorForCategory(String category) {
    // This is a simple lookup.
    if (_factors.containsKey(category)) {
      final factorValue = _factors[category];
      if (factorValue is num) {
        return factorValue.toDouble();
      }
    }
    // If no exact match, return a default or the global median if available
    return (_factors['global_median'] ?? 1.0).toDouble();
  }

  static double _calculateConfidence(String sector) {
    // Return a confidence score based on the quality of the match
    // Could be more sophisticated based on AI response metadata if available
    return _factors.containsKey(sector) ? 1.0 : 0.7;
  }

  // gemini version of the above GROQ methods can be implemented similarly if needed.
  static Future<double> estimateTreeCompensationGemini(
    double totalPcfKg,
  ) async {
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [
              {
                "text":
                    'You are an expert in carbon offset calculations. Based on the total CO2e emissions in kg, estimate the number of trees required for compensation, considering average absorption rates. Return only the number as a float.',
              },
            ],
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      'Estimate the number of trees needed to compensate for ${totalPcfKg.toStringAsFixed(2)} kg CO2e.',
                },
              ],
            },
          ],
          "safetySettings": _safetySettings,
          "generationConfig": {
            "temperature": 0.2,
            "maxOutputTokens": 200, // <--- NAIKKAN JADI 200
          },
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // --- SAFE PARSING (DIPERBAIKI) ---
        // Cek candidates
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty) {
          return totalPcfKg / 22.0; // Fallback
        }

        final candidate = decoded['candidates'][0];

        // Cek apakah 'content' atau 'parts' null
        // INI YANG MENYEBABKAN ERROR SEBELUMNYA
        if (candidate['content'] == null ||
            candidate['content']['parts'] == null ||
            (candidate['content']['parts'] as List).isEmpty) {
          debugPrint(
            "Tree Estimation Empty (Finish Reason: ${candidate['finishReason']}). Using fallback.",
          );
          return totalPcfKg / 22.0; // Fallback
        }

        String content = candidate['content']['parts'][0]['text'].trim();
        // --- END SAFE PARSING ---

        final numberMatch = RegExp(r'\d+\.?\d*').firstMatch(content);
        if (numberMatch != null) {
          return double.tryParse(numberMatch.group(0)!) ?? (totalPcfKg / 22.0);
        } else {
          return totalPcfKg / 22.0;
        }
      } else {
        return totalPcfKg / 22.0;
      }
    } catch (e) {
      debugPrint("Error calling Gemini for tree estimation: $e");
      return totalPcfKg / 22.0;
    }
  }

  static Future<double> estimateDeforestationGemini(double totalPcfKg) async {
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [
              {
                "text":
                    'You are an expert in environmental impact assessment. Based on the total CO2e emissions in kg, estimate the equivalent area of deforestation in square meters (m2), considering average carbon storage loss. Return only the number as a float.',
              },
            ],
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      'Estimate the area of deforestation in m2 equivalent to ${totalPcfKg.toStringAsFixed(2)} kg CO2e.',
                },
              ],
            },
          ],
          "safetySettings": _safetySettings, // <--- PENTING
          "generationConfig": {"temperature": 0.2, "maxOutputTokens": 100},
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // --- SAFE PARSING ---
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty ||
            decoded['candidates'][0]['content'] == null) {
          return totalPcfKg * 0.0001; // Fallback
        }

        String content = decoded['candidates'][0]['content']['parts'][0]['text']
            .trim();

        final numberMatch = RegExp(r'\d+\.?\d*').firstMatch(content);
        if (numberMatch != null) {
          return double.tryParse(numberMatch.group(0)!) ?? 0.0;
        } else {
          return totalPcfKg * 0.0001;
        }
      } else {
        return totalPcfKg * 0.0001;
      }
    } catch (e) {
      debugPrint("Error calling Gemini for deforestation: $e");
      return totalPcfKg * 0.0001;
    }
  }

  static Future<String> generateFearFactorGemini(
    double totalPcfKg,
    double deforestationM2,
  ) async {
    final fallback =
        "Your ${totalPcfKg.toStringAsFixed(2)} kg CO2e could contribute to deforestation equivalent to ${deforestationM2.toStringAsFixed(15)} m2, impacting ecosystems and biodiversity.";

    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [
              {
                "text":
                    'You are an expert in environmental communication. Generate a compelling and dynamic "fear factor" narrative based on the provided CO2e emissions and deforestation area. Describe the potential environmental impact in a way that highlights the significance of the numbers. Keep it concise but impactful.',
              },
            ],
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      'Generate a fear factor narrative for ${totalPcfKg.toStringAsFixed(2)} kg CO2e, which equals approximately ${deforestationM2.toStringAsFixed(15)} m2 of deforestation.',
                },
              ],
            },
          ],
          // INI PALING PENTING UNTUK FEAR FACTOR AGAR TIDAK DIBLOKIR
          "safetySettings": _safetySettings,
          "generationConfig": {"temperature": 0.8, "maxOutputTokens": 500},
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // --- SAFE PARSING ---
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty ||
            decoded['candidates'][0]['content'] == null) {
          return fallback;
        }

        String content = decoded['candidates'][0]['content']['parts'][0]['text']
            .trim();
        return content;
      } else {
        debugPrint(
          "Gemini Fear Factor Error: ${response.statusCode} - ${response.body}",
        );
        return fallback;
      }
    } catch (e) {
      debugPrint("Error calling Gemini for fear factor: $e");
      return fallback;
    }
  }
}
