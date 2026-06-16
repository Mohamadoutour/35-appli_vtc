import 'package:flutter/foundation.dart'; // For @immutable
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart'; // For context, if needed

/// Represents a single financial log entry extracted from a receipt.
/// Can be linked to a LocationLog (a specific trip) or exist independently.
@immutable
class FinancialLog {
  final int? id; // Primary key for SQLite, auto-incremented
  final int? locationLogId; // Foreign key to LocationLog.id, nullable
  final DateTime timestamp; // Date and time of the trip/receipt
  final double advancePrice; // Price shown in advance to the driver
  final double durationMinutes; // Duration of the trip in minutes
  final double distanceKm; // Distance of the trip in kilometers
  final double passengerPrice; // Total price paid by the passenger
  final double netRevenue; // Net revenue for the driver (including tips)
  final double uberCommission; // Amount taken by Uber as commission
  final String? receiptPhotoPath; // Path to the source screenshot/photo

  const FinancialLog({
    this.id,
    this.locationLogId,
    required this.timestamp,
    required this.advancePrice,
    required this.durationMinutes,
    required this.distanceKm,
    required this.passengerPrice,
    required this.netRevenue,
    required this.uberCommission,
    this.receiptPhotoPath,
  });

  /// Converts a FinancialLog instance into a Map suitable for sqflite.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'locationLogId': locationLogId,
      'timestamp': timestamp.toIso8601String(), // Store as ISO 8601 string
      'advancePrice': advancePrice,
      'durationMinutes': durationMinutes,
      'distanceKm': distanceKm,
      'passengerPrice': passengerPrice,
      'netRevenue': netRevenue,
      'uberCommission': uberCommission,
      'receiptPhotoPath': receiptPhotoPath,
    };
  }

  /// Creates a FinancialLog instance from a Map retrieved from sqflite.
  factory FinancialLog.fromMap(Map<String, dynamic> map) {
    return FinancialLog(
      id: map['id'] as int?,
      locationLogId: map['locationLogId'] as int?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      advancePrice: map['advancePrice'] as double,
      durationMinutes: map['durationMinutes'] as double,
      distanceKm: map['distanceKm'] as double,
      passengerPrice: map['passengerPrice'] as double,
      netRevenue: map['netRevenue'] as double,
      uberCommission: map['uberCommission'] as double,
      receiptPhotoPath: map['receiptPhotoPath'] as String?,
    );
  }

  /// Creates a copy of this FinancialLog instance with potentially updated fields.
  FinancialLog copyWith({
    int? id,
    int? locationLogId,
    DateTime? timestamp,
    double? advancePrice,
    double? durationMinutes,
    double? distanceKm,
    double? passengerPrice,
    double? netRevenue,
    double? uberCommission,
    String? receiptPhotoPath,
  }) {
    return FinancialLog(
      id: id ?? this.id,
      locationLogId: locationLogId ?? this.locationLogId,
      timestamp: timestamp ?? this.timestamp,
      advancePrice: advancePrice ?? this.advancePrice,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      distanceKm: distanceKm ?? this.distanceKm,
      passengerPrice: passengerPrice ?? this.passengerPrice,
      netRevenue: netRevenue ?? this.netRevenue,
      uberCommission: uberCommission ?? this.uberCommission,
      receiptPhotoPath: receiptPhotoPath ?? this.receiptPhotoPath,
    );
  }
}
