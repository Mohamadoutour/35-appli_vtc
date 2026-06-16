import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'package:vtc_geoloc_v0_0/features/history/presentation/screens/history_screen.dart'; // Import HistoryScreen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'package:image_picker/image_picker.dart'; // Import image_picker
import 'package:vtc_geoloc_v0_0/core/services/ocr_service.dart'; // Import OcrService provider
import 'package:vtc_geoloc_v0_0/features/history/presentation/screens/history_screen.dart'; // Import HistoryScreen
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/providers/tracking_provider.dart';
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/state/tracking_state.dart';
import 'dart:developer' as developer; // For logging

// Enum can be kept here or moved to the state file
enum DriverState { horsService, enServiceRecherche, enCourse }

// Change to ConsumerStatefulWidget to manage TextEditingController
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  // Controller for the mileage input dialog
  final _mileageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Fetch initial location when the widget is first built
    // Use WidgetsBinding to ensure context is available if needed,
    // or call directly if provider handles initialization safely.
    // We'll trigger it from the provider now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(trackingProvider.notifier).fetchInitialLocation();
    });
  }

  @override
  void dispose() {
    _mileageController.dispose(); // Dispose the controller
    super.dispose();
  }

  // --- Mileage Dialog ---
  // Modified onSave to accept double? and added parameters for OCR/Photo
  Future<void> _showMileageDialog(
      String title, Function(double?, String?) onSave) async {
    _mileageController.clear(); // Clear previous input
    String? capturedPhotoPath; // Variable to hold photo path

    // Use ConsumerStatefulWidget's context and ref
    final ocrService = ref.read(ocrServiceProvider); // Get OCR service

    return showDialog<void>(
      context: context, // Use widget's context
      barrierDismissible: false, // User must tap button!
      builder: (BuildContext dialogContext) {
        // Use different context name
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            // Use StatefulBuilder to update dialog UI after OCR/photo
            child: StatefulBuilder(builder: (dialogContext, setDialogState) {
              return ListBody(
                children: <Widget>[
                  const Text(
                      'Entrer le kilométrage ou prendre une photo du compteur :'),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _mileageController, // Use the controller
                          keyboardType: TextInputType.numberWithOptions(
                              decimal: true), // Allow decimals
                          decoration: const InputDecoration(
                              hintText: "Ex: 123456.7 (Optionnel)"),
                          // autofocus: true, // Maybe remove autofocus if photo is primary option
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.camera_alt),
                        tooltip: 'Prendre photo compteur',
                        onPressed: () async {
                          // TODO: Implement image picking and OCR
                          try {
                            final imagePicker = ImagePicker();
                            final XFile? photo = await imagePicker.pickImage(
                                source: ImageSource.camera);
                            if (photo != null) {
                              setDialogState(() {
                                capturedPhotoPath = photo.path;
                              });
                              developer.log('Photo prise: ${photo.path}');
                              // Attempt OCR
                              final extractedMileage = await ocrService
                                  .extractMileageFromImage(photo.path);
                              if (extractedMileage != null) {
                                setDialogState(() {
                                  _mileageController.text = extractedMileage;
                                  developer
                                      .log('OCR a extrait: $extractedMileage');
                                });
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(
                                  content: Text('Kilométrage extrait !'),
                                  backgroundColor: Colors.green,
                                ));
                              } else {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(
                                  content: Text(
                                      'Photo enregistrée, kilométrage non extrait.'),
                                  backgroundColor: Colors.orange,
                                ));
                              }
                            }
                          } catch (e) {
                            developer.log("Erreur prise photo/OCR: $e");
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text("Erreur photo/OCR: $e"),
                              backgroundColor: Colors.red,
                            ));
                          }
                        },
                      ),
                    ],
                  ),
                  // Optionally display thumbnail if photo was taken
                  if (capturedPhotoPath != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'Photo: ${capturedPhotoPath!.split('/').last}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                ],
              );
            }),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Annuler'),
              onPressed: () {
                Navigator.of(dialogContext).pop(); // Use dialogContext
              },
            ),
            TextButton(
              child: const Text('Enregistrer'),
              onPressed: () {
                // Mileage is now optional, parse it but allow null
                final mileage = _mileageController.text.isNotEmpty
                    ? double.tryParse(_mileageController.text)
                    : null;

                // Validate only if text is not empty and parsing failed
                if (_mileageController.text.isNotEmpty && mileage == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Kilométrage invalide si renseigné.'),
                    backgroundColor: Colors.orange,
                  ));
                  return; // Keep dialog open
                }
                if (mileage != null && mileage < 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Le kilométrage ne peut pas être négatif.'),
                    backgroundColor: Colors.orange,
                  ));
                  return; // Keep dialog open
                }

                // Call the updated onSave callback with nullable mileage and photo path
                onSave(mileage, capturedPhotoPath);
                Navigator.of(dialogContext).pop(); // Close dialog
              },
            ),
          ],
        );
      },
    );
  }

  // --- Build Method ---
  @override
  Widget build(BuildContext context) {
    // Watch the tracking provider state
    final trackingState = ref.watch(trackingProvider);
    // Get the notifier to call methods
    final trackingNotifier = ref.read(trackingProvider.notifier);

    // Show snackbar for action errors
    ref.listen<TrackingState>(trackingProvider, (previous, next) {
      if (next.actionError != null &&
          next.actionError != previous?.actionError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(next.actionError!), backgroundColor: Colors.red),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('VTC Activity Tracker'),
        actions: [
          // Add refresh button to AppBar
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser la localisation',
            // Disable while loading location or processing an action
            onPressed: (trackingState.isLoadingLocation ||
                    trackingState.isProcessingAction)
                ? null
                : trackingNotifier.refreshLocation,
          ),
          // Add History Button
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Voir l\'historique',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => HistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. State Indicator - Reads from trackingState
            _buildStateIndicator(trackingState.driverState),
            const SizedBox(height: 20),

            // 2. Location Display - Reads from trackingState
            _buildLocationDisplay(trackingState),
            const SizedBox(height: 20),

            // 3. Secondary Info - Reads from trackingState
            if (trackingState.driverState != DriverState.horsService)
              _buildSecondaryInfo(trackingState),
            const Spacer(), // Pushes buttons to the bottom

            // 4. Main Action Buttons - Reads state and calls notifier methods
            _buildMainActionButtons(trackingState, trackingNotifier),
            const SizedBox(height: 20), // Spacing at the bottom
          ],
        ),
      ),
    );
  }

  // --- Helper Widgets (Now take state/notifier as parameters) ---

  Widget _buildStateIndicator(DriverState currentState) {
    String text;
    Color color;
    // Use the state passed from the build method
    switch (currentState) {
      case DriverState.horsService:
        text = 'HORS SERVICE';
        color = Colors.red;
        break;
      case DriverState.enServiceRecherche:
        text = 'EN SERVICE - Recherche Client';
        color = Colors.orange;
        break;
      case DriverState.enCourse:
        text = 'EN COURSE';
        color = Colors.green;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
            fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }

  Widget _buildLocationDisplay(TrackingState trackingState) {
    Widget content;
    IconData icon = Icons.location_pin;
    Color iconColor = Colors.blue;

    // Use the state passed from the build method
    if (trackingState.isLoadingLocation) {
      content = const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 10),
          Text("Recherche..."),
        ],
      );
      icon = Icons.sync;
      iconColor = Colors.grey;
    } else if (trackingState.locationError != null) {
      content = Text(
        trackingState.locationError!,
        style: const TextStyle(color: Colors.red, fontSize: 14),
        overflow: TextOverflow.ellipsis,
      );
      icon = Icons.error_outline;
      iconColor = Colors.red;
    } else {
      content = Text(
        trackingState.currentLocation?.address ??
            "Adresse inconnue", // Use state data
        style: const TextStyle(fontSize: 16),
      );
    }

    return Card(
      elevation: 2.0,
      child: Padding(
        padding: const EdgeInsets.all(12.0), // Reduced padding slightly
        child: Row(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: 10),
            Expanded(child: content),
            // Refresh button moved to AppBar
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryInfo(TrackingState trackingState) {
    // Use state passed from the build method
    final startTime = trackingState.startTime ?? "--:--";
    final startMileage = trackingState.startMileage ?? "---";
    return Text(
      'Début: $startTime / Km Départ: $startMileage',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
    );
  }

  Widget _buildMainActionButtons(
      TrackingState trackingState, TrackingNotifier trackingNotifier) {
    // Determine button state based on trackingState
    final bool isProcessing =
        trackingState.isProcessingAction || trackingState.isLoadingLocation;

    // Update onPressed handlers to match the new dialog signature and notifier methods
    final onPressedStart = isProcessing
        ? null
        : () => _showMileageDialog("Kilométrage Initial", (mileage, photoPath) {
              trackingNotifier.startService(
                  initialMileage: mileage, photoPath: photoPath);
            });
    final onPressedFound = isProcessing
        ? null
        : () => _showMileageDialog("Kilométrage Prise en Charge",
                (mileage, photoPath) {
              trackingNotifier.foundClient(
                  pickupMileage: mileage, photoPath: photoPath);
            });
    final onPressedEndTrip = isProcessing
        ? null
        : () => _showMileageDialog("Kilométrage Fin de Course",
                (mileage, photoPath) {
              trackingNotifier.endTrip(
                  endMileage: mileage, photoPath: photoPath);
            });
    final onPressedEndService = isProcessing
        ? null
        : () => _showMileageDialog("Kilométrage Fin de Service",
                (mileage, photoPath) {
              trackingNotifier.endService(
                  finalMileage: mileage, photoPath: photoPath);
            });

    // Use the state passed from the build method
    switch (trackingState.driverState) {
      case DriverState.horsService:
        return ElevatedButton.icon(
          icon:
              isProcessing ? _loadingIndicator() : const Icon(Icons.play_arrow),
          label: const Text('DÉMARRER SERVICE'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          onPressed: onPressedStart,
        );
      case DriverState.enServiceRecherche:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: isProcessing
                  ? _loadingIndicator()
                  : const Icon(Icons.person_add),
              label: const Text('TROUVÉ CLIENT / ARRÊT'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                textStyle:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              onPressed: onPressedFound,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              icon: isProcessing
                  ? _loadingIndicator(small: true)
                  : const Icon(Icons.stop_circle_outlined),
              label: const Text('TERMINER SERVICE'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
              ),
              // Disable if processing, allow otherwise
              onPressed: isProcessing ? null : onPressedEndService,
            ),
          ],
        );
      case DriverState.enCourse:
        return ElevatedButton.icon(
          icon: isProcessing ? _loadingIndicator() : const Icon(Icons.flag),
          label: const Text('DÉPOSER CLIENT / FIN COURSE'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          onPressed: onPressedEndTrip,
        );
    }
  }

  // Helper for loading indicator on buttons
  Widget _loadingIndicator({bool small = false}) {
    return SizedBox(
      width: small ? 16 : 20,
      height: small ? 16 : 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(
            Theme.of(context).colorScheme.onPrimary),
      ),
    );
  }
}
