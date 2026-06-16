import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'features/splash/presentation/screens/splash_screen.dart'; // Import the splash screen
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart'; // Import providers
import 'package:vtc_geoloc_v0_0/core/services/sync_service.dart'; // Import SyncService

void main() async {
  // Make main async
  // Ensure Flutter bindings are initialized
  WidgetsFlutterBinding.ensureInitialized(); // Uncomment and ensure called

  // Initialize DatabaseService before running the app by accessing the getter
  // We access the provider outside the widget tree, which requires a ProviderContainer
  final container = ProviderContainer();
  // Delete the database to ensure a clean state on startup
  await container.read(databaseServiceProvider).deleteDatabase();
  // Accessing the database getter triggers initialization if needed
  await container.read(databaseServiceProvider).database;
  // Initialize SyncService by reading its provider.
  // The listener in SyncService constructor will start automatically.
  container.read(syncServiceProvider);
  // Keep the container alive if needed elsewhere, or dispose if only for init
  // container.dispose(); // Dispose if not needed anymore

  // Wrap the entire app with ProviderScope
  runApp(
    ProviderScope(
      // Keep the existing ProviderScope
      // Pass the existing container or override providers if needed
      // parent: container, // Uncomment if you want to reuse the container
      child: const VtcApp(),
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
      // Set SplashScreen as the home screen
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false, // Optional: hide debug banner
    );
  }
}
