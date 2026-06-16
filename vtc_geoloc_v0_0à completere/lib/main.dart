import 'package:flutter/material.dart';
import 'features/tracking/presentation/screens/tracking_screen.dart'; // Import the new screen

void main() {
  // TODO: Initialize services if needed (e.g., DatabaseService, LocationService)
  // WidgetsFlutterBinding.ensureInitialized(); // Needed if using async before runApp
  runApp(const VtcApp());
}

class VtcApp extends StatelessWidget {
  const VtcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VTC Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent),
        useMaterial3: true,
        // Customize theme further if needed
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.0),
            ),
          ),
        ),
      ),
      // Set TrackingScreen as the home screen
      home: const TrackingScreen(),
      debugShowCheckedModeBanner: false, // Optional: hide debug banner
    );
  }
}
