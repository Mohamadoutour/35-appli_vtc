import 'package:flutter/material.dart';
import 'dart:io'; // Import for File
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:vtc_geoloc_v0_0/core/models/financial_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart'; // For databaseService
import 'package:fl_chart/fl_chart.dart'; // For charts

// Provider for financial logs (all logs for now, can add filters later)
final financialLogsProvider = FutureProvider<List<FinancialLog>>((ref) async {
  final dbService = ref.read(databaseServiceProvider);
  return await dbService.getAllFinancialLogs();
});

class FinancialAnalysisScreen extends ConsumerWidget {
  const FinancialAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final financialLogsAsyncValue = ref.watch(financialLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analyse Financière des Courses'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser les données',
            onPressed: () =>
                ref.invalidate(financialLogsProvider), // Refresh data
          ),
        ],
      ),
      body: financialLogsAsyncValue.when(
        data: (logs) {
          if (logs.isEmpty) {
            return const Center(
                child: Text(
                    'Aucune donnée financière trouvée. Importez des reçus !'));
          }

          // --- Calculations for Aggregates ---
          double totalRevenue = 0;
          double totalCommission = 0;
          int totalTrips = logs.length;

          for (var log in logs) {
            totalRevenue += log.netRevenue;
            totalCommission += log.uberCommission;
          }

          double averageNetRevenuePerTrip =
              totalTrips > 0 ? totalRevenue / totalTrips : 0;

          // --- Data for Charts ---
          // Example: Revenue over time (daily)
          Map<String, double> dailyRevenue = {};
          for (var log in logs) {
            final dateKey = DateFormat('yyyy-MM-dd').format(log.timestamp);
            dailyRevenue.update(dateKey, (value) => value + log.netRevenue,
                ifAbsent: () => log.netRevenue);
          }
          final sortedDailyRevenue = dailyRevenue.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));

          // Example: Revenue vs Commission distribution
          final List<PieChartSectionData> pieChartSections = [
            PieChartSectionData(
              color: Colors.green,
              value: totalRevenue,
              title: 'Revenu Net',
              radius: 50,
              titleStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
            PieChartSectionData(
              color: Colors.red,
              value: totalCommission,
              title: 'Commission Uber',
              radius: 50,
              titleStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
          ];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- Aggregates Overview ---
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Vue d\'ensemble',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const Divider(),
                        _buildInfoRow('Revenu Total Net:',
                            '${totalRevenue.toStringAsFixed(2)} €'),
                        _buildInfoRow('Commission Uber Totale:',
                            '${totalCommission.toStringAsFixed(2)} €'),
                        _buildInfoRow(
                            'Nombre de Courses Analysées:', '$totalTrips'),
                        _buildInfoRow('Revenu Net Moyen par Course:',
                            '${averageNetRevenuePerTrip.toStringAsFixed(2)} €'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // --- Charts Section ---
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Graphiques',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const Divider(),
                        const SizedBox(height: 20),
                        // Pie Chart: Revenue vs Commission
                        SizedBox(
                          height: 200,
                          child: PieChart(
                            PieChartData(
                              sections: pieChartSections,
                              centerSpaceRadius: 40,
                              sectionsSpace: 2,
                              borderData: FlBorderData(show: false),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Line Chart: Daily Revenue (simplified for now)
                        AspectRatio(
                          aspectRatio: 1.7,
                          child: LineChart(
                            LineChartData(
                              gridData: FlGridData(show: false),
                              titlesData: FlTitlesData(show: false),
                              borderData: FlBorderData(
                                  show: true,
                                  border: Border.all(
                                      color: const Color(0xff37434d),
                                      width: 1)),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: sortedDailyRevenue
                                      .asMap()
                                      .entries
                                      .map((entry) {
                                    return FlSpot(entry.key.toDouble(),
                                        entry.value.value);
                                  }).toList(),
                                  isCurved: true,
                                  color: Colors.blue,
                                  barWidth: 3,
                                  isStrokeCapRound: true,
                                  dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(show: false),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // --- Detailed List of Financial Logs ---
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Détail des Courses Financières',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const Divider(),
                        ListView.builder(
                          shrinkWrap: true, // Important for nested ListView
                          physics:
                              const NeverScrollableScrollPhysics(), // Disable scrolling for nested ListView
                          itemCount: logs.length,
                          itemBuilder: (context, index) {
                            final log = logs[index];
                            return ListTile(
                              title: Text(
                                  'Course du ${DateFormat('dd/MM/yyyy HH:mm').format(log.timestamp)}'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      'Revenu Net: ${log.netRevenue.toStringAsFixed(2)} €'),
                                  Text(
                                      'Commission Uber: ${log.uberCommission.toStringAsFixed(2)} €'),
                                  Text(
                                      'Distance: ${log.distanceKm.toStringAsFixed(1)} km'),
                                  Text(
                                      'Durée: ${log.durationMinutes.toStringAsFixed(0)} min'),
                                  if (log.receiptPhotoPath != null &&
                                      log.receiptPhotoPath!.isNotEmpty)
                                    Text(
                                        'Photo Reçu: ${log.receiptPhotoPath!.split('/').last}',
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () {
                                  // TODO: Show full details dialog for FinancialLog
                                  _showFinancialLogDetailsDialog(context, log);
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
                'Erreur lors du chargement des données financières:\n$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red)),
          ),
        ),
      ),
    );
  }

  // Helper for info rows
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  // TODO: Implement a dialog to show full financial log details
  void _showFinancialLogDetailsDialog(BuildContext context, FinancialLog log) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Détails de la Course Financière'),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                _buildDetailRow('Date & Heure:',
                    DateFormat('dd/MM/yyyy HH:mm').format(log.timestamp)),
                _buildDetailRow('Prix affiché à l\'avance:',
                    '${log.advancePrice.toStringAsFixed(2)} €'),
                _buildDetailRow(
                    'Durée:', '${log.durationMinutes.toStringAsFixed(0)} min'),
                _buildDetailRow(
                    'Distance:', '${log.distanceKm.toStringAsFixed(1)} km'),
                _buildDetailRow('Prix Passager:',
                    '${log.passengerPrice.toStringAsFixed(2)} €'),
                _buildDetailRow('Revenu Net Chauffeur:',
                    '${log.netRevenue.toStringAsFixed(2)} €'),
                _buildDetailRow('Commission Uber:',
                    '${log.uberCommission.toStringAsFixed(2)} €'),
                if (log.locationLogId != null)
                  _buildDetailRow(
                      'ID Log Localisation:', '${log.locationLogId}'),
                if (log.receiptPhotoPath != null &&
                    log.receiptPhotoPath!.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      Text('Photo Reçu:',
                          style: Theme.of(dialogContext).textTheme.titleMedium),
                      const SizedBox(height: 5),
                      Image.file(
                        File(log.receiptPhotoPath!),
                        height: 150,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Text(
                                'Impossible de charger la photo du reçu.'),
                      ),
                    ],
                  ),
              ],
            ),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value),
        ],
      ),
    );
  }
}
