// lib/features/scanner/presentation/pages/manual_input_page.dart (Corrected)
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:gryn/features/scanner/domain/entities/receipt_item.dart';

import 'package:gryn/core/services/carbon_calculator.dart';
import 'package:gryn/features/auth/presentation/providers/auth_provider.dart';
import 'package:gryn/features/auth/data/models/pcf_history.dart';

class ManualInputPage extends ConsumerStatefulWidget {
  const ManualInputPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ManualInputPageState();
}

class _ManualInputPageState extends ConsumerState<ManualInputPage> {
  String _itemName = '';
  double _itemPrice = 0.0;
  CarbonResult? _carbonResult;
  double _treesNeeded = 0.0;
  double _deforestationM2 = 0.0;
  String _fearFactor = '';
  bool _isLoading = false;
  String? _error;

  Future<void> _calculateFootprint() async {
    if (_itemName.isEmpty || _itemPrice <= 0) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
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
    // Check if the user is actually signed in (authState is not null) and if calculation results exist
    if (authState == null || _carbonResult == null) {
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
      // This shouldn't happen if authState is not null, but good to check
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('User ID is missing.')));
      }
      return;
    }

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
        timestamp:
            null, // Pass null, toFirestore() will handle server timestamp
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
      appBar: AppBar(title: const Text('Manual Input')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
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
                ),

              // Item Name Input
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

              // Price Input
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

              // Results Card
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
    );
  }
}
