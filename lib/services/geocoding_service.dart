import 'dart:convert';

import 'package:clinicflow/services/http_get_stub.dart'
    if (dart.library.html) 'package:clinicflow/services/http_get_web.dart'
    if (dart.library.io) 'package:clinicflow/services/http_get_io.dart';
import 'package:latlong2/latlong.dart';

class AddressSuggestion {
  final String displayName;
  final LatLng location;

  const AddressSuggestion({
    required this.displayName,
    required this.location,
  });
}

class GeocodingService {
  /// Searches OpenStreetMap Nominatim for matching addresses and returns
  /// verified coordinates for each result.
  static Future<List<AddressSuggestion>> searchAddress(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];

    final encoded = Uri.encodeQueryComponent(trimmed);
    final url = 'https://nominatim.openstreetmap.org/search?format=json&limit=5&addressdetails=1&q=$encoded';

    final body = await platformHttpGet(url);
    if (body == null || body.isEmpty) return const [];

    try {
      final decoded = jsonDecode(body);
      if (decoded is! List) return const [];

      final results = <AddressSuggestion>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final displayName = item['display_name']?.toString() ?? '';
        final lat = double.tryParse(item['lat']?.toString() ?? '');
        final lon = double.tryParse(item['lon']?.toString() ?? '');
        if (displayName.isNotEmpty && lat != null && lon != null) {
          results.add(AddressSuggestion(
            displayName: displayName,
            location: LatLng(lat, lon),
          ));
        }
      }
      return results;
    } catch (_) {
      return const [];
    }
  }
}
