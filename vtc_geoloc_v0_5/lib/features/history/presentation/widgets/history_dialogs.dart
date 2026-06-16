import 'dart:convert'; // For JSON encoding
import 'dart:io'; // For File operations
import 'package:csv/csv.dart'; // For CSV generation
import 'package:flutter/material.dart';
import 'package:excel/excel.dart'; // Import excel package
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:path/path.dart'; // Import for join
import 'package:path_provider/path_provider.dart'; // To get temp directory
import 'package:file_picker/file_picker.dart'; // Import file_picker
import 'package:share_plus/share_plus.dart'; // To share the file
import 'package:sqflite/sqflite.dart'; // Import for getDatabasesPath
import 'package:flutter/foundation.dart'; // For kIsWeb and Uint8List
// import 'package:permission_handler/permission_handler.dart'; // Keep commented for now, add if needed
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'package:vtc_geoloc_v0_0/features/history/presentation/utils/history_helpers.dart'; // Import helper functions
import 'package:vtc_geoloc_v0_0/features/history/presentation/screens/history_screen.dart'; // Import allLogsProvider
import 'dart:developer' as developer; // For logging

// --- Manual Entry Dialog ---
Future<void> showManualEntryDialog(BuildContext context, WidgetRef ref) async {
  final dbService = ref.read(databaseServiceProvider);
  final formKey = GlobalKey<FormState>();
  final now = DateTime.now();

  // State variables for the dialog inputs
  DateTime selectedDate = DateTime(now.year, now.month, now.day);
  TimeOfDay selectedTime = TimeOfDay.fromDateTime(now);
  LogType? selectedLogType; // Nullable initially
  final mileageController = TextEditingController();
  final addressController = TextEditingController();
  final sessionIdController = TextEditingController();
  final tripIdController = TextEditingController();

  await showDialog<void>(
    context: context,
    barrierDismissible: false, // User must tap button!
    builder: (BuildContext dialogContext) {
      // Use StatefulBuilder to manage the dialog's internal state updates
      return StatefulBuilder(
        builder: (stfContext, stfSetState) {
          return AlertDialog(
            title: const Text('Ajouter un Enregistrement Manuel'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: ListBody(
                  children: <Widget>[
                    // --- Timestamp Picker ---
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                              'Date: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.calendar_today),
                          tooltip: 'Choisir la date',
                          onPressed: () async {
                            final DateTime? picked = await showDatePicker(
                              context: dialogContext,
                              initialDate: selectedDate,
                              firstDate: DateTime(2000), // Arbitrary start
                              lastDate: DateTime(2101), // Arbitrary end
                            );
                            if (picked != null && picked != selectedDate) {
                              stfSetState(() {
                                // Use stfSetState to update dialog UI
                                selectedDate = picked;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Heure: ${selectedTime.format(context)}'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.access_time),
                          tooltip: 'Choisir l\'heure',
                          onPressed: () async {
                            final TimeOfDay? picked = await showTimePicker(
                              context: dialogContext,
                              initialTime: selectedTime,
                            );
                            if (picked != null && picked != selectedTime) {
                              stfSetState(() {
                                // Use stfSetState
                                selectedTime = picked;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // --- Log Type Dropdown ---
                    DropdownButtonFormField<LogType>(
                      isExpanded: true,
                      value: selectedLogType,
                      hint: const Text('Choisir le type d\'événement'),
                      decoration:
                          const InputDecoration(border: OutlineInputBorder()),
                      items: LogType.values.map((LogType type) {
                        return DropdownMenuItem<LogType>(
                          value: type,
                          child: Text(getLogTypeName(type)), // Use helper
                        );
                      }).toList(),
                      onChanged: (LogType? newValue) {
                        stfSetState(() {
                          // Use stfSetState
                          selectedLogType = newValue;
                        });
                      },
                      validator: (value) =>
                          value == null ? 'Veuillez choisir un type.' : null,
                    ),
                    const SizedBox(height: 10),

                    // --- Mileage ---
                    TextFormField(
                      controller: mileageController,
                      keyboardType:
                          TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Kilométrage (optionnel)', // Removed *
                        hintText: "e.g., 123456.7",
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        // Allow empty, but validate if not empty
                        if (value != null && value.isNotEmpty) {
                          if (double.tryParse(value) == null) {
                            return 'Nombre invalide.';
                          }
                          // Use ! because we already checked value is not null/empty
                          if (double.parse(value!) < 0) {
                            return 'Ne peut pas être négatif.';
                          }
                        }
                        // if (value == null || value.isEmpty) { // Old validation
                        //   return 'Kilométrage requis.';
                        // }
                        // if (double.tryParse(value) == null) {
                        //   return 'Nombre invalide.';
                        // }
                        // if (double.parse(value) < 0) { // Old check
                        //   return 'Ne peut pas être négatif.';
                        // }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),

                    // --- Address (Optional) ---
                    TextFormField(
                      controller: addressController,
                      decoration: const InputDecoration(
                        labelText: 'Adresse (optionnel)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // --- Session ID (Optional) ---
                    TextFormField(
                      controller: sessionIdController,
                      decoration: const InputDecoration(
                        labelText: 'ID Session (optionnel)',
                        hintText: 'Pour regrouper les logs',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // --- Trip ID (Optional) ---
                    TextFormField(
                      controller: tripIdController,
                      decoration: const InputDecoration(
                        labelText: 'ID Course (optionnel)',
                        hintText: 'Pour lier prise/fin',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text('* Champs obligatoires',
                        style: TextStyle(
                            fontSize: 12, fontStyle: FontStyle.italic)),
                    const Text(
                        'Note: Lat/Lon seront à 0.0 pour les entrées manuelles.',
                        style: TextStyle(
                            fontSize: 12, fontStyle: FontStyle.italic)),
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
                  if (formKey.currentState!.validate()) {
                    // Combine date and time
                    final finalTimestamp = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );

                    final newLog = LocationLog(
                      timestamp: finalTimestamp,
                      latitude: 0.0, // Manual entry default
                      longitude: 0.0, // Manual entry default
                      address: addressController.text.isNotEmpty
                          ? addressController.text
                          : null,
                      // Parse mileage only if controller is not empty
                      mileage: mileageController.text.isNotEmpty
                          ? double.parse(mileageController.text)
                          : null,
                      logType: selectedLogType!, // Already validated non-null
                      isSynced: false, // New manual entries are not synced
                      sessionId: sessionIdController.text.isNotEmpty
                          ? sessionIdController.text
                          : null,
                      tripId: tripIdController.text.isNotEmpty
                          ? tripIdController.text
                          : null,
                    );

                    try {
                      await dbService.insertLog(newLog);
                      Navigator.of(dialogContext).pop(); // Close dialog
                      ref.refresh(allLogsProvider); // Refresh list
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Enregistrement manuel ajouté.'),
                            backgroundColor: Colors.green),
                      );
                    } catch (e) {
                      developer.log('Erreur ajout manuel: $e');
                      // Keep dialog open? Or close and show error? Closing for now.
                      Navigator.of(dialogContext).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text('Erreur ajout manuel: $e'),
                            backgroundColor: Colors.red),
                      );
                    }
                  }
                },
              ),
            ],
          );
        },
      );
    },
  ).whenComplete(() {
    // Dispose controllers when dialog is closed, regardless of how it's closed
    mileageController.dispose();
    addressController.dispose();
    sessionIdController.dispose();
    tripIdController.dispose();
  });
}

// --- Edit Dialog ---
Future<void> showEditDialog(
    BuildContext context, WidgetRef ref, LocationLog log) async {
  final dbService = ref.read(databaseServiceProvider);
  // Controllers to manage text field state
  // Handle potential null mileage during initialization
  final mileageController =
      TextEditingController(text: log.mileage?.toString() ?? '');
  // Allow editing address, pre-fill if exists
  final addressController = TextEditingController(text: log.address ?? '');
  // Use a GlobalKey for the Form
  final formKey = GlobalKey<FormState>();

  await showDialog<void>(
    // Added await here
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
                Text('Type: ${getLogTypeName(log.logType)}'), // Use helper
                Text('Date: ${formatDateTime(log.timestamp)}'), // Use helper
                const SizedBox(height: 10),
                TextFormField(
                  // Use TextFormField for validation
                  controller: mileageController, // Corrected typo
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Kilométrage',
                    hintText: "e.g., 123456.7",
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    // Allow empty, but validate if not empty
                    if (value != null && value.isNotEmpty) {
                      if (double.tryParse(value) == null) {
                        return 'Nombre invalide.';
                      }
                      // Use ! because we already checked value is not null/empty
                      if (double.parse(value!) < 0) {
                        return 'Ne peut pas être négatif.';
                      }
                    }
                    // if (value == null || value.isEmpty) { // Old validation
                    //   return 'Veuillez entrer un kilométrage.';
                    // }
                    // if (double.tryParse(value) == null) {
                    //   return 'Veuillez entrer un nombre valide.';
                    // }
                    // if (double.parse(value) < 0) { // Old check
                    //   return 'Le kilométrage ne peut pas être négatif.';
                    // }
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
        ), // Correct closing parenthesis for content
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
                  // Parse mileage only if controller is not empty
                  final double? updatedMileage =
                      mileageController.text.isNotEmpty
                          ? double.parse(mileageController.text)
                          : null;

                  final updatedLog = log.copyWith(
                    // Use copyWith for immutability
                    mileage: updatedMileage, // Use potentially null value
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
    // Moved whenComplete outside showDialog
    // Dispose controllers when dialog is closed
    mileageController.dispose(); // Corrected typo
    addressController.dispose();
  });
}

// --- Delete Confirmation Dialog ---
Future<void> confirmDelete(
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
