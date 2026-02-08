// lib/features/scanner/presentation/pages/scanner_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/providers.dart';
import '../widgets/result_preview.dart';

class ScannerPage extends ConsumerStatefulWidget {
  const ScannerPage({super.key});

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage> {
  final MobileScannerController cameraController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false; // ✅ HARD LOCK

  Future<void> _captureFromCamera() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      cameraController.stop(); // ✅ STOP CAMERA FEED

      final file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 50,
        maxWidth: 1024,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      await ref.read(scannerNotifierProvider.notifier).analyzeImage(bytes);
    } finally {
      cameraController.start(); // ✅ RESTART CAMERA SAFELY
      _isProcessing = false;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      cameraController.stop(); // ✅ PREVENT GPU + DECODER CLASH

      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
        maxWidth: 1024,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      await ref.read(scannerNotifierProvider.notifier).analyzeImage(bytes);
    } finally {
      cameraController.start();
      _isProcessing = false;
    }
  }

  @override
  void dispose() {
    cameraController.dispose(); // ✅ NATIVE RELEASE
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(scannerNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('AI Vision Carbon Scanner')),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 320,
              child: Stack(
                children: [
                  MobileScanner(
                    controller: cameraController,
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Column(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.camera_alt),
                          onPressed: _isProcessing ? null : _captureFromCamera,
                        ),
                        IconButton(
                          icon: const Icon(Icons.photo),
                          onPressed: _isProcessing ? null : _pickFromGallery,
                        ),
                        IconButton(
                          icon: const Icon(Icons.flip_camera_ios),
                          onPressed: _isProcessing
                              ? null
                              : () => cameraController.switchCamera(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: stateAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (state) {
                  if (state.prediction == null) {
                    return const Center(
                      child: Text(
                        'Take or pick a product image for AI analysis',
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: ResultPreview(
                      prediction: state.prediction!,
                      estimate: state.estimate,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
