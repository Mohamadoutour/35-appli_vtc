import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart'; // For date parsing
import 'package:vtc_geoloc_v0_0/core/models/financial_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart'; // For databaseService
import 'package:vtc_geoloc_v0_0/core/services/ocr_service.dart'; // For OcrService
import 'dart:developer' as developer;

// Provider for this screen's state (if needed, or manage state locally)
// For now, we'll manage state locally within the StatefulWidget.

class FinancialImportScreen extends ConsumerStatefulWidget {
  const FinancialImportScreen({super.key});

  @override
  ConsumerState<FinancialImportScreen> createState() =>
      _FinancialImportScreenState();
}

class _FinancialImportScreenState extends ConsumerState<FinancialImportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _timestampController = TextEditingController();
  final _advancePriceController = TextEditingController();
  final _durationMinutesController = TextEditingController();
  final _distanceKmController = TextEditingController();
  final _passengerPriceController = TextEditingController();
  final _netRevenueController = TextEditingController();
  final _uberCommissionController = TextEditingController();
  final _locationLogIdController =
      TextEditingController(); // Optional: to link to existing trip

  String? _imagePath;
  bool _isProcessing = false;

  @override
  void dispose() {
    _timestampController.dispose();
    _advancePriceController.dispose();
    _durationMinutesController.dispose();
    _distanceKmController.dispose();
    _passengerPriceController.dispose();
    _netRevenueController.dispose();
    _uberCommissionController.dispose();
    _locationLogIdController.dispose();
    super.dispose();
  }

  // Helper to clear all text controllers
  void _clearControllers() {
    _timestampController.clear();
    _advancePriceController.clear();
    _durationMinutesController.clear();
    _distanceKmController.clear();
    _passengerPriceController.clear();
    _netRevenueController.clear();
    _uberCommissionController.clear();
    _locationLogIdController.clear();
    setState(() {
      _imagePath = null;
      _isProcessing = false;
    });
  }

  // Function to pick image and perform OCR
  Future<void> _pickImageAndProcess(ImageSource source) async {
    setState(() {
      _isProcessing = true;
      _clearControllers(); // Clear previous data
    });

    try {
      final imagePicker = ImagePicker();
      final XFile? pickedFile = await imagePicker.pickImage(source: source);

      if (pickedFile != null) {
        setState(() {
          _imagePath = pickedFile.path;
        });
        developer.log('Image picked: ${pickedFile.path}');

        // Temporarily disable OCR functionality due to persistent environment parsing issues with regex strings.
        // final ocrService = ref.read(ocrServiceProvider);
        // final extractedData = await ocrService.extractFinancialDataFromImage(pickedFile.path);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'OCR temporairement désactivé. Veuillez saisir manuellement.'),
              backgroundColor: Colors.orange),
        );
        developer.log('OCR functionality temporarily disabled.');

        // if (extractedData != null) {
        //   _timestampController.text = extractedData['timestamp'] ?? '';
        //   _advancePriceController.text = extractedData['advancePrice']?.toString() ?? '';
        //   _durationMinutesController.text = extractedData['durationMinutes']?.toString() ?? '';
        //   _distanceKmController.text = extractedData['distanceKm']?.toString() ?? '';
        //   _passengerPriceController.text = extractedData['passengerPrice']?.toString() ?? '';
        //   _netRevenueController.text = extractedData['netRevenue']?.toString() ?? '';
        //   _uberCommissionController.text = extractedData['uberCommission']?.toString() ?? '';
        //
        //   ScaffoldMessenger.of(context).showSnackBar(
        //     const SnackBar(content: Text('Données extraites avec succès !'), backgroundColor: Colors.green),
        //   );
        // } else {
        //   ScaffoldMessenger.of(context).showSnackBar(
        //     const SnackBar(content: Text('Aucune donnée financière essentielle extraite.'), backgroundColor: Colors.orange),
        //   );
        // }
      } else {
        developer.log('Image picking cancelled.');
      }
    } catch (e) {
      developer.log('Error picking image: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('Erreur lors de la sélection d\'image: ${e.toString()}'),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  // Function to save financial log
  Future<void> _saveFinancialLog() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      // Parse data from controllers
      final DateTime? timestamp = _timestampController.text.isNotEmpty
          ? DateFormat('d MMMM yyyy - HH:mm', 'fr_FR')
              .parse(_timestampController.text)
          : null;
      final double? advancePrice =
          double.tryParse(_advancePriceController.text);
      final double? durationMinutes =
          double.tryParse(_durationMinutesController.text);
      final double? distanceKm = double.tryParse(_distanceKmController.text);
      final double? passengerPrice =
          double.tryParse(_passengerPriceController.text);
      final double? netRevenue = double.tryParse(_netRevenueController.text);
      final double? uberCommission =
          double.tryParse(_uberCommissionController.text);
      final int? locationLogId = int.tryParse(_locationLogIdController.text);

      // Basic validation for required fields
      if (timestamp == null || netRevenue == null || uberCommission == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Veuillez remplir les champs obligatoires (Date, Revenu Net, Commission).'),
              backgroundColor: Colors.red),
        );
        setState(() {
          _isProcessing = false;
        });
        return;
      }

      final financialLog = FinancialLog(
        timestamp: timestamp,
        advancePrice: advancePrice ?? 0.0, // Default to 0.0 if not parsed
        durationMinutes: durationMinutes ?? 0.0,
        distanceKm: distanceKm ?? 0.0,
        passengerPrice: passengerPrice ?? 0.0,
        netRevenue: netRevenue,
        uberCommission: uberCommission,
        locationLogId: locationLogId,
        receiptPhotoPath: _imagePath,
      );

      final dbService = ref.read(databaseServiceProvider);
      await dbService.insertFinancialLog(financialLog);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enregistrement financier sauvegardé !'),
            backgroundColor: Colors.green),
      );
      _clearControllers(); // Clear form after successful save
    } catch (e) {
      developer.log('Error saving financial log: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erreur lors de la sauvegarde: ${e.toString()}'),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Importer & Analyser les Revenus'),
        actions: [
          IconButton(
            icon: const Icon(Icons.clear_all),
            tooltip: 'Effacer le formulaire',
            onPressed: _clearControllers,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Picker Buttons
              FittedBox(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Prendre Photo'),
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImageAndProcess(ImageSource.camera),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Choisir depuis Galerie'),
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImageAndProcess(ImageSource.gallery),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Display picked image
              if (_imagePath != null) ...[
                Image.file(
                  File(_imagePath!),
                  height: 200,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('Impossible de charger l\'image.'),
                ),
                const SizedBox(height: 20),
              ],

              // Extracted Data Fields
              TextFormField(
                controller: _timestampController,
                decoration: const InputDecoration(
                    labelText: 'Date & Heure (ex: 2 juin 2025 - 19:50)'),
                validator: (value) =>
                    value == null || value.isEmpty ? 'Champ obligatoire' : null,
              ),
              _buildNumberField(
                  _advancePriceController, 'Prix affiché à l\'avance (€)',
                  isRequired: true),
              _buildNumberField(_durationMinutesController, 'Durée (minutes)'),
              _buildNumberField(_distanceKmController, 'Distance (km)'),
              _buildNumberField(_passengerPriceController, 'Prix Passager (€)'),
              _buildNumberField(
                  _netRevenueController, 'Revenu Net Chauffeur (€)',
                  isRequired: true),
              _buildNumberField(
                  _uberCommissionController, 'Commission Uber (€)',
                  isRequired: true),
              _buildNumberField(
                  _locationLogIdController, 'ID Course (optionnel)',
                  isInteger: true),

              const SizedBox(height: 30),

              ElevatedButton.icon(
                icon: _isProcessing
                    ? const CircularProgressIndicator()
                    : const Icon(Icons.save),
                label: const Text('Sauvegarder Données Financières'),
                onPressed: _isProcessing ? null : _saveFinancialLog,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper for number input fields
  Widget _buildNumberField(TextEditingController controller, String labelText,
      {bool isRequired = false, bool isInteger = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        keyboardType: isInteger
            ? TextInputType.number
            : TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: labelText,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (isRequired && (value == null || value.isEmpty)) {
            return 'Champ obligatoire';
          }
          if (value != null && value.isNotEmpty) {
            if (isInteger) {
              if (int.tryParse(value) == null)
                return 'Doit être un nombre entier.';
            } else {
              if (double.tryParse(value) == null)
                return 'Doit être un nombre valide.';
            }
            if (double.parse(value) < 0) return 'Ne peut pas être négatif.';
          }
          return null;
        },
      ),
    );
  }
}
