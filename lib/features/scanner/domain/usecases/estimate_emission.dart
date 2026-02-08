// lib/features/scanner/domain/usecases/estimate_emission.dart
import '../entities/product_prediction.dart';
import '../entities/emission_estimate.dart';
import '../repositories/ai_repository.dart';

class EstimateEmissionUsecase {
  final AIRepository repository;
  EstimateEmissionUsecase(this.repository);

  Future<EmissionEstimate> call(ProductPrediction p) =>
      repository.estimateEmissions(p);
}
