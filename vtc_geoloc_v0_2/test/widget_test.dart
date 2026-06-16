// This is a basic Flutter widget test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vtc_geoloc_v0_0/main.dart'; // Imports VtcApp
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/screens/tracking_screen.dart'; // Import TrackingScreen

void main() {
  testWidgets('TrackingScreen initial state smoke test',
      (WidgetTester tester) async {
    // Build our app (VtcApp) and trigger a frame.
    await tester.pumpWidget(const VtcApp());

    // Verify that the TrackingScreen is displayed.
    expect(find.byType(TrackingScreen), findsOneWidget);

    // Verify the initial state indicator is "HORS SERVICE".
    expect(find.text('HORS SERVICE'), findsOneWidget);

    // Verify the initial action button is "DÉMARRER SERVICE".
    expect(find.widgetWithText(ElevatedButton, 'DÉMARRER SERVICE'),
        findsOneWidget);

    // Verify the location text starts with "Fetching location...".
    expect(find.text('Fetching location...'), findsOneWidget);

    // Example: Verify no "End Trip" button initially
    expect(
        find.widgetWithText(ElevatedButton, 'DÉPOSER CLIENT / FIN DE COURSE'),
        findsNothing);
  });
}
