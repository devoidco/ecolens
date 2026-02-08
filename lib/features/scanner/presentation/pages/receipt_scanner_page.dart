// lib/features/scanner/presentation/pages/receipt_scanner_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'dart:typed_data';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';

import 'package:gryn/features/scanner/domain/entities/receipt_item.dart';
import 'package:gryn/features/scanner/domain/entities/multi_item_carbon_footprint.dart';

import 'package:gryn/core/constants/api_constants.dart';
import 'package:gryn/core/services/carbon_calculator.dart';
import 'package:gryn/features/auth/presentation/providers/auth_provider.dart';
import 'package:gryn/features/auth/data/models/pcf_history.dart';

class ReceiptScannerPage extends ConsumerStatefulWidget {
  const ReceiptScannerPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ReceiptScannerPageState();
}

class _ReceiptScannerPageState extends ConsumerState<ReceiptScannerPage> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  List<ReceiptItem> _items = [];
  MultiItemCarbonFootprint? _footprint;
  String _fearFactor = ''; // Add state to hold the fear factor string
  // ignore: unused_field
  String _ocrResult = '';
  bool _isLoading = false;
  String? _error;

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      _imageBytes = await file.readAsBytes();
      _performOCR();
    }
  }

  Future<void> _captureImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.camera);
    if (file != null) {
      _imageBytes = await file.readAsBytes();
      _performOCR();
    }
  }

  // gemini version
  Future<void> _performOCR() async {
    if (_imageBytes == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
      _items.clear();
      _footprint = null;
      _fearFactor = '';
      _ocrResult = '';
    });

    try {
      final base64Image = base64Encode(_imageBytes!);

      // Gunakan v1beta
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$geminiApiKey',
      );

      final Map<String, dynamic> requestBody = {
        "system_instruction": {
          "parts": [
            {
              "text": '''
  You are an OCR assistant for retail receipts. 
  Analyze the image and return a JSON list of items.
  Each item should have 'name', 'quantity' (integer), and 'price' (number) fields.
  Strictly output ONLY valid JSON.
  Example:
  [
    {"name": "Aqua 1.5L", "quantity": 2, "price": 11000},
    {"name": "Silver Queen", "quantity": 1, "price": 18500}
  ]
  ''',
            },
          ],
        },
        "contents": [
          {
            "parts": [
              {"text": "Extract items from this receipt image."},
              {
                "inline_data": {"mime_type": "image/jpeg", "data": base64Image},
              },
            ],
          },
        ],
        // --- TAMBAHAN PENTING: MATIKAN SAFETY FILTER ---
        "safetySettings": [
          {"category": "HARM_CATEGORY_HARASSMENT", "threshold": "BLOCK_NONE"},
          {"category": "HARM_CATEGORY_HATE_SPEECH", "threshold": "BLOCK_NONE"},
          {
            "category": "HARM_CATEGORY_SEXUALLY_EXPLICIT",
            "threshold": "BLOCK_NONE",
          },
          {
            "category": "HARM_CATEGORY_DANGEROUS_CONTENT",
            "threshold": "BLOCK_NONE",
          },
        ],
        // -----------------------------------------------
        "generationConfig": {
          "temperature": 0.1,
          "maxOutputTokens": 2000,
          "responseMimeType": "application/json",
        },
      };

      debugPrint("DEBUG: Sending OCR Request to Gemini...");

      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestBody),
          )
          .timeout(const Duration(seconds: 30));

      debugPrint("DEBUG: Status Code: ${response.statusCode}");
      // debugPrint("DEBUG: Full Body: ${response.body}"); // Uncomment kalau mau liat mentahannya

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // --- PARSING YANG LEBIH AMAN (SAFE NAVIGATION) ---
        // Cek apakah candidates ada
        if (decoded['candidates'] == null ||
            (decoded['candidates'] as List).isEmpty) {
          throw Exception(
            "Gemini tidak mengembalikan kandidat jawaban. Cek PromptFeedback: ${decoded['promptFeedback']}",
          );
        }

        final firstCandidate = decoded['candidates'][0];

        // Cek apakah content ada (kalau kena Safety, content bakal null)
        if (firstCandidate['content'] == null) {
          throw Exception(
            "Konten diblokir oleh Gemini. Finish Reason: ${firstCandidate['finishReason']}",
          );
        }

        // Ambil text
        String content = firstCandidate['content']['parts'][0]['text'];
        // --------------------------------------------------

        // Bersihkan string JSON (jaga-jaga)
        content = content
            .trim()
            .replaceAll('```json', '')
            .replaceAll('```', '');

        debugPrint("DEBUG: Clean JSON: $content");

        final List<dynamic> itemsJson = jsonDecode(content);

        setState(() {
          _items = itemsJson.map((json) {
            return ReceiptItem(
              name: json['name']?.toString() ?? 'Unknown Item',
              quantity: (json['quantity'] as num?)?.toInt() ?? 1,
              price: (json['price'] as num?)?.toDouble() ?? 0.0,
            );
          }).toList();
          _ocrResult = content;
        });

        // Panggil calculate footprint
        _calculateFootprint(); // Pastikan method ini ada di class Anda
      } else {
        throw Exception(
          'Gemini API Error: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint("ERROR OCR: $e");
      setState(() {
        _error = "Gagal memproses gambar: $e";
        _isLoading = false;
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _calculateFootprint() async {
    if (_items.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // NOTE: This method is now async and needs to be awaited
      final footprint = await CarbonCalculator.calculateMulti(
        _items,
      ); // <-- AWAIT HERE
      final trees = await CarbonCalculator.estimateTreeCompensationGemini(
        footprint.totalPcfKg,
      );
      final deforestation = await CarbonCalculator.estimateDeforestationGemini(
        footprint.totalPcfKg,
      );
      // Calculate the fear factor here
      final fearFactor = await CarbonCalculator.generateFearFactorGemini(
        footprint.totalPcfKg,
        deforestation,
      );

      // Update footprint with GROQ-calculated values
      // Note: MultiItemCarbonFootprint doesn't currently hold the fear factor
      // You might want to add it to the class or store it separately.
      // For now, we'll store it in the widget state.
      _footprint = MultiItemCarbonFootprint(
        itemResults: footprint.itemResults,
        totalPcfKg: footprint.totalPcfKg,
        totalTreesNeeded: trees,
        totalDeforestationM2: deforestation,
      );
      // Store the fear factor in the widget state
      setState(() {
        _fearFactor = fearFactor;
      });

      // Update the fear factor - this might require a new field or storing it separately
      // For now, we'll just calculate it and could display it.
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
    // Check if the user is actually signed in (authState is not null) and if footprint is calculated
    if (authState == null || _footprint == null) {
      // Handle case where user is not signed in or footprint is missing
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User not authenticated or data missing.'),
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
      // This shouldn't happen if authState is not null, but good to check
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('User ID is missing.')));
      }
      return;
    }

    try {
      // --- CORRECTED: Pass null for timestamp when creating new record ---
      final history = PCFHistory(
        id: '', // Firestore will generate ID when adding
        userId: userId, // Use the userId obtained from AuthState
        totalPcfKg: _footprint!.totalPcfKg,
        totalTreesNeeded: _footprint!.totalTreesNeeded,
        totalDeforestationM2: _footprint!.totalDeforestationM2,
        fearFactor:
            _fearFactor, // Use the pre-calculated fear factor stored in state
        items: _items,
        timestamp: null, // Pass null, toFirestore will handle server timestamp
      );

      await FirebaseFirestore.instance
          .collection('pcf_histories')
          .add(
            history.toFirestore(),
          ); // toFirestore() will use FieldValue.serverTimestamp()

      // Update user's total footprint and points in Firestore and state
      final newUserTotalFootprint = userTotalFootprint + _footprint!.totalPcfKg;
      final newPcfPoints =
          userPcfPoints +
          (_footprint!.totalPcfKg * 10).round(); // Example point calculation
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'totalCarbonFootprint': newUserTotalFootprint,
        'pcfPoints': newPcfPoints,
      });

      // Update the state in the notifier
      ref
          .read(authStateProvider.notifier)
          .updateUserWithPCF(newUserTotalFootprint, newPcfPoints);

      if (mounted) {
        context.go('/'); // Navigate back to home
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error submitting: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Receipt')),
      body: Padding(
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
            else if (_items.isNotEmpty)
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Results Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Item List Table Header
                              // --- ADDED: Added a column header for Sector ---
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Item',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Qty',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Price',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1, // Adjusted flex for better balance
                                    child: Text(
                                      'PCF',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1, // Added flex for new sector column
                                    child: Text(
                                      'Sector',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(),

                              // Item List Table Rows
                              ..._items.asMap().entries.map((entry) {
                                final index = entry.key;
                                final item = entry.value;
                                final result = _footprint?.itemResults[index];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4.0,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: TextFormField(
                                          initialValue: item.name,
                                          decoration: const InputDecoration(
                                            hintText: 'Item Name',
                                            border: OutlineInputBorder(),
                                          ),
                                          onChanged: (value) {
                                            setState(() {
                                              _items[index].name = value;
                                            });
                                          },
                                        ),
                                      ),
                                      Expanded(
                                        child: TextFormField(
                                          initialValue: item.quantity
                                              .toString(),
                                          decoration: const InputDecoration(
                                            hintText: 'Qty',
                                            border: OutlineInputBorder(),
                                          ),
                                          keyboardType: TextInputType.number,
                                          onChanged: (value) {
                                            setState(() {
                                              _items[index].quantity =
                                                  int.tryParse(value) ?? 1;
                                            });
                                          },
                                        ),
                                      ),
                                      Expanded(
                                        child: TextFormField(
                                          initialValue: item.price
                                              .toStringAsFixed(0),
                                          decoration: const InputDecoration(
                                            hintText: 'Price',
                                            border: OutlineInputBorder(),
                                          ),
                                          keyboardType: TextInputType.number,
                                          onChanged: (value) {
                                            setState(() {
                                              _items[index].price =
                                                  double.tryParse(value) ?? 0.0;
                                            });
                                          },
                                        ),
                                      ),
                                      Expanded(
                                        flex: 1, // Adjusted flex
                                        child: result != null
                                            ? Text(
                                                '${result.pcfKg.toStringAsFixed(2)} kg',
                                              )
                                            : const Text('Calculating...'),
                                      ),
                                      // --- ADDED: New column to display the matched sector ---
                                      Expanded(
                                        flex: 1, // Flex for the new column
                                        child: result != null
                                            ? Text(
                                                result.matchedSector,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontStyle: FontStyle.italic,
                                                  color: Colors.blueGrey,
                                                ),
                                              )
                                            : const Text(
                                                '...', // Placeholder while calculating
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                      ),
                                    ],
                                  ),
                                );
                              }),

                              const SizedBox(height: 16),
                              // Totals
                              if (_footprint != null) ...[
                                const Divider(),
                                Text(
                                  'Total PCF: ${_footprint!.totalPcfKg.toStringAsFixed(2)} kg CO₂e',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Tree Compensation Estimation: ${_footprint!.totalTreesNeeded.toStringAsFixed(2)} trees',
                                ),
                                Text(
                                  'Deforestation Estimation: ${_footprint!.totalDeforestationM2.toStringAsFixed(15)} m²',
                                ),
                                // --- CORRECTED: Display the stored fear factor string ---
                                Text('Fear Factor: $_fearFactor'),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // Recalculate and Submit Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _calculateFootprint,
                              child: const Text('Recalculate'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _submitResults,
                              child: const Text('Submit'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
