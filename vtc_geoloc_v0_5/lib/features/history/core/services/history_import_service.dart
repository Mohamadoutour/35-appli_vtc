import 'dart:convert'; // For JSON encoding
import 'dart:io'; // For File operations
import 'package:csv/csv.dart'; // For CSV generation
import 'package:flutter/foundation.dart'; // For Uint8List
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:excel/excel.dart'; // Import excel package
import 'package:path/path.dart'; // Import for join
import 'package:sqflite/sqflite.dart'; // Import for getDatabasesPath
import 'package:file_picker/file_picker.dart'; // Import file_picker
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'dart:developer' as developer; // For logging

// Provider for the HistoryImportService
final historyImportServiceProvider =
    Provider((ref) => HistoryImportService(ref));

class HistoryImportService {
  final Ref _ref;

  HistoryImportService(this._ref);

  // --- Import Logic ---
  Future<int> importData() async {
    developer.log('Début de l\'importation...');
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        // Allow common database and spreadsheet extensions
        allowedExtensions: ['csv', 'xlsx', 'db', 'sqlite', 'sqlite3'],
      );

      if (result != null) {
        PlatformFile file = result.files.first;
        developer.log('Fichier choisi: ${file.name}');
        developer.log('Chemin: ${file.path}');
        developer.log('Extension: ${file.extension}');
        developer
            .log('Bytes: ${file.bytes?.length}'); // Bytes might be null on web

        final String? filePath = file.path; // Path might be null on web
        final Uint8List? fileBytes = file.bytes;
        final String fileExtension = file.extension?.toLowerCase() ?? '';

        if (filePath == null && fileBytes == null) {
          throw Exception(
              'Impossible de lire le fichier (ni chemin ni bytes disponibles).');
        }

        int importedCount = 0;
        String errorMessage = '';

        try {
          if (fileExtension == 'csv') {
            Uint8List bytes;
            if (fileBytes != null) {
              bytes = fileBytes;
            } else if (filePath != null) {
              bytes = await File(filePath).readAsBytes();
            } else {
              throw Exception('Impossible de lire le contenu du fichier CSV.');
            }
            importedCount = await _parseAndImportCsv(bytes);
          } else if (fileExtension == 'xlsx') {
            Uint8List bytes;
            if (fileBytes != null) {
              bytes = fileBytes;
            } else if (filePath != null) {
              bytes = await File(filePath).readAsBytes();
            } else {
              throw Exception('Impossible de lire le contenu du fichier XLSX.');
            }
            importedCount = await _parseAndImportXlsx(bytes);
          } else if (['db', 'sqlite', 'sqlite3'].contains(fileExtension)) {
            // Call the new function to handle database file import
            await _importDatabaseFile(filePath!); // Pass the file path
            // No specific importedCount from DB replacement, assume success if no error
            importedCount = -1; // Use a special value to indicate DB import
          } else {
            errorMessage = 'Type de fichier non supporté: .$fileExtension';
          }

          // Handle success/error messages after parsing/importing
          if (importedCount > 0) {
            return importedCount; // Return count for success message
          } else if (importedCount == -1) {
            return importedCount; // Return special value for DB import success
          } else if (errorMessage.isNotEmpty) {
            throw Exception(errorMessage); // Throw error for unsupported type
          } else {
            return 0; // Case where parsing succeeded but found 0 valid records
          }
        } catch (e) {
          developer
              .log('Erreur lors du traitement du fichier ${file.name}: $e');
          throw Exception('Erreur traitement ${file.name}: $e'); // Rethrow
        }
      } else {
        // User canceled the picker
        developer.log('Aucun fichier sélectionné.');
        return 0; // Indicate no files selected
      }
    } catch (e) {
      developer.log('Erreur lors de la sélection du fichier: $e');
      throw Exception('Erreur sélection fichier: $e'); // Rethrow
    }
  }

  // --- SQLite Database File Importing (Replacing current DB) ---
  Future<void> _importDatabaseFile(String filePath) async {
    final dbService = _ref.read(databaseServiceProvider);
    try {
      // Close the current database connection
      await dbService.close();

      // Get the path to the app's database
      final dbPath = await getDatabasesPath();
      final appDbPath =
          join(dbPath, 'vtc_app.db'); // Ensure this matches your DB name

      // Copy the imported file over the app's database file
      final importedFile = File(filePath);
      await importedFile.copy(appDbPath);

      developer.log('Base de données remplacée avec succès par: $filePath');

      // Re-initialize the database service to open the new database file
      // Accessing the getter will trigger re-initialization
      await dbService.database;
    } catch (e) {
      developer
          .log('Erreur lors de l\'importation du fichier base de données: $e');
      // Attempt to reopen the original database if replacement failed
      try {
        final dbService = _ref.read(databaseServiceProvider);
        await dbService.database;
      } catch (reopenErr) {
        developer
            .log('Failed to reopen database after import error: $reopenErr');
      }
      throw Exception(
          'Erreur importation DB: $e'); // Rethrow to be caught by main import function
    }
  }

  // --- CSV Parsing and Importing ---
  Future<int> _parseAndImportCsv(Uint8List fileBytes) async {
    final dbService = _ref.read(databaseServiceProvider);
    int importedCount = 0;
    int skippedCount = 0;

    try {
      // Decode bytes to string (assuming UTF-8, adjust if needed)
      final String csvString = utf8.decode(fileBytes);
      final List<List<dynamic>> csvTable =
          const CsvToListConverter().convert(csvString);

      if (csvTable.length < 2) {
        developer.log('Fichier CSV vide ou ne contient que l\'en-tête.');
        return 0; // No data rows
      }

      // Assume header row is present and defines the order
      // TODO: Make header detection more robust? (e.g., check column names)
      final header =
          csvTable[0].map((h) => h.toString().trim().toLowerCase()).toList();
      // Expected header columns (adjust based on _exportData)
      const expectedHeaders = [
        'id',
        'timestamp',
        'latitude',
        'longitude',
        'adresse',
        'kilométrage',
        'type log',
        'session id',
        'course id',
        'est synchronisé'
      ];
      // Simple check if the number of columns matches
      if (header.length != expectedHeaders.length) {
        // More robust check could compare actual names
        developer.log(
            'En-tête CSV invalide. Attendu: ${expectedHeaders.length} colonnes, trouvé: ${header.length}');
        throw Exception('Format CSV invalide (nombre de colonnes incorrect).');
      }

      for (int i = 1; i < csvTable.length; i++) {
        final row = csvTable[i];
        if (row.length != expectedHeaders.length) {
          developer.log(
              'Ligne $i ignorée: nombre de colonnes incorrect (${row.length}).');
          skippedCount++;
          continue; // Skip row if column count doesn't match header
        }

        try {
          // Attempt to parse each field, handle potential errors gracefully
          final timestamp = DateTime.tryParse(row[1].toString());
          final latitude = double.tryParse(row[2].toString());
          final longitude = double.tryParse(row[3].toString());
          final address = row[4]?.toString(); // Allow null
          final mileage = double.tryParse(row[5].toString());
          final logTypeName = row[6]?.toString().toUpperCase();
          final sessionId = row[7]?.toString(); // Allow null
          final tripId = row[8]?.toString(); // Allow null
          final isSyncedInt = int.tryParse(row[9].toString());

          // Basic validation
          if (timestamp == null ||
              latitude == null ||
              longitude == null ||
              mileage == null ||
              logTypeName == null ||
              isSyncedInt == null) {
            developer.log(
                'Ligne $i ignorée: Données invalides ou manquantes (timestamp, lat, lon, mileage, type, isSynced).');
            skippedCount++;
            continue;
          }

          // Convert log type name back to enum
          LogType? logType;
          try {
            // Find enum value matching the name (case-insensitive check might be better)
            logType = LogType.values
                .firstWhere((e) => e.name.toUpperCase() == logTypeName);
          } catch (e) {
            developer
                .log('Ligne $i ignorée: Type de log inconnu "$logTypeName".');
            skippedCount++;
            continue;
          }

          final log = LocationLog(
            // id is auto-increment, don't import it directly unless handling conflicts
            timestamp: timestamp,
            latitude: latitude,
            longitude: longitude,
            address: address?.isNotEmpty == true ? address : null,
            mileage: mileage,
            logType: logType,
            sessionId: sessionId?.isNotEmpty == true ? sessionId : null,
            tripId: tripId?.isNotEmpty == true ? tripId : null,
            isSynced: isSyncedInt == 1, // Convert 0/1 back to bool
          );

          // Insert into database
          // Consider batch insertion for performance with large files
          await dbService.insertLog(log);
          importedCount++;
        } catch (e) {
          developer.log(
              'Erreur lors du traitement de la ligne CSV $i: $e. Ligne: $row');
          skippedCount++;
        }
      }

      developer.log(
          'Importation CSV terminée. Importés: $importedCount, Ignorés: $skippedCount');
    } catch (e) {
      developer.log('Erreur lors de l\'analyse du fichier CSV: $e');
      // Rethrow to be caught by the main import function's catch block
      throw Exception('Erreur analyse CSV: $e');
    }
    return importedCount;
  }

  // --- XLSX Parsing and Importing ---
  Future<int> _parseAndImportXlsx(Uint8List fileBytes) async {
    final dbService = _ref.read(databaseServiceProvider);
    int importedCount = 0;
    int skippedCount = 0;

    try {
      var excel = Excel.decodeBytes(fileBytes);

      if (excel.tables.isEmpty) {
        developer.log('Fichier XLSX vide ou invalide.');
        return 0;
      }

      // Assuming the first sheet contains the data
      String sheetName = excel.tables.keys.first;
      Sheet? sheet = excel.tables[sheetName];

      if (sheet == null || sheet.maxRows <= 1) {
        developer.log('Feuille de calcul vide ou ne contient que l\'en-tête.');
        return 0;
      }

      // Get header row
      final headerRow = sheet.row(0);
      final header = headerRow
          .map((cell) => cell?.value.toString().trim().toLowerCase() ?? '')
          .toList();

      // Expected header columns (adjust based on _exportData)
      const expectedHeaders = [
        'id',
        'timestamp',
        'latitude',
        'longitude',
        'adresse',
        'kilométrage',
        'type log',
        'session id',
        'course id',
        'est synchronisé'
      ];

      if (header.length != expectedHeaders.length) {
        developer.log(
            'En-tête XLSX invalide. Attendu: ${expectedHeaders.length} colonnes, trouvé: ${header.length}');
        throw Exception('Format XLSX invalide (nombre de colonnes incorrect).');
      }

      // Process data rows
      for (int i = 1; i < sheet.maxRows; i++) {
        final row = sheet.row(i);
        if (row.length != expectedHeaders.length) {
          developer.log(
              'Ligne $i ignorée: nombre de colonnes incorrect (${row.length}).');
          skippedCount++;
          continue; // Skip row if column count doesn't match header
        }

        try {
          // Attempt to parse each field, handle potential errors gracefully
          final timestamp = DateTime.tryParse(row[1]?.value.toString() ?? '');
          final latitude = double.tryParse(row[2]?.value.toString() ?? '');
          final longitude = double.tryParse(row[3]?.value.toString() ?? '');
          final address = row[4]?.value?.toString(); // Allow null
          final mileage = double.tryParse(row[5]?.value.toString() ?? '');
          final logTypeName = row[6]?.value?.toString().toUpperCase();
          final sessionId = row[7]?.value?.toString(); // Allow null
          final tripId = row[8]?.value?.toString(); // Allow null
          final isSyncedInt = int.tryParse(row[9]?.value.toString() ?? '');

          // Basic validation
          if (timestamp == null ||
              latitude == null ||
              longitude == null ||
              mileage == null ||
              logTypeName == null ||
              isSyncedInt == null) {
            developer.log(
                'Ligne $i ignorée: Données invalides ou manquantes (timestamp, lat, lon, mileage, type, isSynced).');
            skippedCount++;
            continue;
          }

          // Convert log type name back to enum
          LogType? logType;
          try {
            logType = LogType.values
                .firstWhere((e) => e.name.toUpperCase() == logTypeName);
          } catch (e) {
            developer
                .log('Ligne $i ignorée: Type de log inconnu "$logTypeName".');
            skippedCount++;
            continue;
          }

          final log = LocationLog(
            // id is auto-increment, don't import it directly unless handling conflicts
            timestamp: timestamp,
            latitude: latitude,
            longitude: longitude,
            address: address?.isNotEmpty == true ? address : null,
            mileage: mileage,
            logType: logType,
            sessionId: sessionId?.isNotEmpty == true ? sessionId : null,
            tripId: tripId?.isNotEmpty == true ? tripId : null,
            isSynced: isSyncedInt == 1, // Convert 0/1 back to bool
          );

          // Insert into database
          await dbService.insertLog(log);
          importedCount++;
        } catch (e) {
          developer.log(
              'Erreur lors du traitement de la ligne XLSX $i: $e. Ligne: ${row.map((cell) => cell?.value).toList()}');
          skippedCount++;
        }
      }

      developer.log(
          'Importation XLSX terminée. Importés: $importedCount, Ignorés: $skippedCount');
    } catch (e) {
      developer.log('Erreur lors de l\'analyse du fichier XLSX: $e');
      throw Exception('Éreur analyse XLSX: $e');
    }
    return importedCount;
  }
}
