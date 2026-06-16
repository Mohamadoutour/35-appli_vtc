import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart'; // Import LocationLog and LogType

// Helper to format DateTime
String formatDateTime(DateTime dt) {
  return DateFormat('dd/MM/yyyy HH:mm:ss').format(dt);
}

// Helper to get readable log type name
String getLogTypeName(LogType logType) {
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

// Helper to get an icon based on log type
IconData getLogIcon(LogType logType) {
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
