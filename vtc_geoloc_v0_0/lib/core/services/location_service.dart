import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:developer' as developer; // For logging

/// A data class to hold both position and address information.
class LocationData {
  final Position position;
  final String? address; // Address can be null if geocoding fails

  LocationData({required this.position, this.address});

  @override
  String toString() {
    return 'LocationData(lat: ${position.latitude}, lon: ${position.longitude}, address: $address)';
  }
}

/// Service responsible for handling location fetching and geocoding.
class LocationService {
  /// Checks location services status and permissions.
  /// Returns true if permission is granted, false otherwise.
  /// Throws exceptions for critical errors (e.g., service disabled permanently).
  Future<bool> _handlePermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled don't continue
      // accessing the position and request users of the
      // App to enable the location services.
      developer.log('Location services are disabled.');
      // Optionally, prompt user to enable services via Geolocator.openLocationSettings()
      // For now, just return false or throw an exception
      throw Exception('Location services are disabled.');
      // return false;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied, next time you could try
        // requesting permissions again (this is also where
        // Android's shouldShowRequestPermissionRationale
        // returned true. According to Android guidelines
        // your App should show an explanatory UI now.
        developer.log('Location permissions are denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever, handle appropriately.
      developer.log(
          'Location permissions are permanently denied, we cannot request permissions.');
      // Optionally, prompt user to go to settings via Geolocator.openAppSettings()
      throw Exception('Location permissions are permanently denied.');
      // return false;
    }

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    return true;
  }

  /// Fetches the current device position.
  /// Handles permissions internally.
  /// Throws exceptions if permissions are denied or services disabled.
  Future<Position> getCurrentPosition() async {
    final hasPermission = await _handlePermission();
    if (!hasPermission) {
      throw Exception('Location permission not granted.');
    }

    try {
      // desiredAccuracy: LocationAccuracy.high is more battery intensive
      return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium);
    } catch (e) {
      developer.log('Error getting current position: $e');
      throw Exception('Failed to get current location: $e');
    }
  }

  /// Converts geographic coordinates (latitude, longitude) into a human-readable address.
  /// Returns the formatted address string or null if an error occurs.
  Future<String?> getAddressFromCoordinates(
      double latitude, double longitude) async {
    try {
      // Note: Consider setting localeIdentifier for specific language results
      List<Placemark> placemarks =
          await placemarkFromCoordinates(latitude, longitude);

      if (placemarks.isNotEmpty) {
        final Placemark place = placemarks[0];
        // Construct a formatted address string
        // Example: "1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA"
        // Adjust formatting as needed
        return "${place.street}, ${place.locality}, ${place.postalCode}, ${place.country}";
      } else {
        developer.log('No placemarks found for coordinates.');
        return null;
      }
    } catch (e) {
      developer.log('Error during reverse geocoding: $e');
      return null; // Return null on error
    }
  }

  /// Fetches the current location (position and address).
  /// Returns a LocationData object or throws an exception on failure.
  Future<LocationData> getCurrentLocationData() async {
    try {
      final position = await getCurrentPosition();
      final address = await getAddressFromCoordinates(
          position.latitude, position.longitude);
      return LocationData(position: position, address: address);
    } catch (e) {
      developer.log('Error getting location data: $e');
      // Re-throw the exception to be handled by the caller
      throw Exception('Failed to get location data: $e');
    }
  }
}
