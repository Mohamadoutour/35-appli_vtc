import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'features/tracking/presentation/screens/tracking_screen.dart'; // Import the main screen

void main() {
  // TODO: Initialize services if needed (e.g., DatabaseService, LocationService)
  // WidgetsFlutterBinding.ensureInitialized(); // Needed if using async before runApp

  // Wrap the entire app with ProviderScope for Riverpod
  runApp(
    const ProviderScope(
      child: VtcApp(),
    ),
  );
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
