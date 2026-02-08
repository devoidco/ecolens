// lib/features/scanner/presentation/notifiers/scanner_notifier.dart
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../../domain/entities/product_prediction.dart';
import '../../domain/entities/emission_estimate.dart';

class ScannerState {
  final bool loading;
  final ProductPrediction? prediction;
  final EmissionEstimate? estimate;
  final String? error;

  ScannerState({
    this.loading = false,
    this.prediction,
    this.estimate,
    this.error,
  });
}

class ScannerNotifier extends AsyncNotifier<ScannerState> {
  @override
  Future<ScannerState> build() async {
    return ScannerState();
  }

  Future<void> analyzeImage(Uint8List imageBytes) async {
    state = const AsyncLoading();

    try {
      final repo = ref.read(aiRepositoryProvider);

      final prediction = await repo.predictFromImage(imageBytes);
      final estimate = await repo.estimateEmissions(prediction);

      state = AsyncData(
        ScannerState(
          loading: false,
          prediction: prediction,
          estimate: estimate,
        ),
      );
    } catch (e) {
      state = AsyncData(ScannerState(loading: false, error: e.toString()));
    }
  }

  void reset() {
    state = AsyncData(ScannerState());
  }
}
