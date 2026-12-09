import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../models/pg_model.dart';
import '../models/user_profile.dart';
import '../services/analytics_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/pg_cache_service.dart';
import '../services/sqz_codec.dart';
import '../services/write_queue_service.dart';

class AppStateProvider extends ChangeNotifier {
  static const String _settingsBoxName = 'app_settings_box';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Box<dynamic>? _settingsBox;

  bool _splashCompleted = false;
  bool _onboardingCompleted = false;
  bool _isAuthenticated = false;
  bool _isEmailVerified = false;
  bool _needsProfileCompletion = false;
  String? _referralSource;
  bool _permissionsGranted = false;
  bool _setupCompleted = false;
  UserRole _selectedRole = UserRole.user;
  UserProfile? _userProfile;
  ThemeMode _themeMode = ThemeMode.system;
  int _cardColumns = 2; // 1 = Large single card, 2 = 2 cards per row

  // Location & PG data
  double? _currentLat;
  double? _currentLng;
  String _currentLocationName = 'Detecting location...';
  bool _isLoadingLocation = false;

  List<PgModel> _pgList = [];
  DocumentSnapshot? _lastPgDoc;
  bool _hasMorePgs = true;
  bool _isLoadingPgs = false;
  final Set<String> _comparePgIds = {};

  List<PgModel> _ownerPgs = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ownerPgsSub;

  bool get splashCompleted => _splashCompleted;
  bool get onboardingCompleted => _onboardingCompleted;
  bool get isAuthenticated => _isAuthenticated;
  bool get isEmailVerified => _isEmailVerified;
  bool get needsProfileCompletion => _needsProfileCompletion;
  String? get referralSource => _referralSource;
  bool get permissionsGranted => _permissionsGranted;
  bool get setupCompleted => _setupCompleted;
  UserRole get selectedRole => _selectedRole;
  UserProfile? get userProfile => _userProfile;
  ThemeMode get themeMode => _themeMode;
  int get cardColumns => _cardColumns;

  double? get currentLat => _currentLat;
  double? get currentLng => _currentLng;
  String get currentLocationName => _currentLocationName;
  bool get isLoadingLocation => _isLoadingLocation;

  List<PgModel> get pgList => _pgList;
  bool get hasMorePgs => _hasMorePgs;
  bool get isLoadingPgs => _isLoadingPgs;
  Set<String> get comparePgIds => _comparePgIds;
  List<PgModel> get ownerPgs => List.unmodifiable(_ownerPgs);
  PgModel? get ownerPg => _ownerPgs.isNotEmpty ? _ownerPgs.first : null;

  List<PgModel> get nearbyPgs {
    if (_currentLat == null || _currentLng == null) return _pgList;
    final withDist =
        _pgList
            .map(
              (pg) =>
                  (pg: pg, dist: pg.distanceKmFrom(_currentLat!, _currentLng!)),
            )
            .toList()
          ..sort((a, b) => a.dist.compareTo(b.dist));
    final withinRadius = withDist
        .where((e) => e.dist <= 25.0)
        .map((e) => e.pg)
        .toList();
    return withinRadius.isNotEmpty
        ? withinRadius
        : withDist.map((e) => e.pg).toList();
  }

  List<PgModel> get favouritePgs {
    final favIds = _userProfile?.favouritePgIds ?? const [];
    return _pgList.where((pg) => favIds.contains(pg.id)).toList();
  }

  List<String> _quotes = const [
    'Beautiful beginning',
    'Home starts here',
    'Stay consistent daily',
  ];

  String get dailyMotivationalQuote {
    final dayOfYear = DateTime.now()
        .difference(DateTime(DateTime.now().year))
        .inDays;
    return _quotes[dayOfYear % _quotes.length];
  }

  Future<void> _loadQuotes() async {
    try {
      final raw = await rootBundle.loadString('assets/paynguest_quotes.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['quotes'] as List<dynamic>? ?? [])
          .map((e) => (e as Map<String, dynamic>)['quote'] as String? ?? '')
          .where((q) => q.isNotEmpty)
          .toList();
      if (list.isNotEmpty) {
        _quotes = list;
      }
    } catch (_) {}
  }

  Future<void> init() async {
    await _loadQuotes();
    _settingsBox = await Hive.openBox(_settingsBoxName);
    _onboardingCompleted =
        (_settingsBox?.get('onboardingCompleted') as bool?) ?? false;
    _permissionsGranted =
        (_settingsBox?.get('permissionsGranted') as bool?) ?? false;

    final themeName = _settingsBox?.get('themeMode') as String?;
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeName,
      orElse: () => ThemeMode.system,
    );
    _cardColumns = (_settingsBox?.get('cardColumns') as int?) ?? 1;

    await HomeWidgetService.instance.updateWidget(
      quote: dailyMotivationalQuote,
    );
    await NotificationService.instance.scheduleDailyQuoteNotification(
      dailyMotivationalQuote,
    );

    await restoreSession();
  }

  Future<void> restoreSession() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      await user.reload();
    } catch (_) {}

    final refreshed = _auth.currentUser;
    if (refreshed == null) return;

    final savedRoleName = _settingsBox?.get('lastRole') as String?;
    final preferredRole = UserRole.values.firstWhere(
      (r) => r.name == savedRoleName,
      orElse: () => UserRole.user,
    );

    DocumentSnapshot<Map<String, dynamic>>? doc;
    UserRole resolvedRole = preferredRole;

    doc = await _firestore
        .collection(preferredRole.collectionName)
        .doc(refreshed.uid)
        .get();

    if (!doc.exists) {
      final otherRole = preferredRole == UserRole.user
          ? UserRole.pgOwner
          : UserRole.user;
      final otherDoc = await _firestore
          .collection(otherRole.collectionName)
          .doc(refreshed.uid)
          .get();
      if (otherDoc.exists) {
        doc = otherDoc;
        resolvedRole = otherRole;
      }
    }

    if (doc.exists && doc.data() != null) {
      final profile = UserProfile.fromMap(doc.data()!, role: resolvedRole);
      _selectedRole = resolvedRole;
      _userProfile = profile;
      _isAuthenticated = true;
      _isEmailVerified = refreshed.emailVerified || profile.emailVerified;
      _referralSource = profile.referralSource;
      _setupCompleted = profile.setupCompleted;

      await AnalyticsService.instance.setUser(
        uid: refreshed.uid,
        role: resolvedRole.name,
      );

      if (_isEmailVerified && !profile.emailVerified) {
        await WriteQueueService.instance.enqueue(
          collection: resolvedRole.collectionName,
          docId: refreshed.uid,
          operation: 'update',
          data: {'emailVerified': true},
        );
      }

      if (_setupCompleted) {
        if (resolvedRole == UserRole.pgOwner) {
          await loadOwnerPg(refreshed.uid);
        } else {
          await NotificationService.instance.subscribeToAllUsers();
          await Future.wait([loadPgsPage(), detectCurrentLocation()]);
        }
      }
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _settingsBox?.put('themeMode', mode.name);
    await AnalyticsService.instance.logEvent(
      'theme_changed',
      parameters: {'theme_mode': mode.name},
    );
    notifyListeners();
  }

  Future<void> setCardColumns(int columns) async {
    _cardColumns = columns.clamp(1, 2);
    await _settingsBox?.put('cardColumns', _cardColumns);
    await AnalyticsService.instance.logEvent(
      'card_columns_changed',
      parameters: {'columns': _cardColumns},
    );
    notifyListeners();
  }

  void completeSplash() {
    if (_splashCompleted) return;
    _splashCompleted = true;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingCompleted = true;
    await _settingsBox?.put('onboardingCompleted', true);
    await AnalyticsService.instance.logButtonTap('onboarding_complete');
    notifyListeners();
  }

  void setRole(UserRole role) {
    _selectedRole = role;
    notifyListeners();
  }

  Future<void> signIn({required String email, required String password}) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw Exception('Sign in failed. Please try again.');
    }

    UserRole? resolvedRole;
    DocumentSnapshot<Map<String, dynamic>>? doc;

    final userDoc = await _firestore
        .collection(UserRole.user.collectionName)
        .doc(user.uid)
        .get();
    if (userDoc.exists && userDoc.data() != null) {
      resolvedRole = UserRole.user;
      doc = userDoc;
    } else {
      final ownerDoc = await _firestore
          .collection(UserRole.pgOwner.collectionName)
          .doc(user.uid)
          .get();
      if (ownerDoc.exists && ownerDoc.data() != null) {
        resolvedRole = UserRole.pgOwner;
        doc = ownerDoc;
      }
    }

    if (resolvedRole == null || doc == null || doc.data() == null) {
      await _auth.signOut();
      throw Exception(
        'No account profile found for this email. Please sign up.',
      );
    }

    final role = resolvedRole;

    await user.reload();
    final refreshed = _auth.currentUser ?? user;
    final profile = UserProfile.fromMap(doc.data()!, role: role);

    _selectedRole = role;
    _userProfile = profile;
    _isAuthenticated = true;
    _isEmailVerified = refreshed.emailVerified || profile.emailVerified;
    _referralSource = profile.referralSource;
    _setupCompleted = profile.setupCompleted;

    await _settingsBox?.put('lastRole', role.name);
    await AnalyticsService.instance.setUser(uid: user.uid, role: role.name);
    await AnalyticsService.instance.logEvent(
      'login',
      parameters: {'role': role.name},
    );

    if (!_isEmailVerified) {
      await refreshed.sendEmailVerification();
    } else if (_setupCompleted) {
      if (role == UserRole.pgOwner) {
        await loadOwnerPg(user.uid);
      } else {
        await Future.wait([loadPgsPage(), detectCurrentLocation()]);
      }
    }

    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize();
    await googleSignIn.signOut();
    final GoogleSignInAccount googleUser;
    try {
      googleUser = await googleSignIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw Exception('Google sign-in was cancelled.');
      }
      rethrow;
    }

    final googleAuth = googleUser.authentication;
    final authorization = await googleUser.authorizationClient
        .authorizationForScopes(const ['email']);
    final cred = GoogleAuthProvider.credential(
      accessToken: authorization?.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCred = await _auth.signInWithCredential(cred);
    final user = userCred.user;
    if (user == null) {
      throw Exception('Google sign-in failed. Please try again.');
    }

    UserRole? resolvedRole;
    DocumentSnapshot<Map<String, dynamic>>? doc;

    final userDoc = await _firestore
        .collection(UserRole.user.collectionName)
        .doc(user.uid)
        .get();
    if (userDoc.exists && userDoc.data() != null) {
      resolvedRole = UserRole.user;
      doc = userDoc;
    } else {
      final ownerDoc = await _firestore
          .collection(UserRole.pgOwner.collectionName)
          .doc(user.uid)
          .get();
      if (ownerDoc.exists && ownerDoc.data() != null) {
        resolvedRole = UserRole.pgOwner;
        doc = ownerDoc;
      }
    }

    _isAuthenticated = true;
    _isEmailVerified = true; // Google accounts are already verified

    if (resolvedRole != null && doc != null && doc.data() != null) {
      final profile = UserProfile.fromMap(doc.data()!, role: resolvedRole);
      _selectedRole = resolvedRole;
      _userProfile = profile;
      _needsProfileCompletion = false;
      _referralSource = profile.referralSource;
      _setupCompleted = profile.setupCompleted;

      await _settingsBox?.put('lastRole', resolvedRole.name);
      await AnalyticsService.instance.setUser(
        uid: user.uid,
        role: resolvedRole.name,
      );
      await AnalyticsService.instance.logEvent(
        'login',
        parameters: {'role': resolvedRole.name, 'method': 'google'},
      );

      if (_setupCompleted) {
        if (resolvedRole == UserRole.pgOwner) {
          await loadOwnerPg(user.uid);
        } else {
          await Future.wait([loadPgsPage(), detectCurrentLocation()]);
        }
      }
    } else {
      _needsProfileCompletion = true;
    }

    notifyListeners();
  }

  Future<void> registerEmailPassword({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw Exception('Account creation failed.');
    }

    await user.sendEmailVerification();
    _isAuthenticated = true;
    _isEmailVerified = false;
    _needsProfileCompletion = true;
    notifyListeners();
  }

  Future<void> completeProfile({required UserProfile profile}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    String? fcmToken;
    try {
      fcmToken = await FirebaseMessaging.instance.getToken();
    } catch (_) {}

    final fullProfile = UserProfile(
      uid: user.uid,
      role: profile.role,
      name: profile.name,
      email: user.email ?? profile.email,
      dob: profile.dob,
      address: profile.address,
      phone: profile.phone,
      gender: profile.gender,
      emailVerified: _isEmailVerified,
      setupCompleted: false,
    );

    final profileData = fullProfile.toMap();
    if (fcmToken != null && fcmToken.isNotEmpty) {
      profileData['fcmToken'] = fcmToken;
    }

    await _firestore
        .collection(profile.role.collectionName)
        .doc(user.uid)
        .set(profileData);

    _selectedRole = profile.role;
    _userProfile = fullProfile;
    _needsProfileCompletion = false;
    _referralSource = null;
    _setupCompleted = false;

    await _settingsBox?.put('lastRole', profile.role.name);
    await AnalyticsService.instance.setUser(
      uid: user.uid,
      role: profile.role.name,
    );
    await AnalyticsService.instance.logEvent(
      'sign_up',
      parameters: {'role': profile.role.name},
    );

    notifyListeners();
  }

  Future<void> signUp({
    required UserProfile profile,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: profile.email,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw Exception('Sign up failed. Please try again.');
    }

    String? fcmToken;
    try {
      fcmToken = await FirebaseMessaging.instance.getToken();
    } catch (_) {}

    final savedProfile = profile.copyWith(uid: user.uid, emailVerified: false);
    final data = savedProfile.toMap()
      ..['fcmToken'] = fcmToken
      ..['createdAt'] = FieldValue.serverTimestamp();

    await _firestore
        .collection(profile.role.collectionName)
        .doc(user.uid)
        .set(data);

    await user.sendEmailVerification();
    await _settingsBox?.put('lastRole', profile.role.name);

    _selectedRole = profile.role;
    _userProfile = savedProfile;
    _isAuthenticated = true;
    _isEmailVerified = false;
    _referralSource = null;
    _setupCompleted = false;

    await AnalyticsService.instance.setUser(
      uid: user.uid,
      role: profile.role.name,
    );
    await AnalyticsService.instance.logEvent(
      'sign_up',
      parameters: {'role': profile.role.name},
    );

    notifyListeners();
  }

  Future<bool> checkEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = _auth.currentUser;
    final verified = refreshed?.emailVerified ?? false;
    if (verified) {
      _isEmailVerified = true;
      _userProfile = _userProfile?.copyWith(emailVerified: true);
      await WriteQueueService.instance.enqueue(
        collection: _selectedRole.collectionName,
        docId: user.uid,
        operation: 'update',
        data: {'emailVerified': true},
      );
      await AnalyticsService.instance.logEvent('email_verified');
      notifyListeners();
    }
    return verified;
  }

  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
      await AnalyticsService.instance.logButtonTap('resend_verification_email');
    }
  }

  Future<void> setReferralSource(String source) async {
    _referralSource = source;
    final uid = _auth.currentUser?.uid ?? _userProfile?.uid;
    if (uid != null) {
      await WriteQueueService.instance.enqueue(
        collection: _selectedRole.collectionName,
        docId: uid,
        operation: 'update',
        data: {'referralSource': source},
      );
    }
    _userProfile = _userProfile?.copyWith(referralSource: source);
    await AnalyticsService.instance.logEvent(
      'referral_selected',
      parameters: {'source': source},
    );
    notifyListeners();
  }

  Future<void> markPermissionsGranted() async {
    _permissionsGranted = true;
    await _settingsBox?.put('permissionsGranted', true);
    await AnalyticsService.instance.logEvent('permissions_granted');
    notifyListeners();
  }

  Future<void> completeSetup() async {
    _setupCompleted = true;
    final uid = _auth.currentUser?.uid ?? _userProfile?.uid;
    if (uid != null) {
      await WriteQueueService.instance.enqueue(
        collection: _selectedRole.collectionName,
        docId: uid,
        operation: 'update',
        data: {'setupCompleted': true},
      );
    }
    _userProfile = _userProfile?.copyWith(setupCompleted: true);

    if (_selectedRole == UserRole.pgOwner && uid != null) {
      await loadOwnerPg(uid);
    } else {
      await NotificationService.instance.subscribeToAllUsers();
      await Future.wait([loadPgsPage(refresh: true), detectCurrentLocation()]);
    }
    await AnalyticsService.instance.logEvent('setup_completed');
    notifyListeners();
  }

  Future<void> updateUserProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    final uid = _auth.currentUser?.uid ?? _userProfile?.uid;
    if (uid == null || _userProfile == null) return;

    _userProfile = _userProfile!.copyWith(
      name: name,
      phone: phone,
      address: address,
    );
    notifyListeners();

    await WriteQueueService.instance.enqueue(
      collection: _selectedRole.collectionName,
      docId: uid,
      operation: 'update',
      data: {'name': name, 'phone': phone, 'address': address},
    );
    await AnalyticsService.instance.logButtonTap('update_profile');
  }

  Future<void> detectCurrentLocation() async {
    _isLoadingLocation = true;
    notifyListeners();
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _currentLat = 13.0827;
        _currentLng = 80.2707;
        _currentLocationName = 'Chennai (Default)';
        return;
      }

      if (_currentLat == null || _currentLng == null) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          _currentLat = lastKnown.latitude;
          _currentLng = lastKnown.longitude;
        }
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _currentLat = pos.latitude;
      _currentLng = pos.longitude;

      try {
        final placemarks = await Geocoding().placemarkFromCoordinates(
          pos.latitude,
          pos.longitude,
        );
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          _currentLocationName = [
            p.subLocality,
            p.locality,
          ].where((s) => s != null && s.isNotEmpty).join(', ');
          if (_currentLocationName.isEmpty) {
            _currentLocationName = 'Current Location';
          }
        }
      } catch (_) {
        if (_currentLocationName == 'Detecting location...') {
          _currentLocationName = 'Current Location';
        }
      }
    } catch (_) {
      if (_currentLat == null || _currentLng == null) {
        _currentLat = 13.0827;
        _currentLng = 80.2707;
        _currentLocationName = 'Chennai (Default)';
      }
    } finally {
      _isLoadingLocation = false;
      notifyListeners();
    }
  }

  Future<bool> isPhoneAlreadyRegistered(String phone) async {
    final normalized = phone.trim();
    if (normalized.isEmpty) return false;
    try {
      final userSnap = await _firestore
          .collection(UserRole.user.collectionName)
          .where('phone', isEqualTo: normalized)
          .limit(1)
          .get();
      if (userSnap.docs.isNotEmpty) return true;

      final ownerSnap = await _firestore
          .collection(UserRole.pgOwner.collectionName)
          .where('phone', isEqualTo: normalized)
          .limit(1)
          .get();
      return ownerSnap.docs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> searchLocation(String query) async {
    if (query.trim().isEmpty) return false;
    _isLoadingLocation = true;
    notifyListeners();
    try {
      final locations = await Geocoding().locationFromAddress(query.trim());
      if (locations.isNotEmpty) {
        _currentLat = locations.first.latitude;
        _currentLng = locations.first.longitude;
        _currentLocationName = query.trim();
        await AnalyticsService.instance.logEvent(
          'location_changed',
          parameters: {'query': query.trim()},
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _isLoadingLocation = false;
      notifyListeners();
    }
  }

  /// Loads PGs in pages of 20 to scale smoothly to lakhs of concurrent users.
  Future<void> loadPgsPage({bool refresh = false}) async {
    if (_isLoadingPgs) return;
    if (!refresh && !_hasMorePgs) return;

    if (!refresh && _pgList.isEmpty) {
      final cached = PgCacheService.instance.getCachedPgs();
      if (cached != null && cached.isNotEmpty) {
        _pgList = cached;
        notifyListeners();
        return;
      }
    }

    _isLoadingPgs = true;
    if (refresh) {
      _lastPgDoc = null;
      _hasMorePgs = true;
    }
    notifyListeners();

    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection('pgs')
          .orderBy('name')
          .limit(15);

      if (_lastPgDoc != null) {
        query = query.startAfterDocument(_lastPgDoc!);
      }

      final snap = await query.get();
      if (snap.docs.isNotEmpty) {
        _lastPgDoc = snap.docs.last;
        final fetched = snap.docs
            .map((d) => PgModel.fromMap(d.data(), docId: d.id))
            .toList();
        if (refresh) {
          _pgList = fetched;
        } else {
          _pgList = [..._pgList, ...fetched];
        }
        _hasMorePgs = snap.docs.length == 15;
        await PgCacheService.instance.cachePgs(_pgList);
      } else {
        _hasMorePgs = false;
        if (refresh && _pgList.isEmpty) {
          _pgList = _samplePgs;
        }
      }
    } catch (e, st) {
      await AnalyticsService.instance.recordError(e, st, reason: 'loadPgsPage');
      if (refresh && _pgList.isEmpty) {
        _pgList = _samplePgs;
      }
    } finally {
      _isLoadingPgs = false;
      notifyListeners();
    }
  }

  Future<void> toggleFavourite(String pgId) async {
    if (_userProfile == null) return;
    final uid = _auth.currentUser?.uid ?? _userProfile!.uid;
    if (uid == null) return;

    final current = List<String>.from(_userProfile!.favouritePgIds);
    final isAdding = !current.contains(pgId);
    if (isAdding) {
      current.add(pgId);
    } else {
      current.remove(pgId);
    }

    _userProfile = _userProfile!.copyWith(favouritePgIds: current);
    notifyListeners();

    await WriteQueueService.instance.enqueue(
      collection: UserRole.user.collectionName,
      docId: uid,
      operation: 'update',
      data: {'favouritePgIds': current},
    );

    if (!pgId.startsWith('sample_')) {
      await WriteQueueService.instance.enqueue(
        collection: 'pgs',
        docId: pgId,
        operation: 'incrementFavourite',
        data: {'delta': isAdding ? 1 : -1},
      );
    }

    await AnalyticsService.instance.logButtonTap(
      isAdding ? 'add_favourite' : 'remove_favourite',
      parameters: {'pg_id': pgId},
    );
  }

  void toggleCompare(String pgId) {
    if (_comparePgIds.contains(pgId)) {
      _comparePgIds.remove(pgId);
    } else {
      _comparePgIds.add(pgId);
    }
    AnalyticsService.instance.logButtonTap(
      'toggle_compare',
      parameters: {'pg_id': pgId},
    );
    notifyListeners();
  }

  void clearCompare() {
    _comparePgIds.clear();
    notifyListeners();
  }

  Future<void> loadOwnerPg(String ownerUid) async {
    try {
      final query = _firestore
          .collection('pgs')
          .where('ownerId', isEqualTo: ownerUid);

      final snap = await query.get();
      _ownerPgs = snap.docs
          .map((d) => PgModel.fromMap(d.data(), docId: d.id))
          .toList();
      notifyListeners();

      await _ownerPgsSub?.cancel();
      _ownerPgsSub = query.snapshots().listen(
        (liveSnap) {
          _ownerPgs = liveSnap.docs
              .map((d) => PgModel.fromMap(d.data(), docId: d.id))
              .toList();
          notifyListeners();
        },
        onError: (Object e, StackTrace st) {
          AnalyticsService.instance.recordError(
            e,
            st,
            reason: 'ownerPgsSnapshot',
          );
        },
      );
    } catch (e, st) {
      await AnalyticsService.instance.recordError(e, st, reason: 'loadOwnerPg');
    }
  }

  Future<List<String>> uploadPgPhotos(String pgId, List<XFile> files) async {
    final encoded = <String>[];
    for (final file in files) {
      encoded.add(await SqzCodec.encodeFile(file));
    }
    return encoded;
  }

  Future<void> deleteOwnerPg(String pgId) async {
    _ownerPgs = _ownerPgs.where((p) => p.id != pgId).toList();
    _pgList = _pgList.where((p) => p.id != pgId).toList();
    notifyListeners();
    try {
      await _firestore.collection('pgs').doc(pgId).delete();
      await PgCacheService.instance.invalidate();
    } catch (e, st) {
      await AnalyticsService.instance.recordError(
        e,
        st,
        reason: 'deleteOwnerPg',
      );
    }
  }

  Future<void> saveOwnerPg(PgModel pg) async {
    final idx = _ownerPgs.indexWhere((p) => p.id == pg.id);
    final isNew = idx == -1;
    if (isNew) {
      _ownerPgs = [..._ownerPgs, pg];
      _pgList = [pg, ..._pgList];
    } else {
      final updated = [..._ownerPgs];
      updated[idx] = pg;
      _ownerPgs = updated;
      final listIdx = _pgList.indexWhere((p) => p.id == pg.id);
      if (listIdx != -1) {
        final updatedList = [..._pgList];
        updatedList[listIdx] = pg;
        _pgList = updatedList;
      }
    }
    notifyListeners();

    await WriteQueueService.instance.enqueue(
      collection: 'pgs',
      docId: pg.id,
      operation: 'set',
      data: pg.toMap(),
    );
    await PgCacheService.instance.invalidate();

    if (isNew) {
      await WriteQueueService.instance.enqueue(
        collection: 'notification_events',
        docId: 'notif_${pg.id}_${DateTime.now().millisecondsSinceEpoch}',
        operation: 'set',
        data: {
          'topic': 'all_users',
          'pgId': pg.id,
          'title': 'New PG added: ${pg.name}',
          'body':
              'New PG added: ${pg.name} in ${pg.city} - ${pg.rentRangeLabel}',
        },
      );
    }

    await HomeWidgetService.instance.updateWidget(
      quote: dailyMotivationalQuote,
      latestPgName: pg.name,
    );

    await AnalyticsService.instance.logButtonTap(
      'save_owner_pg',
      parameters: {'pg_id': pg.id, 'is_new': isNew.toString()},
    );
  }

  /// Seeds [count] varied mock PGs (same image, different prices & features)
  /// for the current owner in a single Firestore WriteBatch.
  Future<int> seedMockOwnerPgs({int count = 100}) async {
    final ownerUid =
        _auth.currentUser?.uid ?? _userProfile?.uid ?? 'demo_owner';
    const sameImage = [
      'https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=800&q=80',
    ];
    const cities = [
      ('Chennai', 13.0827, 80.2707, 'Anna Nagar'),
      ('Coimbatore', 11.0168, 76.9558, 'RS Puram'),
      ('Pollachi', 10.6602, 77.0110, 'Mahalingapuram'),
      ('Bengaluru', 12.9716, 77.5946, 'Koramangala'),
      ('Madurai', 9.9252, 78.1198, 'KK Nagar'),
      ('Hyderabad', 17.3850, 78.4867, 'Madhapur'),
    ];
    const prefixes = [
      'Serene',
      'Oakwood',
      'Sunrise',
      'Emerald',
      'Urban',
      'Maple',
      'Comfort',
      'Crown',
      'Haven',
      'Lotus',
    ];
    const genders = ['Boys', 'Girls', 'Unisex'];
    const featurePool = [
      'WiFi',
      'Power Backup',
      'Washing Machine',
      'Parking',
      'CCTV',
      'Laundry',
      '24/7 Security',
      'Study Table',
      'RO Water',
      'Housekeeping',
      'Gym',
      'Lift',
      'Biometric Entry',
    ];
    const sharingPresets = [
      [1, 2],
      [2, 3],
      [2, 3, 4],
      [1, 2, 3],
      [3, 4],
    ];

    final ts = DateTime.now().millisecondsSinceEpoch;
    final batch = _firestore.batch();
    final created = <PgModel>[];

    for (var i = 0; i < count; i++) {
      final cityInfo = cities[i % cities.length];
      final prefix = prefixes[i % prefixes.length];
      final gender = genders[i % genders.length];
      final isAc = i % 2 == 0;
      final hasFood = i % 3 != 0;
      final rentMin = 4500 + ((i * 350) % 9500);
      final rentMax = rentMin + 1500 + ((i % 4) * 500);

      final features = <String>[];
      final featureCount = 3 + (i % 4);
      for (var f = 0; f < featureCount; f++) {
        features.add(featurePool[(i + f * 3) % featurePool.length]);
      }
      if (isAc && !features.contains('AC')) {
        features.insert(0, 'AC');
      }

      final latOffset = ((i % 10) - 5) * 0.0045;
      final lngOffset = (((i ~/ 10) % 10) - 5) * 0.0045;
      final id = 'mock_${ts}_${i + 1}';

      final pg = PgModel(
        id: id,
        ownerId: ownerUid,
        name: '$prefix ${gender == 'Unisex' ? 'Co-Live' : gender} PG #${i + 1}',
        contact: '98${(10000000 + i * 12345) % 89999999 + 10000000}',
        address: '${12 + i} ${cityInfo.$4}, ${cityInfo.$1}',
        city: cityInfo.$1,
        latitude: cityInfo.$2 + latOffset,
        longitude: cityInfo.$3 + lngOffset,
        rentMin: rentMin,
        rentMax: rentMax,
        gender: gender,
        sharingTypes: sharingPresets[i % sharingPresets.length],
        isAc: isAc,
        hasFood: hasFood,
        features: features,
        photos: sameImage,
        favouriteCount: 0,
      );

      created.add(pg);
      batch.set(_firestore.collection('pgs').doc(id), pg.toMap());
    }

    await batch.commit();
    _ownerPgs = [...created, ..._ownerPgs];
    _pgList = [...created, ..._pgList];
    await PgCacheService.instance.invalidate();
    notifyListeners();
    return created.length;
  }

  Future<void> resetAllOwnerLikes() async {
    final withLikes = _ownerPgs.where((p) => p.favouriteCount > 0).toList();
    if (withLikes.isEmpty) return;

    const chunkSize = 450;
    for (var i = 0; i < withLikes.length; i += chunkSize) {
      final end = (i + chunkSize < withLikes.length)
          ? i + chunkSize
          : withLikes.length;
      final batch = _firestore.batch();
      for (final pg in withLikes.sublist(i, end)) {
        batch.update(
          _firestore.collection('pgs').doc(pg.id),
          {'favouriteCount': 0},
        );
      }
      await batch.commit();
    }

    final resetIds = withLikes.map((p) => p.id).toSet();
    _ownerPgs = _ownerPgs
        .map(
          (p) => resetIds.contains(p.id)
              ? PgModel.fromMap({...p.toMap(), 'favouriteCount': 0})
              : p,
        )
        .toList();
    _pgList = _pgList
        .map(
          (p) => resetIds.contains(p.id)
              ? PgModel.fromMap({...p.toMap(), 'favouriteCount': 0})
              : p,
        )
        .toList();
    await PgCacheService.instance.invalidate();
    notifyListeners();
  }

  Future<void> resetMockOwnerLikes() => resetAllOwnerLikes();

  Future<void> logout() async {
    await AnalyticsService.instance.logButtonTap('logout');
    await AnalyticsService.instance.clearUser();
    await _ownerPgsSub?.cancel();
    _ownerPgsSub = null;
    await _auth.signOut();
    await WriteQueueService.instance.clearPending();

    _isAuthenticated = false;
    _isEmailVerified = false;
    _referralSource = null;
    _setupCompleted = false;
    _userProfile = null;
    _pgList = [];
    _lastPgDoc = null;
    _hasMorePgs = true;
    _comparePgIds.clear();
    _ownerPgs = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _ownerPgsSub?.cancel();
    super.dispose();
  }

  static final List<PgModel> _samplePgs = [
    const PgModel(
      id: 'sample_1',
      ownerId: 'demo_owner_1',
      name: 'Coconut Grove Boys PG',
      contact: '9876543210',
      address: 'Mahalingapuram, Pollachi',
      city: 'Pollachi',
      latitude: 10.6602,
      longitude: 77.0110,
      rentMin: 6500,
      rentMax: 9000,
      gender: 'Boys',
      sharingTypes: [2, 3, 4],
      isAc: true,
      hasFood: true,
      features: ['WiFi', 'Washing Machine', 'Parking', 'CCTV'],
      photos: [
        'https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=800&q=80',
        'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=800&q=80',
      ],
      favouriteCount: 14,
    ),
    const PgModel(
      id: 'sample_2',
      ownerId: 'demo_owner_2',
      name: 'Green Nest Ladies Hostel',
      contact: '9840011223',
      address: 'New Scheme Road, Pollachi',
      city: 'Pollachi',
      latitude: 10.6565,
      longitude: 77.0052,
      rentMin: 7000,
      rentMax: 9500,
      gender: 'Girls',
      sharingTypes: [1, 2, 3],
      isAc: true,
      hasFood: true,
      features: ['WiFi', 'Power Backup', 'Laundry', '24/7 Security'],
      photos: [
        'https://images.unsplash.com/photo-1595526114035-0d45ed16cfbf?w=800&q=80',
        'https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?w=800&q=80',
      ],
      favouriteCount: 22,
    ),
    const PgModel(
      id: 'sample_3',
      ownerId: 'demo_owner_3',
      name: 'Breeze Co-Living Stay',
      contact: '9790055443',
      address: 'Udumalpet Road, Pollachi',
      city: 'Pollachi',
      latitude: 10.6640,
      longitude: 77.0185,
      rentMin: 5500,
      rentMax: 8000,
      gender: 'Unisex',
      sharingTypes: [2, 3],
      isAc: false,
      hasFood: false,
      features: ['WiFi', 'Kitchen Access', 'Parking'],
      photos: [
        'https://images.unsplash.com/photo-1540518614846-7eded433c457?w=800&q=80',
        'https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?w=800&q=80',
      ],
      favouriteCount: 9,
    ),
    const PgModel(
      id: 'sample_4',
      ownerId: 'demo_owner_4',
      name: 'Sri Sai Comfort PG',
      contact: '9876501234',
      address: 'Pallavaram Main Road, Chennai',
      city: 'Chennai',
      latitude: 12.9675,
      longitude: 80.1491,
      rentMin: 7500,
      rentMax: 10500,
      gender: 'Boys',
      sharingTypes: [2, 3, 4],
      isAc: false,
      hasFood: true,
      features: ['WiFi', 'Washing Machine', 'CCTV'],
      photos: [
        'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?w=800&q=80',
      ],
      favouriteCount: 16,
    ),
    const PgModel(
      id: 'sample_5',
      ownerId: 'demo_owner_5',
      name: 'RS Puram Executive Girls PG',
      contact: '9842211009',
      address: 'DB Road, RS Puram, Coimbatore',
      city: 'Coimbatore',
      latitude: 11.0086,
      longitude: 76.9502,
      rentMin: 8500,
      rentMax: 12000,
      gender: 'Girls',
      sharingTypes: [1, 2],
      isAc: true,
      hasFood: false,
      features: ['WiFi', 'AC', 'Gym', 'Biometric Entry'],
      photos: [
        'https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?w=800&q=80',
      ],
      favouriteCount: 19,
    ),
    const PgModel(
      id: 'sample_6',
      ownerId: 'demo_owner_6',
      name: 'Urban Nest Co-Living',
      contact: '9900112233',
      address: 'Indiranagar, Bengaluru',
      city: 'Bengaluru',
      latitude: 12.9784,
      longitude: 77.6408,
      rentMin: 9500,
      rentMax: 14000,
      gender: 'Unisex',
      sharingTypes: [1, 2, 3],
      isAc: true,
      hasFood: true,
      features: ['WiFi', 'Housekeeping', 'Workspace', 'Laundry'],
      photos: [
        'https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?w=800&q=80',
      ],
      favouriteCount: 25,
    ),
  ];
}
