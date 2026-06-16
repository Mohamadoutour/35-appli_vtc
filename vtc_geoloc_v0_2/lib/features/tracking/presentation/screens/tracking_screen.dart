import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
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
  Future<void> _showMileageDialog(String title, Function(double) onSave) async {
    _mileageController.clear(); // Clear previous input
    return showDialog<void>(
      context: context,
      barrierDismissible: false, // User must tap button!
      builder: (BuildContext dialogContext) {
        // Use different context name
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                const Text(
                    'Veuillez entrer le kilométrage affiché au compteur :'),
                TextField(
                  controller: _mileageController, // Use the controller
                  keyboardType: TextInputType.numberWithOptions(
                      decimal: true), // Allow decimals
                  decoration: const InputDecoration(hintText: "e.g., 123456.7"),
                  autofocus: true,
                ),
              ],
            ),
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
                final mileage = double.tryParse(_mileageController.text);
                if (mileage != null && mileage >= 0) {
                  onSave(mileage); // Call the callback provided by the button
                  Navigator.of(dialogContext).pop(); // Close dialog on success
                } else {
                  // Optional: Show an error message within the dialog
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Veuillez entrer un kilométrage valide.'),
                    backgroundColor: Colors.red,
                  ));
                }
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
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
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
    final onPressedStart = isProcessing
        ? null
        : () => _showMileageDialog(
            "Kilométrage Initial", trackingNotifier.startService);
    final onPressedFound = isProcessing
        ? null
        : () => _showMileageDialog(
            "Kilométrage Prise en Charge", trackingNotifier.foundClient);
    final onPressedEndTrip = isProcessing
        ? null
        : () => _showMileageDialog(
            "Kilométrage Fin de Course", trackingNotifier.endTrip);
    final onPressedEndService = isProcessing
        ? null
        : () => _showMileageDialog(
            "Kilométrage Fin de Service", trackingNotifier.endService);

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
