// lib/features/scanner/presentation/notifiers/receipt_scanner_notifier.dart
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart'; // Assuming providers.dart holds your repository provider
import '../../domain/entities/receipt_item.dart';
import '../../domain/entities/multi_item_carbon_footprint.dart';

// AsyncNotifier manages AsyncValue<MultiItemCarbonFootprint>
// The parameters (image or items) are passed via methods, not the build method.
class ReceiptScannerNotifier extends AsyncNotifier<MultiItemCarbonFootprint> {
  @override
  Future<MultiItemCarbonFootprint> build() async {
    // This method is called when the provider is first listened to.
    // For initial state, we can return an empty result or let methods trigger the work.
    // Returning an empty footprint as initial state.
    return MultiItemCarbonFootprint(
      itemResults: [],
      totalPcfKg: 0.0,
      totalTreesNeeded: 0.0,
      totalDeforestationM2: 0.0,
    );
  }

  Future<void> analyzeReceiptImage(Uint8List imageBytes) async {
    // Set loading state
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(aiRepositoryProvider);

      // Step 1: OCR to extract items
      final items = await repository.extractItemsFromReceiptImage(imageBytes);

      // Step 2: Calculate footprint for extracted items
      final footprint = await repository.calculateMultiItemFootprint(items);

      // Set successful data
      state = AsyncValue.data(footprint);
    } catch (e, stack) {
      // Set error state
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> calculateFootprintManually(List<ReceiptItem> items) async {
    // Set loading state
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(aiRepositoryProvider);
      final footprint = await repository.calculateMultiItemFootprint(items);

      // Set successful data
      state = AsyncValue.data(footprint);
    } catch (e, stack) {
      // Set error state
      state = AsyncValue.error(e, stack);
    }
  }

  void reset() {
    // Reset to initial state (empty footprint)
    state = AsyncValue.data(
      MultiItemCarbonFootprint(
        itemResults: [],
        totalPcfKg: 0.0,
        totalTreesNeeded: 0.0,
        totalDeforestationM2: 0.0,
      ),
    );
  }
}
