import 'dart:convert'; // For JSON encoding
import 'dart:io'; // For File operations
import 'package:csv/csv.dart'; // For CSV generation
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:path_provider/path_provider.dart'; // To get temp directory
import 'package:share_plus/share_plus.dart'; // To share the file
// import 'package:permission_handler/permission_handler.dart'; // Keep commented for now, add if needed
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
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
  const HistoryScreen({super.key});

  // Helper to format DateTime
  String _formatDateTime(DateTime dt) {
    return DateFormat('dd/MM/yyyy HH:mm:ss').format(dt);
  }

  // Helper to get readable log type
  String _getLogTypeName(LogType logType) {
    switch (logType) {
      case LogType.START_SESSION:
        return 'Début Service';
      case LogType.PRE_PICKUP:
        return 'Prise en Charge';
      case LogType.END_TRIP:
        return 'Fin Course';
      case LogType.END_SESSION:
        return 'Fin Service';
      default:
        return logType.toString().split('.').last;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsyncValue = ref.watch(allLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique des Activités'),
        actions: [
          // Add actions to AppBar
          // Export Button
          logsAsyncValue.maybeWhen(
            // Only show button if data is loaded
            data: (logs) => logs.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.share),
                    tooltip: 'Exporter l\'historique (CSV)',
                    // Placeholder for now, will implement _exportData later
                    onPressed: () => _exportData(context, ref, logs, 'csv'),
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
                    onPressed: () => _exportData(
                        context, ref, logs, 'json'), // Pass 'json' format
                  )
                : const SizedBox.shrink(), // Hide if no logs
            orElse: () => const SizedBox.shrink(), // Hide while loading/error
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
                  leading: Icon(_getLogIcon(log.logType), size: 30),
                  title: Text(
                      '${_getLogTypeName(log.logType)} - ${_formatDateTime(log.timestamp)}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Km: ${log.mileage.toStringAsFixed(1)}'), // Format mileage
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
                      IconButton(
                        // Edit button
                        icon: const Icon(Icons.edit_outlined,
                            color: Colors.blueAccent),
                        tooltip: 'Modifier cet enregistrement',
                        onPressed: () => _showEditDialog(
                            context, ref, log), // Call edit dialog
                      ),
                      IconButton(
                        // Delete button
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        tooltip: 'Supprimer cet enregistrement',
                        onPressed: () => _confirmDelete(context, ref, log.id!),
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
    );
  }

  // --- Export Logic ---
  Future<void> _exportData(BuildContext context, WidgetRef ref,
      List<LocationLog> logs, String format) async {
    // TODO: Add permission handling if needed, especially for Android external storage
    // final status = await Permission.storage.request();
    // if (!status.isGranted) {
    //    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permission de stockage refusée.')));
    //    return;
    // }

    if (logs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucune donnée à exporter.')));
      return;
    }

    List<List<dynamic>> rows = [];
    // Header Row
    rows.add([
      'ID',
      'Timestamp',
      'Latitude',
      'Longitude',
      'Adresse',
      'Kilométrage',
      'Type Log',
      'Session ID',
      'Course ID',
      'Est Synchronisé'
    ]);

    // Data Rows
    for (var log in logs) {
      rows.add([
        log.id,
        log.timestamp.toIso8601String(), // Use standard format for CSV/JSON
        log.latitude,
        log.longitude,
        log.address ?? '', // Handle null address
        log.mileage,
        log.logType.name, // Use enum name
        log.sessionId ?? '',
        log.tripId ?? '',
        log.isSynced ? 1 : 0 // Use 1/0 for boolean
      ]);
    }

    String fileContent;
    String fileExtension;
    String mimeType;

    if (format == 'csv') {
      fileContent = const ListToCsvConverter().convert(rows);
      fileExtension = 'csv';
      mimeType = 'text/csv';
    } else if (format == 'json') {
      // Convert logs to a list of maps for JSON
      // The existing toMap() method is suitable
      final jsonList =
          logs.map((log) => log.toMap()).toList(); // Remove forJson parameter
      fileContent = jsonEncode(jsonList); // Use jsonEncode
      fileExtension = 'json';
      mimeType = 'application/json';
    } else {
      developer.log('Format d\'export non supporté: $format');
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Format d\'export non supporté: $format')));
      return;
    }

    try {
      final directory = await getTemporaryDirectory(); // Get temp directory
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = '${directory.path}/vtc_export_$timestamp.$fileExtension';
      final file = File(filePath);

      await file.writeAsString(fileContent);
      developer.log('Fichier exporté créé à: $filePath');

      // Share the file
      final xFile = XFile(filePath,
          mimeType: mimeType, name: 'vtc_export_$timestamp.$fileExtension');
      final result = await Share.shareXFiles([xFile],
          text: 'Exportation de l\'historique VTC');

      // Handle share result (optional)
      if (result.status == ShareResultStatus.success) {
        developer.log('Exportation partagée avec succès.');
      } else {
        developer.log(
            'Partage de l\'exportation annulé ou échoué: ${result.status}');
        // Optionally show a message if dismissed/failed
        // ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Partage annulé/échoué: ${result.status}')));
      }
    } catch (e) {
      developer.log('Erreur lors de l\'exportation: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erreur lors de l\'exportation: $e'),
            backgroundColor: Colors.red),
      );
    }
  }

  // --- Edit Dialog ---
  Future<void> _showEditDialog(
      BuildContext context, WidgetRef ref, LocationLog log) async {
    final dbService = ref.read(databaseServiceProvider);
    // Controllers to manage text field state
    final mileageController =
        TextEditingController(text: log.mileage.toString());
    // Allow editing address, pre-fill if exists
    final addressController = TextEditingController(text: log.address ?? '');
    // Use a GlobalKey for the Form
    final formKey = GlobalKey<FormState>();

    return showDialog<void>(
      context: context,
      barrierDismissible: false, // User must tap button!
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Modifier l\'Enregistrement'),
          content: SingleChildScrollView(
            child: Form(
              // Wrap content in a Form
              key: formKey,
              child: ListBody(
                children: <Widget>[
                  Text('Type: ${_getLogTypeName(log.logType)}'),
                  Text('Date: ${_formatDateTime(log.timestamp)}'),
                  const SizedBox(height: 10),
                  TextFormField(
                    // Use TextFormField for validation
                    controller: mileageController,
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Kilométrage',
                      hintText: "e.g., 123456.7",
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      // Add validation
                      if (value == null || value.isEmpty) {
                        return 'Veuillez entrer un kilométrage.';
                      }
                      if (double.tryParse(value) == null) {
                        return 'Veuillez entrer un nombre valide.';
                      }
                      if (double.parse(value) < 0) {
                        return 'Le kilométrage ne peut pas être négatif.';
                      }
                      return null; // Return null if valid
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    // Allow editing address
                    controller: addressController,
                    decoration: const InputDecoration(
                      labelText: 'Adresse (optionnel)',
                      border: OutlineInputBorder(),
                    ),
                    // No specific validation for address for now
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Annuler'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            TextButton(
              child: const Text('Enregistrer'),
              onPressed: () async {
                // Validate the form
                if (formKey.currentState!.validate()) {
                  try {
                    final updatedLog = log.copyWith(
                      // Use copyWith for immutability
                      mileage: double.parse(mileageController.text),
                      address: addressController.text.isNotEmpty
                          ? addressController.text
                          : null,
                      // Keep other fields the same (id, timestamp, type, etc.)
                    );

                    await dbService.updateLog(updatedLog);
                    Navigator.of(dialogContext).pop(); // Close dialog
                    ref.refresh(allLogsProvider); // Refresh the history list
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Enregistrement mis à jour.'),
                          backgroundColor: Colors.green),
                    );
                  } catch (e) {
                    Navigator.of(dialogContext).pop(); // Close dialog
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text('Erreur mise à jour: $e'),
                          backgroundColor: Colors.red),
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    ).whenComplete(() {
      // Dispose controllers when dialog is closed
      mileageController.dispose();
      addressController.dispose();
    });
  }

  // --- Delete Confirmation Dialog ---
  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, int logId) async {
    final dbService = ref.read(databaseServiceProvider); // Get service instance

    return showDialog<void>(
      context: context,
      barrierDismissible: false, // User must tap button!
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Confirmer la Suppression'),
          content: const SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text('Voulez-vous vraiment supprimer cet enregistrement ?'),
                Text('Cette action est irréversible.',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Annuler'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Supprimer'),
              onPressed: () async {
                try {
                  await dbService.deleteLog(logId);
                  Navigator.of(dialogContext).pop(); // Close dialog
                  ref.refresh(allLogsProvider); // Refresh the history list
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Enregistrement supprimé.'),
                        backgroundColor: Colors.green),
                  );
                } catch (e) {
                  Navigator.of(dialogContext).pop(); // Close dialog
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Erreur suppression: $e'),
                        backgroundColor: Colors.red),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  // Helper to get an icon based on log type
  IconData _getLogIcon(LogType logType) {
    switch (logType) {
      case LogType.START_SESSION:
        return Icons.play_circle_fill_outlined;
      case LogType.PRE_PICKUP:
        return Icons.person_pin_circle_outlined;
      case LogType.END_TRIP:
        return Icons.flag_outlined;
      case LogType.END_SESSION:
        return Icons.stop_circle_outlined;
      default:
        return Icons.help_outline;
    }
  }
}
