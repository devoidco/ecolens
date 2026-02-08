// lib/features/scanner/presentation/providers/providers.dart (Updated)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/groq_vision_datasource.dart';
import '../../data/repositories/ai_repository_impl.dart';
import '../../domain/repositories/ai_repository.dart';
import '../notifiers/scanner_notifier.dart'; // Keep existing

import '../notifiers/receipt_scanner_notifier.dart'; // NEW
import '../../domain/entities/multi_item_carbon_footprint.dart'; // NEW

// Keep existing providers
final groqDatasourceProvider = Provider((ref) => GroqVisionDatasource());

final aiRepositoryProvider = Provider<AIRepository>(
  (ref) => AIRepositoryImpl(ref.read(groqDatasourceProvider)),
);

final scannerNotifierProvider =
    AsyncNotifierProvider<ScannerNotifier, ScannerState>(ScannerNotifier.new);

// NEW PROVIDER FOR RECEIPT SCANNER FLOW - Uses standard AsyncNotifierProvider
final receiptScannerNotifierProvider =
    AsyncNotifierProvider<ReceiptScannerNotifier, MultiItemCarbonFootprint>(
      ReceiptScannerNotifier.new,
    );
