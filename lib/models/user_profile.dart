import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { user, pgOwner }

extension UserRoleX on UserRole {
  String get label => this == UserRole.user ? 'User' : 'PG Owner';
  String get collectionName => this == UserRole.user ? 'users' : 'owners';
}

enum Gender { male, female, other }

extension GenderX on Gender {
  String get label {
    switch (this) {
      case Gender.male:
        return 'Male';
      case Gender.female:
        return 'Female';
      case Gender.other:
        return 'Other';
    }
  }
}

enum OccupationType { studying, employee }

extension OccupationTypeX on OccupationType {
  String get label => this == OccupationType.studying ? 'Studying' : 'Employee';
}

class UserProfile {
  UserProfile({
    this.uid,
    required this.role,
    required this.name,
    required this.email,
    this.dob,
    this.address = '',
    this.phone = '',
    this.gender,
    this.occupation,
    this.collegeOrSchoolName,
    this.courseOrDegree,
    this.yearOfStudy,
    this.yearsOfExperience,
    this.companyName,
    this.referralSource,
    this.setupCompleted = false,
    this.emailVerified = false,
    this.favouritePgIds = const [],
    String city = '',
  });

  final String? uid;
  final UserRole role;
  final String name;
  final String email;
  final DateTime? dob;
  final String address;
  final String phone;
  final Gender? gender;
  final OccupationType? occupation;

  // Studying fields
  final String? collegeOrSchoolName;
  final String? courseOrDegree;
  final String? yearOfStudy;

  // Employee fields
  final String? yearsOfExperience;
  final String? companyName;

  // Onboarding / setup metadata
  final String? referralSource;
  final bool setupCompleted;
  final bool emailVerified;
  final List<String> favouritePgIds;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'role': role.name,
      'name': name,
      'email': email,
      'dob': dob?.toIso8601String(),
      'address': address,
      'phone': phone,
      'gender': gender?.name,
      'occupation': occupation?.name,
      'collegeOrSchoolName': collegeOrSchoolName,
      'courseOrDegree': courseOrDegree,
      'yearOfStudy': yearOfStudy,
      'yearsOfExperience': yearsOfExperience,
      'companyName': companyName,
      'referralSource': referralSource,
      'setupCompleted': setupCompleted,
      'emailVerified': emailVerified,
      'favouritePgIds': favouritePgIds,
    };
  }

  factory UserProfile.fromMap(
    Map<String, dynamic> map, {
    required UserRole role,
  }) {
    final dobRaw = map['dob'];
    DateTime? dob;
    if (dobRaw is Timestamp) {
      dob = dobRaw.toDate();
    } else if (dobRaw is String) {
      dob = DateTime.tryParse(dobRaw);
    }

    return UserProfile(
      uid: map['uid'] as String?,
      role: role,
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      dob: dob,
      address: (map['address'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      gender: Gender.values.where((g) => g.name == map['gender']).firstOrNull,
      occupation: OccupationType.values
          .where((o) => o.name == map['occupation'])
          .firstOrNull,
      collegeOrSchoolName: map['collegeOrSchoolName'] as String?,
      courseOrDegree: map['courseOrDegree'] as String?,
      yearOfStudy: map['yearOfStudy'] as String?,
      yearsOfExperience: map['yearsOfExperience'] as String?,
      companyName: map['companyName'] as String?,
      referralSource: map['referralSource'] as String?,
      setupCompleted: (map['setupCompleted'] as bool?) ?? false,
      emailVerified: (map['emailVerified'] as bool?) ?? false,
      favouritePgIds: List<String>.from(map['favouritePgIds'] ?? const []),
    );
  }

  UserProfile copyWith({
    String? uid,
    String? name,
    String? address,
    String? phone,
    String? referralSource,
    bool? setupCompleted,
    bool? emailVerified,
    List<String>? favouritePgIds,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      role: role,
      name: name ?? this.name,
      email: email,
      dob: dob,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      gender: gender,
      occupation: occupation,
      collegeOrSchoolName: collegeOrSchoolName,
      courseOrDegree: courseOrDegree,
      yearOfStudy: yearOfStudy,
      yearsOfExperience: yearsOfExperience,
      companyName: companyName,
      referralSource: referralSource ?? this.referralSource,
      setupCompleted: setupCompleted ?? this.setupCompleted,
      emailVerified: emailVerified ?? this.emailVerified,
      favouritePgIds: favouritePgIds ?? this.favouritePgIds,
    );
  }
}
