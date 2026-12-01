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

const List<ClinicSearchArea> presetSearchAreas = [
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
];

const List<Clinic> sampleClinics = [
  Clinic(
    id: 'cl-1',
    name: 'Bank Street Family Clinic',
    specialty: 'General practice',
    rating: 4.8,
    reviewCount: 124,
    hoursStatus: 'Mon–Fri · 08:00–18:00',
    doctorName: 'Dr Maya Patel - Lead GP',
    address: '240 Bank Street, Ottawa, ON',
    phone: '613-555-0148',
    email: 'hello@bankstreetclinic.example',
    location: LatLng(45.4162, -75.6962),
  ),
  Clinic(
    id: 'cl-2',
    name: 'Elgin Health Centre',
    specialty: 'Physiotherapy',
    rating: 4.6,
    reviewCount: 89,
    hoursStatus: 'Mon–Fri · 08:00–19:00',
    doctorName: 'Dr Liam O\'Connor - Lead PT',
    address: '150 Elgin Street, Ottawa, ON',
    phone: '613-555-0192',
    email: 'care@elginhealth.example',
    location: LatLng(45.4198, -75.6915),
  ),
  Clinic(
    id: 'cl-3',
    name: 'Glebe Dental Studio',
    specialty: 'Dental',
    rating: 4.9,
    reviewCount: 203,
    hoursStatus: 'Mon–Fri · 08:00–17:30',
    doctorName: 'Dr Hannah Kim - DDS',
    address: '785 Bank Street, Ottawa, ON',
    phone: '613-555-0174',
    email: 'desk@glebedental.example',
    location: LatLng(45.3992, -75.6894),
  ),
  Clinic(
    id: 'cl-4',
    name: 'Rideau Paediatric Care',
    specialty: 'Paediatrics',
    rating: 4.7,
    reviewCount: 76,
    hoursStatus: 'Mon–Fri · 08:00–18:30',
    doctorName: 'Dr Samira Haddad - MD',
    address: '95 Rideau Street, Ottawa, ON',
    phone: '613-555-0131',
    email: 'info@rideaupaeds.example',
    location: LatLng(45.4265, -75.6910),
  ),
  Clinic(
    id: 'cl-5',
    name: 'Somerset Dermatology',
    specialty: 'Dermatology',
    rating: 4.5,
    reviewCount: 64,
    hoursStatus: 'Mon–Fri · 08:00–17:00',
    doctorName: 'Dr Noah Tremblay - MD',
    address: '310 Somerset Street W, Ottawa, ON',
    phone: '613-555-0166',
    email: 'appointments@somersetderm.example',
    location: LatLng(45.4112, -75.7020),
  ),
  Clinic(
    id: 'cl-6',
    name: 'Richmond Road Clinic',
    specialty: 'General practice',
    rating: 4.4,
    reviewCount: 52,
    hoursStatus: 'Mon–Fri · 08:00–18:00',
    doctorName: 'Dr Claire Bouchard - MD',
    address: '3420 Richmond Road, Ottawa, ON',
    phone: '613-555-0188',
    email: 'contact@richmondclinic.example',
    location: LatLng(45.3625, -75.7985),
  ),
];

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
