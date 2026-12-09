import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../providers/app_state_provider.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  bool _resent = false;
  bool _checking = false;

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final scale = Responsive.scale(context);
    final email = context.watch<AppStateProvider>().userProfile?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Switch Account'),
            onPressed: () => context.read<AppStateProvider>().logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: Responsive.centeredContainer(
          context: context,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.mark_email_unread_outlined,
                    size: 64 * scale,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Verify Your Email',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 24 * scale,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'We sent a verification link to\n$email\n\nOpen the link in your inbox to confirm your email before continuing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 15 * scale,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                AppPrimaryButton(
                  label: 'I Have Verified My Email',
                  isLoading: _checking,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    setState(() => _checking = true);
                    final verified = await context
                        .read<AppStateProvider>()
                        .checkEmailVerified();
                    if (mounted) {
                      setState(() => _checking = false);
                    }
                    if (!verified && mounted) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Email not verified yet. Please check your inbox and tap the confirmation link.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 12),
                AppOutlinedButton(
                  label: _resent ? 'Verification Email Resent' : 'Resend Email',
                  onPressed: _resent
                      ? null
                      : () async {
                          await context
                              .read<AppStateProvider>()
                              .resendVerificationEmail();
                          if (mounted) {
                            setState(() => _resent = true);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Verification email resent!'),
                              ),
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
