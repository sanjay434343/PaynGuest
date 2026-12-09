import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../models/pg_model.dart';
import '../models/user_profile.dart';
import '../providers/app_state_provider.dart';
import '../screens/auth/email_verification_screen.dart';
import '../screens/auth/onboarding_screen.dart';
import '../screens/auth/signin_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/owner/owner_home_screen.dart';
import '../screens/setup/all_setup_screen.dart';
import '../screens/setup/complete_profile_screen.dart';
import '../screens/setup/permissions_screen.dart';
import '../screens/setup/referral_screen.dart';
import '../screens/user/ai_chat_screen.dart';
import '../screens/user/compare_pgs_screen.dart';
import '../screens/user/pg_details_screen.dart';
import '../screens/user/pg_map_screen.dart';
import '../screens/user/user_home_screen.dart';
import 'analytics_service.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String signIn = '/signin';
  static const String signUp = '/signup';
  static const String completeProfile = '/complete-profile';
  static const String emailVerification = '/verify-email';
  static const String referral = '/referral';
  static const String permissions = '/permissions';
  static const String allSetup = '/setup';
  static const String userHome = '/user-home';
  static const String ownerHome = '/owner-home';
  static const String pgMap = '/map';
  static const String pgDetails = '/pg-details';
  static const String comparePgs = '/compare-pgs';
  static const String aiChat = '/ai-chat';
}

class AppRouter {
  AppRouter(this.appState);

  final AppStateProvider appState;

  late final GoRouter router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: appState,
    observers: [AnalyticsService.instance.observer],
    redirect: (context, state) {
      final loc = state.matchedLocation;

      if (!appState.splashCompleted) {
        return loc == AppRoutes.splash ? null : AppRoutes.splash;
      }

      if (!appState.onboardingCompleted) {
        return loc == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }

      if (!appState.isAuthenticated) {
        final isAuthRoute = loc == AppRoutes.signIn || loc == AppRoutes.signUp;
        return isAuthRoute ? null : AppRoutes.signIn;
      }

      if (appState.needsProfileCompletion) {
        return loc == AppRoutes.completeProfile
            ? null
            : AppRoutes.completeProfile;
      }

      if (!appState.isEmailVerified) {
        return loc == AppRoutes.emailVerification
            ? null
            : AppRoutes.emailVerification;
      }

      if (appState.referralSource == null) {
        return loc == AppRoutes.referral ? null : AppRoutes.referral;
      }

      if (!appState.permissionsGranted) {
        return loc == AppRoutes.permissions ? null : AppRoutes.permissions;
      }

      if (!appState.setupCompleted) {
        return loc == AppRoutes.allSetup ? null : AppRoutes.allSetup;
      }

      final targetHome = appState.selectedRole == UserRole.pgOwner
          ? AppRoutes.ownerHome
          : AppRoutes.userHome;

      final isAllowedUserRoute =
          loc == AppRoutes.userHome ||
          loc == AppRoutes.pgMap ||
          loc == AppRoutes.pgDetails ||
          loc == AppRoutes.comparePgs ||
          loc == AppRoutes.aiChat;
      final isAllowedOwnerRoute =
          loc == AppRoutes.ownerHome || loc == AppRoutes.pgDetails;

      if (appState.selectedRole == UserRole.user) {
        return isAllowedUserRoute ? null : targetHome;
      } else {
        return isAllowedOwnerRoute ? null : targetHome;
      }
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const SplashScreen()),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const SignInScreen()),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const SignUpScreen()),
      ),
      GoRoute(
        path: AppRoutes.completeProfile,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const CompleteProfileScreen()),
      ),
      GoRoute(
        path: AppRoutes.emailVerification,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const EmailVerificationScreen()),
      ),
      GoRoute(
        path: AppRoutes.referral,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const ReferralScreen()),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const PermissionsScreen()),
      ),
      GoRoute(
        path: AppRoutes.allSetup,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const AllSetupScreen()),
      ),
      GoRoute(
        path: AppRoutes.userHome,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const UserHomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.ownerHome,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const OwnerHomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.pgMap,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const PgMapScreen()),
      ),
      GoRoute(
        path: AppRoutes.pgDetails,
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is Map<String, dynamic> && extra['pg'] is PgModel) {
            return _fadeSlidePage(
              state,
              PgDetailsScreen(
                pg: extra['pg'] as PgModel,
                heroTag: extra['heroTag'] as String?,
              ),
            );
          }
          if (extra is PgModel) {
            return _fadeSlidePage(state, PgDetailsScreen(pg: extra));
          }
          final fallback = appState.pgList.firstOrNull ?? appState.ownerPg;
          if (fallback != null) {
            return _fadeSlidePage(state, PgDetailsScreen(pg: fallback));
          }
          return _fadeSlidePage(
            state,
            const Scaffold(body: Center(child: Text('PG not found'))),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.comparePgs,
        pageBuilder: (context, state) {
          final pgs = state.extra is List<PgModel>
              ? state.extra as List<PgModel>
              : <PgModel>[];
          return _fadeSlidePage(state, ComparePgsScreen(pgs: pgs));
        },
      ),
      GoRoute(
        path: AppRoutes.aiChat,
        pageBuilder: (context, state) =>
            _fadeSlidePage(state, const AiChatScreen()),
      ),
    ],
  );

  static CustomTransitionPage<void> _fadeSlidePage(
    GoRouterState state,
    Widget child,
  ) {
    HapticFeedback.selectionClick();
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
