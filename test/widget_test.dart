import 'package:flutter_test/flutter_test.dart';
import 'package:paynguest/models/pg_model.dart';
import 'package:paynguest/models/user_profile.dart';

void main() {
  test('UserProfile serializes and deserializes cleanly', () {
    final profile = UserProfile(
      uid: 'u123',
      role: UserRole.user,
      name: 'Sanjay',
      email: 'sanjay@example.com',
      phone: '9876543210',
      gender: Gender.male,
      occupation: OccupationType.studying,
      collegeOrSchoolName: 'Anna University',
      courseOrDegree: 'B.E',
      yearOfStudy: '3rd Year',
      emailVerified: true,
    );

    final map = profile.toMap();
    final restored = UserProfile.fromMap(map, role: UserRole.user);

    expect(restored.uid, 'u123');
    expect(restored.name, 'Sanjay');
    expect(restored.role, UserRole.user);
    expect(restored.emailVerified, true);
    expect(restored.collegeOrSchoolName, 'Anna University');
  });

  test('PgModel calculates distance and rent range', () {
    const pg = PgModel(
      id: 'pg1',
      ownerId: 'o1',
      name: 'Comfort PG',
      contact: '9876543210',
      address: 'Chennai',
      city: 'Chennai',
      latitude: 13.0827,
      longitude: 80.2707,
      rentMin: 8000,
      rentMax: 10000,
      gender: 'Boys',
      sharingTypes: [2, 3],
      isAc: true,
      hasFood: true,
      features: ['WiFi'],
      photos: [],
    );

    expect(pg.rentRangeLabel, 'Rs. 8000 - Rs. 10000');
    expect(pg.distanceKmFrom(13.0827, 80.2707), 0.0);
  });
}
