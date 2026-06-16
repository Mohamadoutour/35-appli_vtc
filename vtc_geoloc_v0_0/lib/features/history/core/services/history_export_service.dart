import 'dart:convert'; // For JSON encoding
import 'dart:io'; // For File operations
import 'package:csv/csv.dart'; // For CSV generation
import 'package:flutter/material.dart'; // For BuildContext (though maybe not needed here)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:path/path.dart'; // Import for join
import 'package:path_provider/path_provider.dart'; // To get temp directory
import 'package:share_plus/share_plus.dart'; // To share the file
import 'package:sqflite/sqflite.dart'; // Import for getDatabasesPath
import 'package:excel/excel.dart'; // Import excel package
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'dart:developer' as developer; // For logging

// Provider for the HistoryExportService
final historyExportServiceProvider =
    Provider((ref) => HistoryExportService(ref));

class HistoryExportService {
  final Ref _ref;

  HistoryExportService(this._ref);

  // --- Export SQLite Database File ---
  Future<void> exportDatabaseFile() async {
    // Need sqflite's getDatabasesPath and path's join
    // These should already be imported, but double-check if errors occur.
    // Also needs dart:io for File and path_provider for directory.

    try {
      // Close the database before copying/sharing to ensure data integrity
      // Note: This might impact other parts of the app if they try to access
      // the DB while it's closed. Consider a more robust solution if needed
      // (e.g., using a separate DB connection for export or locking).
      final dbService = _ref.read(databaseServiceProvider);
      final dbPath = await getDatabasesPath(); // From sqflite package
      // Ensure the DB name here matches the one in DatabaseService
      final dbFilePath = join(dbPath, 'vtc_app.db');

      // Ensure the database is closed before sharing
      // This assumes DatabaseService has a close() method and a way to reopen
      await dbService.close();

      final file = File(dbFilePath);
      if (!await file.exists()) {
        developer.log('Database file not found at: $dbFilePath');
        throw Exception('Fichier base de données introuvable.');
      }

      developer.log('Sharing database file from: $dbFilePath');
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final xFile = XFile(dbFilePath,
          mimeType: 'application/vnd.sqlite3',
          name: 'vtc_app_backup_$timestamp.db');

      final result = await Share.shareXFiles([xFile],
          text: 'Sauvegarde base de données VTC');

      // Re-open the database connection after sharing attempt
      await dbService.database; // Access getter to potentially re-init

      if (result.status == ShareResultStatus.success) {
        developer.log('Fichier base de données partagé avec succès.');
      } else {
        developer.log(
            'Partage du fichier base de données annulé ou échoué: ${result.status}');
      }
    } catch (e) {
      developer.log('Erreur lors de l\'exportation de la base de données: $e');
      throw Exception('Erreur export DB: $e');
    }
  }

  // --- Export Logic ---
  Future<void> exportData(List<LocationLog> logs, String format) async {
    // TODO: Add permission handling if needed, especially for Android external storage
    // final status = await Permission.storage.request();
    // if (!status.isGranted) {
    //    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permission de stockage refusée.')));
    //    return;
    // }

    if (logs.isEmpty) {
      throw Exception('Aucune donnée à exporter.');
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
    } else if (format == 'xlsx') {
      // XLSX generation requires a different approach
      fileExtension = 'xlsx';
      mimeType =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      // We'll handle file writing and content generation within the try block for XLSX
      fileContent = ''; // Placeholder, content generated later
    } else {
      developer.log('Format d\'export non supporté: $format');
      throw Exception('Format d\'export non supporté: $format');
    }

    try {
      final directory = await getTemporaryDirectory(); // Get temp directory
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = '${directory.path}/vtc_export_$timestamp.$fileExtension';
      final file = File(filePath);

      if (format == 'xlsx') {
        // --- XLSX Specific Generation ---
        var excel = Excel.createExcel(); // Create an Excel workbook
        Sheet sheetObject = excel['Historique VTC']; // Create a sheet

        // Add Header Row (using TextCellValue for explicit type)
        List<CellValue> headerRow =
            rows[0].map((item) => TextCellValue(item.toString())).toList();
        sheetObject.appendRow(headerRow);

        // Add Data Rows
        for (int i = 1; i < rows.length; i++) {
          List<CellValue> dataRow = rows[i].map((item) {
            if (item is num) {
              return DoubleCellValue(
                  item.toDouble()); // Use DoubleCellValue for numbers
            }
            // Handle potential nulls explicitly for TextCellValue
            return TextCellValue(item?.toString() ?? '');
          }).toList();
          sheetObject.appendRow(dataRow);
        }

        // Save the Excel file
        List<int>? fileBytes =
            excel.save(fileName: filePath); // excel.save returns bytes

        if (fileBytes != null) {
          await file.writeAsBytes(fileBytes); // Write bytes to the file
          developer.log('Fichier XLSX exporté créé à: $filePath');
        } else {
          throw Exception('Échec de la sauvegarde du fichier Excel.');
        }
        // --- End XLSX Specific Generation ---
      } else {
        // For CSV/JSON, write the string content
        await file.writeAsString(fileContent);
        developer.log('Fichier $format exporté créé à: $filePath');
      }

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
      throw Exception('Erreur lors de l\'exportation: $e');
    }
  }
}
