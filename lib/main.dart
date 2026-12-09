import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'providers/app_state_provider.dart';
import 'services/analytics_service.dart';
import 'services/app_router.dart';
import 'services/notification_service.dart';
import 'services/pg_cache_service.dart';
import 'services/write_queue_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  try {
    await Hive.initFlutter();
    await PgCacheService.instance.init();
  } catch (e) {
    debugPrint('Hive init error: $e');
  }

  try {
    await AnalyticsService.instance.init();
  } catch (e) {
    debugPrint('Analytics init error: $e');
  }

  try {
    await WriteQueueService.instance.init();
  } catch (e) {
    debugPrint('WriteQueue init error: $e');
  }

  try {
    await NotificationService.instance.init();
  } catch (e) {
    debugPrint('Notification init error: $e');
  }

  final appState = AppStateProvider();
  try {
    await appState.init();
  } catch (e) {
    debugPrint('AppState init error: $e');
  }

  runApp(PaynGuestApp(appState: appState));
}

class PaynGuestApp extends StatefulWidget {
  const PaynGuestApp({super.key, required this.appState});

  final AppStateProvider appState;

  @override
  State<PaynGuestApp> createState() => _PaynGuestAppState();
}

class _PaynGuestAppState extends State<PaynGuestApp> {
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    _appRouter = AppRouter(widget.appState);
    NotificationService.instance.setOnOpenPg((pg) {
      _appRouter.router.push(AppRoutes.pgDetails, extra: pg);
    });
  }

  @override
  void dispose() {
    widget.appState.dispose();
    super.dispose();
  }

  bool _isDark(BuildContext context, ThemeMode mode) {
    if (mode == ThemeMode.dark) return true;
    if (mode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppStateProvider>.value(
      value: widget.appState,
      child: Consumer<AppStateProvider>(
        builder: (context, state, _) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: _isDark(context, state.themeMode)
                ? AppTheme.darkOverlay
                : AppTheme.lightOverlay,
            child: MaterialApp.router(
              title: 'PaynGuest',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: state.themeMode,
              routerConfig: _appRouter.router,
            ),
          );
        },
      ),
    );
  }
}
