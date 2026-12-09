import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Centralized Firebase Analytics & Crashlytics service.
/// Records every screen view, button tap, filter, and error in real time.
class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  final FirebaseCrashlytics _crashlytics = FirebaseCrashlytics.instance;

  FirebaseAnalyticsObserver get observer =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  Future<void> init() async {
    await _analytics.setAnalyticsCollectionEnabled(true);
    await _crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode || true);

    FlutterError.onError = (errorDetails) {
      _crashlytics.recordFlutterFatalError(errorDetails);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      _crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  }

  Future<void> setUser({
    required String uid,
    required String role,
  }) async {
    await _analytics.setUserId(id: uid);
    await _analytics.setUserProperty(name: 'user_role', value: role);
    await _crashlytics.setUserIdentifier(uid);
    await _crashlytics.setCustomKey('user_role', role);
  }

  Future<void> clearUser() async {
    await _analytics.setUserId(id: null);
    await _crashlytics.setUserIdentifier('');
  }

  Future<void> logScreenView(String screenName) async {
    await _analytics.logScreenView(screenName: screenName);
    await _crashlytics.log('Screen: $screenName');
  }

  Future<void> logButtonTap(
    String buttonName, {
    Map<String, Object>? parameters,
  }) async {
    await _analytics.logEvent(
      name: 'button_tap',
      parameters: {
        'button_name': buttonName,
        ...?parameters,
      },
    );
    await _crashlytics.log('Tap: $buttonName');
  }

  Future<void> logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    await _analytics.logEvent(name: name, parameters: parameters);
  }

  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
  }) async {
    await _crashlytics.recordError(error, stack, reason: reason);
  }
}

