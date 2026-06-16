import 'package:flutter/material.dart';
import 'package:vtc_geoloc_v0_0/core/services/location_service.dart'; // Import LocationService
import 'dart:developer' as developer; // For logging

// Placeholder enum for the driver's state - will be managed properly later
enum DriverState { horsService, enServiceRecherche, enCourse }

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  // --- State Variables ---
  DriverState _currentState = DriverState.horsService;
  String _currentAddress = "Initialisation..."; // Updated placeholder
  String _initialMileage = "---";
  String _startTime = "--:--";
  bool _isFetchingLocation = false;
  String? _locationError; // To store potential location errors

  // --- Services ---
  final LocationService _locationService = LocationService();

  @override
  void initState() {
    super.initState();
    _fetchLocation(); // Fetch location when the screen initializes
  }

  // --- Location Fetching ---
  Future<void> _fetchLocation() async {
    if (_isFetchingLocation) return; // Prevent concurrent calls

    setState(() {
      _isFetchingLocation = true;
      _locationError = null; // Clear previous errors
      _currentAddress = "Recherche de la localisation..."; // Show loading state
    });

    try {
      final locationData = await _locationService.getCurrentLocationData();
      setState(() {
        _currentAddress = locationData.address ?? "Adresse non trouvée";
        // We also have locationData.position.latitude and longitude if needed
      });
      developer.log('Location fetched: ${locationData.address}');
    } catch (e) {
      developer.log('Error fetching location in UI: $e');
      setState(() {
        _locationError = "Erreur localisation: ${e.toString()}";
        _currentAddress = "Impossible d'obtenir la localisation";
      });
    } finally {
      // Ensure _isFetchingLocation is set to false even if an error occurs
      if (mounted) {
        // Check if the widget is still in the tree
        setState(() {
          _isFetchingLocation = false;
        });
      }
    }
  }

  // --- State Change Methods (Placeholders - to be connected to State Management) ---
  // These will be replaced by interactions with state management and services

  void _startService() {
    // TODO: Implement actual logic: show mileage dialog, save log, update state
    setState(() {
      _currentState = DriverState.enServiceRecherche;
      _startTime = TimeOfDay.now().format(context); // Example
      _initialMileage = "12345 km"; // Example
    });
    _showMileageDialog("Kilométrage Initial");
  }

  void _foundClient() {
    // TODO: Implement actual logic: show mileage dialog, save log, update state
    setState(() {
      _currentState = DriverState.enCourse;
    });
    _showMileageDialog("Kilométrage Prise en Charge");
  }

  void _endTrip() {
    // TODO: Implement actual logic: show mileage dialog, save log, update state
    setState(() {
      // Go back to searching state after a trip
      _currentState = DriverState.enServiceRecherche;
    });
    _showMileageDialog("Kilométrage Fin de Course");
  }

  void _endService() {
    // TODO: Implement actual logic: show mileage dialog, save log, update state
    setState(() {
      _currentState = DriverState.horsService;
      _startTime = "--:--";
      _initialMileage = "---";
    });
    _showMileageDialog("Kilométrage Fin de Service");
  }

  // --- Placeholder Mileage Dialog ---
  Future<void> _showMileageDialog(String title) async {
    // TODO: Implement a proper dialog with text field and validation
    return showDialog<void>(
      context: context,
      barrierDismissible: false, // User must tap button!
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: const SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text('Veuillez entrer le kilométrage affiché au compteur :'),
                const TextField(
                  // Make const if no controller needed yet
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(hintText: "e.g., 123456"),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Annuler'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text('Enregistrer'),
              onPressed: () {
                // TODO: Get value from text field, validate, save log, THEN pop
                Navigator.of(context).pop();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('VTC Activity Tracker'),
        // TODO: Add Menu/Settings icon button later
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. State Indicator
            _buildStateIndicator(),
            const SizedBox(height: 20),

            // 2. Location Display (with loading/error handling)
            _buildLocationDisplay(),
            const SizedBox(height: 20),

            // 3. Secondary Info (Optional) - No changes needed here for now
            if (_currentState != DriverState.horsService) _buildSecondaryInfo(),
            const Spacer(), // Pushes buttons to the bottom

            // 4. Main Action Buttons
            _buildMainActionButtons(),
            const SizedBox(height: 20), // Spacing at the bottom
          ],
        ),
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildStateIndicator() {
    String text;
    Color color;
    switch (_currentState) {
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

  Widget _buildLocationDisplay() {
    Widget content;
    IconData icon = Icons.location_pin;
    Color iconColor = Colors.blue;

    if (_isFetchingLocation) {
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
      icon = Icons.sync; // Change icon during loading
      iconColor = Colors.grey;
    } else if (_locationError != null) {
      content = Text(
        _locationError!,
        style: const TextStyle(color: Colors.red, fontSize: 14),
        overflow: TextOverflow.ellipsis,
      );
      icon = Icons.error_outline; // Change icon on error
      iconColor = Colors.red;
    } else {
      content = Text(
        _currentAddress,
        style: const TextStyle(fontSize: 16),
      );
    }

    return Card(
      elevation: 2.0,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: 10),
            Expanded(child: content),
            // Add a refresh button
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.grey),
              tooltip: 'Actualiser la localisation',
              onPressed: _isFetchingLocation
                  ? null
                  : _fetchLocation, // Disable while fetching
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryInfo() {
    return Text(
      'Début: $_startTime / Km Départ: $_initialMileage',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
    );
  }

  Widget _buildMainActionButtons() {
    switch (_currentState) {
      case DriverState.horsService:
        return ElevatedButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: const Text('DÉMARRER SERVICE'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          onPressed: _startService,
        );
      case DriverState.enServiceRecherche:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.person_add),
              label: const Text('TROUVÉ CLIENT / ARRÊT'), // Shortened text
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                textStyle:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              onPressed: _foundClient,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              // Keep this less prominent
              // Less prominent for ending service
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('TERMINER SERVICE'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
              ),
              onPressed: _endService,
            ),
          ],
        );
      case DriverState.enCourse:
        return ElevatedButton.icon(
          icon: const Icon(Icons.flag),
          label: const Text('DÉPOSER CLIENT / FIN COURSE'), // Shortened text
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          onPressed: _endTrip,
        );
    }
  }
}
