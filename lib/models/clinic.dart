import 'package:clinicflow/models/palette.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

class ClinicSearchArea {
  final String label;
  final LatLng center;
  final double radiusKm;

  const ClinicSearchArea({
    required this.label,
    required this.center,
    this.radiusKm = 5.0,
  });

  ClinicSearchArea copyWith({
    String? label,
    LatLng? center,
    double? radiusKm,
  }) {
    return ClinicSearchArea(
      label: label ?? this.label,
      center: center ?? this.center,
      radiusKm: radiusKm ?? this.radiusKm,
    );
  }
}

class Clinic {
  final String id;
  final String name;
  final String specialty;
  final double rating;
  final int reviewCount;
  final String hoursStatus;
  final String doctorName;
  final String address;
  final String phone;
  final String email;
  final LatLng location;
  final String adminEmail;
  final List<String> staffEmails;

  const Clinic({
    required this.id,
    required this.name,
    required this.specialty,
    required this.rating,
    required this.reviewCount,
    required this.hoursStatus,
    required this.doctorName,
    required this.address,
    required this.phone,
    required this.email,
    required this.location,
    this.adminEmail = '',
    this.staffEmails = const [],
  });

  double distanceKmFrom(LatLng origin) {
    const distance = Distance();
    return distance.as(LengthUnit.Kilometer, origin, location);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'specialty': specialty,
      'rating': rating,
      'reviewCount': reviewCount,
      'hoursStatus': hoursStatus,
      'doctorName': doctorName,
      'address': address,
      'phone': phone,
      'email': email,
      'lat': location.latitude,
      'lng': location.longitude,
      'adminEmail': adminEmail.toLowerCase().trim(),
      'staffEmails': staffEmails.map((e) => e.toLowerCase().trim()).toList(),
    };
  }

  factory Clinic.fromMap(Map<String, dynamic> map, {String? docId}) {
    final lat = (map['lat'] as num?)?.toDouble() ?? 45.4145;
    final lng = (map['lng'] as num?)?.toDouble() ?? -75.6950;
    return Clinic(
      id: docId ?? map['id'] ?? '',
      name: map['name'] ?? '',
      specialty: map['specialty'] ?? 'General practice',
      rating: (map['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
      hoursStatus: map['hoursStatus'] ?? 'Mon–Fri · 08:00–18:00',
      doctorName: map['doctorName'] ?? '',
      address: map['address'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      location: LatLng(lat, lng),
      adminEmail: (map['adminEmail'] ?? '').toString().toLowerCase().trim(),
      staffEmails: (map['staffEmails'] as List<dynamic>?)
              ?.map((e) => e.toString().toLowerCase().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
    );
  }

  Clinic copyWith({
    String? id,
    String? name,
    String? specialty,
    double? rating,
    int? reviewCount,
    String? hoursStatus,
    String? doctorName,
    String? address,
    String? phone,
    String? email,
    LatLng? location,
    String? adminEmail,
    List<String>? staffEmails,
  }) {
    return Clinic(
      id: id ?? this.id,
      name: name ?? this.name,
      specialty: specialty ?? this.specialty,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      hoursStatus: hoursStatus ?? this.hoursStatus,
      doctorName: doctorName ?? this.doctorName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      location: location ?? this.location,
      adminEmail: adminEmail ?? this.adminEmail,
      staffEmails: staffEmails ?? this.staffEmails,
    );
  }
}

const LatLng uOttawaCampusLocation = LatLng(45.4231, -75.6831);

const List<ClinicSearchArea> presetSearchAreas = [
  ClinicSearchArea(
    label: 'University of Ottawa Campus',
    center: uOttawaCampusLocation,
    radiusKm: 25.0,
  ),
  ClinicSearchArea(
    label: 'Centretown, Ottawa',
    center: LatLng(45.4145, -75.6950),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'The Glebe, Ottawa',
    center: LatLng(45.3985, -75.6885),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'ByWard Market, Ottawa',
    center: LatLng(45.4285, -75.6925),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'Westboro, Ottawa',
    center: LatLng(45.3945, -75.7525),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'All of Ottawa',
    center: LatLng(45.36, -75.72),
    radiusKm: 25.0,
  ),
  ClinicSearchArea(
    label: 'Kanata, Ottawa',
    center: LatLng(45.3088, -75.8987),
    radiusKm: 6.0,
  ),
  ClinicSearchArea(
    label: 'Orléans, Ottawa',
    center: LatLng(45.47, -75.515),
    radiusKm: 6.0,
  ),
  ClinicSearchArea(
    label: 'Barrhaven, Ottawa',
    center: LatLng(45.276, -75.748),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'Nepean, Ottawa',
    center: LatLng(45.348, -75.74),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'Alta Vista, Ottawa',
    center: LatLng(45.393, -75.65),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'Vanier, Ottawa',
    center: LatLng(45.438, -75.666),
    radiusKm: 4.0,
  ),
  ClinicSearchArea(
    label: 'Hintonburg, Ottawa',
    center: LatLng(45.403, -75.725),
    radiusKm: 4.0,
  ),
  ClinicSearchArea(
    label: 'Stittsville, Ottawa',
    center: LatLng(45.26, -75.922),
    radiusKm: 5.0,
  ),
  ClinicSearchArea(
    label: 'Riverside South, Ottawa',
    center: LatLng(45.269, -75.688),
    radiusKm: 5.0,
  ),
];

const List<Clinic> sampleClinics = [];

/// Helper to build a `CircleMarker` list for `flutter_map` matching the radius in km.
List<CircleMarker> buildRadiusCircles({
  required LatLng center,
  required double radiusKm,
  required ColorPalette palette,
}) {
  return [
    CircleMarker(
      point: center,
      radius: radiusKm * 1000,
      useRadiusInMeter: true,
      color: Colors.blue.withAlpha(75),
      borderColor: Colors.blue.withAlpha(210),
      borderStrokeWidth: 2.5,
    ),
  ];
}
