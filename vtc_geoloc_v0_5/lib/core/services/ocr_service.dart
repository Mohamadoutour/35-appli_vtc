import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'dart:developer' as developer;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Service responsible for extracting text (specifically mileage) from images using ML Kit.
class OcrService {
  final TextRecognizer _textRecognizer;

  OcrService()
      // Initialize with the Latin script model. Consider adding other scripts if needed.
      : _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  /// Processes an image file at the given path and attempts to extract mileage.
  ///
  /// Returns a string containing the most likely mileage number found,
  /// or null if no suitable number is identified.
  Future<String?> extractMileageFromImage(String imagePath) async {
    developer.log('Starting OCR process for image: $imagePath');
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      String? bestCandidate;
      double highestConfidence =
          0.8; // Initial confidence threshold (adjust as needed)

      developer.log('OCR found ${recognizedText.blocks.length} text blocks.');

      // Iterate through blocks and lines to find potential mileage numbers
      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          // Attempt to clean and parse the line text
          String cleanedText = line.text
              .replaceAll(RegExp(r'[^\d.,]'), ''); // Keep digits, dots, commas
          // Handle potential comma decimal separators
          cleanedText = cleanedText.replaceAll(',', '.');

          // Try to find numbers, potentially with decimals
          final RegExp numberRegExp = RegExp(r'\d+(\.\d+)?');
          final matches = numberRegExp.allMatches(cleanedText);

          for (Match match in matches) {
            final String potentialMileage = match.group(0)!;
            // Simple validation: check if it looks like a plausible mileage number
            // (e.g., not excessively long, maybe within a certain range if known)
            // This is a basic heuristic and might need refinement.
            if (potentialMileage.length >= 3 && potentialMileage.length <= 10) {
              // Example length check
              // Use confidence if available (often per element/symbol, not line/block)
              // For simplicity, we'll just take the first plausible number found.
              // A more robust solution might compare candidates or use element confidence.
              developer.log(
                  'Potential mileage found: $potentialMileage in line: "${line.text}"');
              // For now, return the first plausible candidate.
              // TODO: Improve candidate selection (e.g., based on context, size, confidence)
              bestCandidate = potentialMileage;
              // Optionally break early or continue searching for a "better" candidate
              // based on more sophisticated heuristics.
              await _textRecognizer
                  .close(); // Close recognizer after finding candidate
              return bestCandidate;
            }
          }
        }
      }
      developer.log('No suitable mileage candidate found in the image.');
      await _textRecognizer.close(); // Close recognizer if no candidate found
      return null; // Return null if no suitable number found
    } catch (e) {
      developer.log('Error during OCR processing: $e');
      await _textRecognizer.close(); // Ensure recognizer is closed on error
      return null; // Return null on error
    }
  }

  /// Closes the text recognizer to release resources.
  /// Should be called when the service is no longer needed, though ML Kit might handle some internally.
  Future<void> dispose() async {
    await _textRecognizer.close();
    developer.log('TextRecognizer disposed.');
  }
}

// Provider for the OcrService
final ocrServiceProvider = Provider<OcrService>((ref) {
  final ocrService = OcrService();
  // Optional: Handle disposal if needed, though Riverpod might manage it.
  // ref.onDispose(() => ocrService.dispose());
  return ocrService;
});
