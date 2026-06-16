import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'package:vtc_geoloc_v0_0/features/history/presentation/utils/history_helpers.dart'; // Import helper functions
import 'package:vtc_geoloc_v0_0/features/history/presentation/widgets/history_dialogs.dart'; // Import dialog functions
import 'package:vtc_geoloc_v0_0/features/history/core/services/history_import_service.dart'; // Import import service
import 'package:vtc_geoloc_v0_0/features/history/core/services/history_export_service.dart'; // Import export service
import 'package:vtc_geoloc_v0_0/features/financial_analysis/presentation/screens/financial_analysis_screen.dart'; // Import FinancialAnalysisScreen
import 'package:vtc_geoloc_v0_0/features/financial_analysis/presentation/screens/financial_import_screen.dart'; // Import FinancialImportScreen
import 'dart:io'; // Import dart:io for File
import 'dart:developer' as developer; // For logging

// Provider to fetch all logs from the database
final allLogsProvider = FutureProvider<List<LocationLog>>((ref) async {
  final dbService = ref.watch(databaseServiceProvider);
  // Use the getAllLogs method (or create one if it doesn't exist)
  // Assuming getAllLogs() exists in DatabaseService and returns List<LocationLog>
  // You might want to order them, e.g., by timestamp descending
  return await dbService.getAllLogs();
});

class HistoryScreen extends ConsumerWidget {
  HistoryScreen({super.key}); // Removed const

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsyncValue = ref.watch(allLogsProvider);
    final importService = ref.read(historyImportServiceProvider);
    final exportService = ref.read(historyExportServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique des Activités'),
        actions: [
          // Button to navigate to Financial Analysis Screen
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            tooltip: 'Analyse Financière',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const FinancialAnalysisScreen()),
              );
            },
          ),
          // Button to navigate to Financial Import Screen
          IconButton(
            icon: const Icon(Icons.attach_money), // Icon for financial import
            tooltip: 'Importer Revenus',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const FinancialImportScreen()),
              );
            },
          ),
          // Add actions to AppBar
          // Export Button
          logsAsyncValue.maybeWhen(
            // Only show button if data is loaded
            data: (logs) => logs.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.share),
                    tooltip: 'Exporter l\'historique (CSV)',
                    onPressed: () async {
                      try {
                        await exportService.exportData(logs, 'csv');
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Exportation CSV démarrée...'),
                                backgroundColor: Colors.blue));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Erreur Export CSV: $e'),
                            backgroundColor: Colors.red));
                      }
                    },
                  )
                : const SizedBox.shrink(), // Hide if no logs
            orElse: () => const SizedBox.shrink(), // Hide while loading/error
          ),
          // JSON Export Button
          logsAsyncValue.maybeWhen(
            // Only show button if data is loaded
            data: (logs) => logs.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                        Icons.data_object), // Different icon for JSON
                    tooltip: 'Exporter l\'historique (JSON)',
                    onPressed: () async {
                      try {
                        await exportService.exportData(logs, 'json');
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Exportation JSON démarrée...'),
                                backgroundColor: Colors.blue));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Erreur Export JSON: $e'),
                            backgroundColor: Colors.red));
                      }
                    },
                  )
                : const SizedBox.shrink(), // Hide if no logs
            orElse: () => const SizedBox.shrink(), // Hide while loading/error
          ),
          // SQLite Export Button
          logsAsyncValue.maybeWhen(
            // Only show button if data is loaded
            data: (logs) => logs.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.storage), // Database icon
                    tooltip: 'Exporter la base de données (.db)',
                    onPressed: () async {
                      try {
                        await exportService.exportDatabaseFile();
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Exportation DB démarrée...'),
                                backgroundColor: Colors.blue));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Erreur Export DB: $e'),
                            backgroundColor: Colors.red));
                      }
                    },
                  )
                : const SizedBox.shrink(), // Hide if no logs
            orElse: () => const SizedBox.shrink(), // Hide while loading/error
          ),
          // XLSX Export Button
          logsAsyncValue.maybeWhen(
            // Only show button if data is loaded
            data: (logs) => logs.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.table_chart_outlined), // Table icon
                    tooltip: 'Exporter l\'historique (XLSX)',
                    onPressed: () async {
                      try {
                        await exportService.exportData(logs, 'xlsx');
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Exportation XLSX démarrée...'),
                                backgroundColor: Colors.blue));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Erreur Export XLSX: $e'),
                            backgroundColor: Colors.red));
                      }
                    },
                  )
                : const SizedBox.shrink(), // Hide if no logs
            orElse: () => const SizedBox.shrink(), // Hide while loading/error
          ),
          // Import Button
          IconButton(
            icon: const Icon(Icons.file_upload_outlined), // Upload icon
            tooltip: 'Importer des données',
            onPressed: () async {
              try {
                final importedCount = await importService.importData();
                String message;
                Color backgroundColor;

                if (importedCount > 0) {
                  message = '$importedCount enregistrements importés.';
                  backgroundColor = Colors.green;
                } else if (importedCount == -1) {
                  message = 'Base de données importée avec succès.';
                  backgroundColor = Colors.green;
                } else {
                  message =
                      'Aucun enregistrement valide trouvé ou importation annulée.';
                  backgroundColor = Colors.orange;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(message), backgroundColor: backgroundColor),
                );
                ref.refresh(allLogsProvider); // Refresh the list after import
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text('Erreur importation: $e'),
                      backgroundColor: Colors.red),
                );
              }
            },
          ),
        ],
      ),
      body: logsAsyncValue.when(
        data: (logs) {
          if (logs.isEmpty) {
            return const Center(child: Text('Aucun enregistrement trouvé.'));
          }
          // Display logs in a ListView
          return ListView.builder(
            itemCount: logs.length,
            itemBuilder: (context, index) {
              final log = logs[index];
              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                child: ListTile(
                  leading:
                      Icon(getLogIcon(log.logType), size: 30), // Use helper
                  title: Text(
                      '${getLogTypeName(log.logType)} - ${formatDateTime(log.timestamp)}'), // Use helpers
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Km: ${log.mileage != null ? log.mileage!.toStringAsFixed(1) : 'N/A'}'), // Handle null mileage
                      if (log.address != null && log.address!.isNotEmpty)
                        Text('Adresse: ${log.address}'),
                      if (log.sessionId != null)
                        Text('Session: ${log.sessionId}'),
                      if (log.tripId != null) Text('Course: ${log.tripId}'),
                      Text('Synchro: ${log.isSynced ? "Oui" : "Non"}',
                          style: TextStyle(
                              color:
                                  log.isSynced ? Colors.green : Colors.orange)),
                    ],
                  ),
                  // Wrap trailing icons in a Row
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min, // Take minimum space
                    children: [
                      // Conditionally display photo icon button
                      if (log.photoPath != null && log.photoPath!.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.photo_camera_outlined,
                              color: Colors.grey),
                          tooltip: 'Voir la photo associée',
                          onPressed: () {
                            // TODO: Implement photo viewing logic
                            _showPhotoDialog(context, log.photoPath!);
                          },
                        ),
                      IconButton(
                        // Edit button
                        icon: const Icon(Icons.edit_outlined,
                            color: Colors.blueAccent),
                        tooltip: 'Modifier cet enregistrement',
                        onPressed: () => showEditDialog(
                            context, ref, log), // Call dialog function
                      ),
                      IconButton(
                        // Delete button
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        tooltip: 'Supprimer cet enregistrement',
                        onPressed: () => confirmDelete(
                            context, ref, log.id!), // Call dialog function
                      ),
                    ],
                  ),
                  isThreeLine: true, // Adjust based on content
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text('Erreur lors du chargement de l\'historique:\n$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red)),
          ),
        ),
      ),
      // Optional: Add a refresh indicator
      // floatingActionButton: FloatingActionButton(
      //   onPressed: () => ref.refresh(allLogsProvider),
      //   child: const Icon(Icons.refresh),
      //   tooltip: 'Actualiser',
      // ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Navigate to a new screen or show a dialog for manual entry
          showManualEntryDialog(context, ref); // Call dialog function
        },
        tooltip: 'Ajouter un enregistrement manuel',
        child: const Icon(Icons.add_comment_outlined),
      ),
    );
  }

  // --- Helper function to show the photo ---
  void _showPhotoDialog(BuildContext context, String photoPath) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        final imageFile = File(photoPath);
        return AlertDialog(
          contentPadding: EdgeInsets.zero, // Remove default padding
          content: FutureBuilder<bool>(
            future: imageFile.exists(), // Check if file exists
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError || !snapshot.hasData || !snapshot.data!) {
                return const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text('Erreur: Impossible de charger l\'image.'),
                );
              }
              // Display the image, potentially interactive
              return InteractiveViewer(
                // Allows zooming/panning
                child: Image.file(
                  imageFile,
                  fit: BoxFit.contain, // Adjust fit as needed
                  errorBuilder: (context, error, stackTrace) {
                    developer.log("Error loading image file: $error");
                    return const Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Center(child: Text('Erreur affichage image.')),
                    );
                  },
                ),
              );
            },
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Fermer'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
          ],
        );
      },
    );
  }
}
