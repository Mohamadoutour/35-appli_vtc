import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';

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
