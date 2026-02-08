// lib/features/scanner/presentation/widgets/result_preview.dart
import 'package:flutter/material.dart';
import '../../domain/entities/product_prediction.dart';
import '../../domain/entities/emission_estimate.dart';

/// Safe result preview widget — defensive layout to avoid RenderFlex errors.
/// It never uses Expanded inside an unbounded parent and limits ListView/Image heights.
class ResultPreview extends StatelessWidget {
  final ProductPrediction prediction;
  final EmissionEstimate? estimate;

  const ResultPreview({
    super.key,
    required this.prediction,
    required this.estimate,
  });

  @override
  Widget build(BuildContext context) {
    // helper to format grams
    String kgToGrams(double kg) => '${(kg * 1000).round()} g';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // title + confidence
        Text(
          prediction.label ?? 'Unknown product',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Confidence: ${(prediction.confidence * 100).toStringAsFixed(0)}%',
        ),
        const SizedBox(height: 12),

        // optional product image: if your model returns an image URL in extras, show it but bounded
        if (prediction.extras != null &&
            prediction.extras!['image_url'] != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Image.network(
                prediction.extras!['image_url'] as String,
                fit: BoxFit.cover,
                width: double.infinity,
                height: 200,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),

        // Materials list — bounded height so it won't expand infinitely
        const Text(
          'Materials detected:',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 160),
          child: prediction.materials.isEmpty
              ? const Text('No materials detected.')
              : ListView.builder(
                  shrinkWrap: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: prediction.materials.length,
                  itemBuilder: (context, i) {
                    final m = prediction.materials[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${m.material} — ${m.massGrams.toStringAsFixed(1)} g',
                      ),
                      subtitle: Text(
                        'fraction ${(m.fraction * 100).toStringAsFixed(0)}%',
                      ),
                    );
                  },
                ),
        ),

        const SizedBox(height: 12),
        const Divider(),

        // Emission summary
        Text(
          'Estimated Emissions',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (estimate == null)
          const Text('No estimate available.')
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total: ${estimate!.totalKgCO2e.toStringAsFixed(3)} kg CO₂e (${kgToGrams(estimate!.totalKgCO2e)})',
              ),
              const SizedBox(height: 8),
              // Breakdown — use a Column of rows (safe)
              ...estimate!.breakdownKg.entries.map((e) {
                final kg = e.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: Text(e.key)),
                      Text('${(kg * 1000).round()} g'),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 12),

              // Compensation & Impact — shown in small cards
              _infoRow(
                'Trees required',
                estimate!.treesRequired.toStringAsFixed(3),
              ),
              _infoRow(
                'Compensation (Rp)',
                estimate!.compensationIDR.toString(),
              ),
              _infoRow(
                'Deforestation (m²)',
                estimate!.deforestationM2.toStringAsFixed(8),
              ),
              _infoRow(
                'Deforestation % (baseline 1 km²)',
                estimate!.deforestationPercent.toStringAsFixed(6),
              ),
              const SizedBox(height: 8),

              // Carbon credit score bar (bounded)
              Text(
                'Carbon Credit Score',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (estimate!.carbonCreditScore.clamp(0, 100)) / 100.0,
                  minHeight: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text('${estimate!.carbonCreditScore} / 100'),
            ],
          ),
      ],
    );
  }

  Widget _infoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
