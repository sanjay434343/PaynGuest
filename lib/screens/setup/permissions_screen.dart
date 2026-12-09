import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../providers/app_state_provider.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _locationGranted = false;
  bool _notificationGranted = false;
  bool _mediaGranted = false;
  bool _isRequesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    final locPerm = await Geolocator.checkPermission();
    final notifSettings =
        await FirebaseMessaging.instance.getNotificationSettings();

    final locOk = locPerm == LocationPermission.whileInUse ||
        locPerm == LocationPermission.always;
    final notifOk =
        notifSettings.authorizationStatus == AuthorizationStatus.authorized ||
            notifSettings.authorizationStatus ==
                AuthorizationStatus.provisional;

    if (!mounted) return;
    setState(() {
      _locationGranted = locOk;
      _notificationGranted = notifOk;
    });

    if (locOk && notifOk && _mediaGranted) {
      await context.read<AppStateProvider>().markPermissionsGranted();
    }
  }

  Future<void> _requestAll() async {
    setState(() => _isRequesting = true);

    var locPerm = await Geolocator.checkPermission();
    if (locPerm == LocationPermission.denied) {
      locPerm = await Geolocator.requestPermission();
    }
    final locOk = locPerm == LocationPermission.whileInUse ||
        locPerm == LocationPermission.always;

    final notifSettings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final notifOk =
        notifSettings.authorizationStatus == AuthorizationStatus.authorized ||
            notifSettings.authorizationStatus ==
                AuthorizationStatus.provisional;

    if (!mounted) return;
    setState(() {
      _locationGranted = locOk;
      _notificationGranted = notifOk;
      _mediaGranted = true;
      _isRequesting = false;
    });

    if (locOk) {
      await context.read<AppStateProvider>().markPermissionsGranted();
    } else if (locPerm == LocationPermission.deniedForever && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Location permission is permanently denied. Please enable it in App Settings.',
          ),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: () => Geolocator.openAppSettings(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final scale = Responsive.scale(context);

    return Scaffold(
      body: SafeArea(
        child: Responsive.centeredContainer(
          context: context,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Text(
                  'App Permissions',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 24 * scale,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'To find nearby Paying Guests, send alerts, and save photos locally, please allow these permissions.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 24),
                _PermissionTile(
                  icon: Icons.location_on_outlined,
                  title: 'Location Access',
                  subtitle: 'Detect nearby Paying Guest hostels & show map',
                  granted: _locationGranted,
                ),
                const SizedBox(height: 12),
                _PermissionTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications',
                  subtitle: 'New Paying Guest alerts & daily motivational quotes',
                  granted: _notificationGranted,
                ),
                const SizedBox(height: 12),
                _PermissionTile(
                  icon: Icons.photo_library_outlined,
                  title: 'Photos, Videos & Local Storage',
                  subtitle: 'Upload PG photos & cache data for offline use',
                  granted: _mediaGranted,
                ),
                const Spacer(),
                AppPrimaryButton(
                  label: 'Allow & Continue',
                  isLoading: _isRequesting,
                  onPressed: _requestAll,
                ),
                const SizedBox(height: 10),
                AppOutlinedButton(
                  label: 'Open App Settings',
                  onPressed: () => Geolocator.openAppSettings(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cs.primary.withValues(alpha: 0.12),
          child: Icon(icon, color: cs.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
        trailing: Icon(
          granted ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          color: granted ? Colors.green : Colors.grey.shade400,
        ),
      ),
    );
  }
}

