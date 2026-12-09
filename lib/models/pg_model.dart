import 'dart:math' as math;

class PgModel {
  const PgModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.contact,
    required this.address,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.rentMin,
    required this.rentMax,
    required this.gender,
    required this.sharingTypes,
    required this.isAc,
    required this.hasFood,
    required this.features,
    required this.photos,
    this.favouriteCount = 0,
  });

  final String id;
  final String ownerId;
  final String name;
  final String contact;
  final String address;
  final String city;
  final double latitude;
  final double longitude;
  final int rentMin;
  final int rentMax;
  final String gender; // Boys | Girls | Unisex
  final List<int> sharingTypes; // [1, 2, 3, 4]
  final bool isAc;
  final bool hasFood;
  final List<String> features;
  final List<String> photos;
  final int favouriteCount;

  String get rentRangeLabel => 'Rs. $rentMin - Rs. $rentMax';

  double distanceKmFrom(double lat, double lng) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(latitude - lat);
    final dLng = _degToRad(longitude - lng);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat)) *
            math.cos(_degToRad(latitude)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'name': name,
      'contact': contact,
      'address': address,
      'city': city,
      'latitude': latitude,
      'longitude': longitude,
      'rentMin': rentMin,
      'rentMax': rentMax,
      'gender': gender,
      'sharingTypes': sharingTypes,
      'isAc': isAc,
      'hasFood': hasFood,
      'features': features,
      'photos': photos,
      'favouriteCount': favouriteCount,
    };
  }

  factory PgModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return PgModel(
      id: docId ?? (map['id'] as String? ?? ''),
      ownerId: (map['ownerId'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      contact: (map['contact'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      city: (map['city'] as String?) ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 13.0827,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 80.2707,
      rentMin: (map['rentMin'] as num?)?.toInt() ?? 0,
      rentMax: (map['rentMax'] as num?)?.toInt() ?? 0,
      gender: (map['gender'] as String?) ?? 'Unisex',
      sharingTypes: List<int>.from(map['sharingTypes'] ?? const [2, 3]),
      isAc: (map['isAc'] as bool?) ?? false,
      hasFood: (map['hasFood'] as bool?) ?? true,
      features: List<String>.from(map['features'] ?? const []),
      photos: List<String>.from(map['photos'] ?? const []),
      favouriteCount: (map['favouriteCount'] as num?)?.toInt() ?? 0,
    );
  }
}
