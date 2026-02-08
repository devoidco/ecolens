// lib/features/scanner/presentation/pages/item_scanner_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart';

import 'package:gryn/features/scanner/domain/entities/receipt_item.dart';

import 'package:gryn/core/constants/api_constants.dart';
import 'package:gryn/core/services/carbon_calculator.dart';
import 'package:gryn/features/auth/presentation/providers/auth_provider.dart';
import 'package:gryn/features/auth/data/models/pcf_history.dart';

class ItemScannerPage extends ConsumerStatefulWidget {
  const ItemScannerPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ItemScannerPageState();
}

class _ItemScannerPageState extends ConsumerState<ItemScannerPage> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  String _itemName = '';
  double _itemPrice = 0.0;
  CarbonResult? _carbonResult; // Result for the single identified item
  double _treesNeeded = 0.0;
  double _deforestationM2 = 0.0;
  String _fearFactor = '';
  bool _isLoading = false;
  String? _error;

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      _imageBytes = await file.readAsBytes();
      _recognizeItem();
    }
  }

  Future<void> _captureImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.camera);
    if (file != null) {
      _imageBytes = await file.readAsBytes();
      _recognizeItem();
    }
  }

  // gemini version
  Future<void> _recognizeItem() async {
    debugPrint("DEBUG: _recognizeItem called");
    if (_imageBytes == null) {
      debugPrint("DEBUG: _imageBytes is null, returning early");
      return;
    }
    debugPrint("DEBUG: _imageBytes is not null, proceeding");

    setState(() {
      _isLoading = true;
      _error = null;
      _itemName = '';
      _itemPrice = 0.0;
      _carbonResult = null;
    });
    debugPrint("DEBUG: State updated to loading (isLoading = true)");

    try {
      final base64Image = base64Encode(_imageBytes!);
      debugPrint(
        "DEBUG: Image encoded to base64, length: ${base64Image.length}",
      );

      // URL Endpoint Gemini
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );
      debugPrint("DEBUG: API URL defined: $uri");

      debugPrint("DEBUG: Preparing to make HTTP POST request...");

      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              // 1. System Prompt (Dipindahkan ke system_instruction)
              "system_instruction": {
                "parts": [
                  {
                    "text": '''
You are an image recognition assistant.
Identify the product in the image and return its name.
Example response: "Coca-Cola 330ml Can"
''',
                  },
                ],
              },
              // 2. User Prompt + Gambar (Masuk ke contents)
              "contents": [
                {
                  "parts": [
                    // Text Prompt
                    {"text": 'Return only the product name, nothing else.'},
                    // Image Data
                    {
                      "inline_data": {
                        "mime_type": "image/jpeg",
                        "data": base64Image,
                      },
                    },
                  ],
                },
              ],
              // 3. Safety Settings (Wajib BLOCK_NONE agar tidak error pada produk tertentu)
              "safetySettings": [
                {
                  "category": "HARM_CATEGORY_HARASSMENT",
                  "threshold": "BLOCK_NONE",
                },
                {
                  "category": "HARM_CATEGORY_HATE_SPEECH",
                  "threshold": "BLOCK_NONE",
                },
                {
                  "category": "HARM_CATEGORY_SEXUALLY_EXPLICIT",
                  "threshold": "BLOCK_NONE",
                },
                {
                  "category": "HARM_CATEGORY_DANGEROUS_CONTENT",
                  "threshold": "BLOCK_NONE",
                },
              ],
              // 4. Config (Low Temp & Safe Token Limit)
              "generationConfig": {
                "temperature": 0.1,
                "maxOutputTokens": 200, // Dinaikkan sedikit agar aman
              },
            }),
          )
          .timeout(const Duration(seconds: 45));

      debugPrint(
        "DEBUG: HTTP POST request completed, status code: ${response.statusCode}",
      );

      if (response.statusCode == 200) {
        debugPrint("DEBUG: Received 200 OK response");
        final decoded = jsonDecode(response.body);

        // --- SAFE PARSING LOGIC (Anti Crash) ---
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty) {
          throw Exception('Gemini returned no candidates');
        }

        final candidate = decoded['candidates'][0];

        // Cek apakah 'content' atau 'parts' null (misal karena finishReason: OTHER)
        if (candidate['content'] == null ||
            candidate['content']['parts'] == null ||
            (candidate['content']['parts'] as List).isEmpty) {
          throw Exception(
            'Gemini returned empty content (Finish Reason: ${candidate['finishReason']})',
          );
        }

        String content = candidate['content']['parts'][0]['text'];
        // --- END SAFE PARSING ---

        content = content.trim();
        debugPrint("DEBUG: Decoded content from API: $content");

        setState(() {
          _itemName = content;
          _isLoading = false;
        });
        debugPrint(
          "DEBUG: State updated with item name: $_itemName and isLoading = false",
        );
      } else {
        debugPrint("DEBUG: Received non-200 response: ${response.statusCode}");
        final errorBody = response.body;
        debugPrint(
          "Gemini API Error (Status ${response.statusCode}): $errorBody",
        );
        throw Exception('Gemini API Error: $errorBody');
      }
    } catch (e) {
      debugPrint("DEBUG: Exception caught in _recognizeItem: $e");
      debugPrint("Error in _recognizeItem: $e");
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
      debugPrint("DEBUG: State updated with error and loading = false");
    }
    debugPrint(
      "DEBUG: _recognizeItem function finished (either successfully or via catch)",
    );
  }

  Future<void> _calculateFootprint() async {
    if (_itemName.isEmpty || _itemPrice <= 0) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Use a default or category-based sector for single items
      final sector = _itemName.split(' ')[0].toLowerCase();
      // NOTE: This method is now async and needs to be awaited
      final result = await CarbonCalculator.calculate(
        _itemName,
        _itemPrice,
        sector,
      ); // <-- AWAIT HERE
      final trees = await CarbonCalculator.estimateTreeCompensationGemini(
        result.pcfKg,
      );
      final deforestation = await CarbonCalculator.estimateDeforestationGemini(
        result.pcfKg,
      );
      final fearFactor = await CarbonCalculator.generateFearFactorGemini(
        result.pcfKg,
        deforestation,
      );

      setState(() {
        _carbonResult = result;
        _treesNeeded = trees;
        _deforestationM2 = deforestation;
        _fearFactor = fearFactor;
      });
    } catch (e) {
      setState(() {
        _error = 'Error calculating footprint: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _submitResults() async {
    // --- CORRECTED: Get the AuthState object from the AsyncValue ---
    final authState = ref.read(authStateProvider).value; // Gets AuthState?
    debugPrint("DEBUG: _submitResults - authState from provider: $authState");
    debugPrint("DEBUG: _submitResults - _carbonResult: $_carbonResult");

    // Check if the user is actually signed in (authState is not null) and if calculation results exist
    if (authState == null || _carbonResult == null) {
      debugPrint(
        "DEBUG: _submitResults - Authentication or calculation check failed.",
      );
      debugPrint(
        "DEBUG: _submitResults - authState is null: ${authState == null}",
      );
      debugPrint(
        "DEBUG: _submitResults - _carbonResult is null: ${_carbonResult == null}",
      );
      // Use _carbonResult instead of _footprint
      // Handle case where user is not signed in or calculation is missing
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User not authenticated or calculation missing.'),
          ),
        );
      }
      return; // Exit the function early
    }

    // Now you can safely access properties of the AuthState object
    final userId = authState.uid; // String?
    final userTotalFootprint = authState.totalCarbonFootprint; // double
    final userPcfPoints = authState.pcfPoints; // int

    if (userId == null) {
      debugPrint(
        "DEBUG: _submitResults - userId is null even though authState was not null!",
      );
      // This shouldn't happen if authState is not null, but good to check
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('User ID is missing.')));
      }
      return;
    }

    debugPrint(
      "DEBUG: _submitResults - All checks passed, preparing to submit.",
    );
    try {
      // Create a single-item list for the history record
      final singleItemForHistory = ReceiptItem(
        name: _carbonResult!.itemName, // Use name from _carbonResult
        price: _carbonResult!.priceIdr, // Use price from _carbonResult
        quantity: 1, // Single item scan, quantity is 1
        // category could be derived from _carbonResult.matchedSector if needed
      );

      final history = PCFHistory(
        id: '', // Firestore will generate ID
        userId: userId, // Use the userId obtained from AuthState
        // Use values from the single _carbonResult
        totalPcfKg: _carbonResult!.pcfKg, // Total is just the single item's PCF
        totalTreesNeeded:
            _treesNeeded, // Use the calculated value for single item
        totalDeforestationM2:
            _deforestationM2, // Use the calculated value for single item
        fearFactor:
            _fearFactor, // Use the calculated fear factor for single item
        items: [singleItemForHistory], // Wrap the single item in a list
        timestamp: null, // Use FieldValue.serverTimestamp directly
      );

      await FirebaseFirestore.instance
          .collection('pcf_histories')
          .add(history.toFirestore());

      // Update user's total footprint and points in Firestore and state
      // Add the single item's PCF to the user's total
      final newUserTotalFootprint = userTotalFootprint + _carbonResult!.pcfKg;
      // Add points based on the single item's PCF
      final newPcfPoints =
          userPcfPoints +
          (_carbonResult!.pcfKg * 10).round(); // Example point calculation
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'totalCarbonFootprint': newUserTotalFootprint,
        'pcfPoints': newPcfPoints,
      });

      // Update the state in the notifier
      ref
          .read(authStateProvider.notifier)
          .updateUserWithPCF(newUserTotalFootprint, newPcfPoints);

      if (mounted) {
        debugPrint(
          "DEBUG: _submitResults - Submission successful, navigating to home.",
        );
        context.go('/'); // Navigate back to home
      }
    } catch (e) {
      debugPrint("DEBUG: _submitResults - Error during submission: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error submitting: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    debugPrint(
      "DEBUG: ItemScannerPage build() called. _isLoading = $_isLoading",
    ); // Added print
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Item')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Image input buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _captureImage,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Take Photo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _pickImage,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Choose Image'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const LinearProgressIndicator()
              else if (_error != null)
                Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                )
              else ...[
                // Item Name Input (user can edit if AI was wrong)
                TextFormField(
                  initialValue: _itemName,
                  decoration: const InputDecoration(
                    labelText: 'Item Name',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _itemName = value;
                    });
                  },
                ),
                const SizedBox(height: 16),

                // Price Input (user must input this)
                TextFormField(
                  initialValue: _itemPrice > 0
                      ? _itemPrice.toStringAsFixed(0)
                      : '',
                  decoration: const InputDecoration(
                    labelText: 'Price (IDR)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    setState(() {
                      _itemPrice = double.tryParse(value) ?? 0.0;
                    });
                  },
                ),
                const SizedBox(height: 16),

                // Results Card (shows results after calculation)
                if (_carbonResult != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Name of the item: $_itemName',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Price of the item estimation: Rp ${_itemPrice.toStringAsFixed(0)}',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'PCF Carbon: ${_carbonResult!.pcfKg.toStringAsFixed(2)} kg CO₂e',
                          ),
                          const SizedBox(height: 4), // Smaller gap
                          // --- ADDED: Display the AI-classified sector ---
                          Text(
                            'Classified as: ${_carbonResult!.matchedSector}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.blueGrey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tree Compensation Estimation: ${_treesNeeded.toStringAsFixed(2)} trees',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Deforestation Estimation: ${_deforestationM2.toStringAsFixed(15)} m²',
                          ),
                          const SizedBox(height: 8),
                          Text('Fear Factor: $_fearFactor'),
                        ],
                      ),
                    ),
                  ),

                // Recalculate and Submit Buttons
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _calculateFootprint, // Calls _calculateFootprint
                        child: const Text('Recalculate'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submitResults, // Calls _submitResults
                        child: const Text('Submit'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
