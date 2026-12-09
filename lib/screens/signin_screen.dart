import 'package:flutter/material.dart';
import 'package:paynguest/screens/auth/forgot_password_screen.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../providers/app_state_provider.dart';
import '../services/analytics_service.dart';
import '../services/theme_service.dart';
import '../widgets/aurora_background.dart';
import '../widgets/role_selector.dart';
import '../widgets/welcome_physics_stage.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _stageKey = GlobalKey<WelcomePhysicsStageState>();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _emailExpanded = false;
  bool _isSignUpMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.logScreenView('SignInScreen');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    AnalyticsService.instance.logButtonTap(
      _isSignUpMode ? 'signin_submit_signup' : 'signin_submit_login',
    );
    setState(() => _isLoading = true);
    try {
      final appState = context.read<AppStateProvider>();
      if (_isSignUpMode) {
        await appState.registerEmailPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await appState.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    AnalyticsService.instance.logButtonTap('signin_continue_with_google');
    setState(() => _isGoogleLoading = true);
    try {
      await context.read<AppStateProvider>().signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          FocusScope.of(context).unfocus();
          if (_emailExpanded) {
            AnalyticsService.instance.logButtonTap('signin_tap_outside_close');
            setState(() => _emailExpanded = false);
          }
        },
        child: AuroraBackground(
          child: SafeArea(
            child: Responsive.centeredContainer(
              context: context,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top-left brand name
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'PaynGuest',
                        style: TextStyle(
                          fontFamily: 'PlayfairDisplay',
                          fontStyle: FontStyle.italic,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : ThemeService.onPrimary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: WelcomePhysicsStage(
                        key: _stageKey,
                        collapsed: _emailExpanded,
                      ),
                    ),
                    // Centered editorial headline
                    Text(
                      'Find a PG nearby,\nbook or call.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontStyle: FontStyle.italic,
                        fontSize: _emailExpanded ? 26 : 32,
                        fontWeight: FontWeight.w700,
                        height: 1.18,
                        color: isDark ? Colors.white : ThemeService.onPrimary,
                      ),
                    ),
                    AnimatedSizedBox(height: _emailExpanded ? 14 : 24),
                    // Expanding Email Card / Pill Button
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: isDark
                            ? (_emailExpanded
                                  ? const Color(
                                      0xFF1E293B,
                                    ).withValues(alpha: 0.94)
                                  : Colors.white.withValues(alpha: 0.1))
                            : Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                        boxShadow: _emailExpanded
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.25 : 0.06,
                                  ),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ]
                            : [],
                      ),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.easeOutCubic,
                        child: _emailExpanded
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.06,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.05,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () {
                                                  AnalyticsService.instance
                                                      .logButtonTap(
                                                        'signin_mode_signin',
                                                      );
                                                  setState(
                                                    () => _isSignUpMode = false,
                                                  );
                                                },
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 200,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 9,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: !_isSignUpMode
                                                        ? ThemeService.primary
                                                        : Colors.transparent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Sign In',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: !_isSignUpMode
                                                          ? ThemeService
                                                                .onPrimary
                                                          : (isDark
                                                                ? Colors
                                                                      .grey
                                                                      .shade300
                                                                : Colors
                                                                      .grey
                                                                      .shade700),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () {
                                                  AnalyticsService.instance
                                                      .logButtonTap(
                                                        'signin_mode_signup',
                                                      );
                                                  setState(
                                                    () => _isSignUpMode = true,
                                                  );
                                                },
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 200,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 9,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: _isSignUpMode
                                                        ? ThemeService.primary
                                                        : Colors.transparent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Sign Up',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: _isSignUpMode
                                                          ? ThemeService
                                                                .onPrimary
                                                          : (isDark
                                                                ? Colors
                                                                      .grey
                                                                      .shade300
                                                                : Colors
                                                                      .grey
                                                                      .shade700),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TextFormField(
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Email',
                                          prefixIcon: Icon(
                                            Icons.email_outlined,
                                          ),
                                        ),
                                        validator: (val) {
                                          if (val == null ||
                                              val.trim().isEmpty) {
                                            return 'Please enter your email';
                                          }
                                          final emailRegex = RegExp(
                                            r'^[\w\.-]+@[\w\.-]+\.\w{2,}$',
                                          );
                                          if (!emailRegex.hasMatch(
                                            val.trim(),
                                          )) {
                                            return 'Please enter a valid email';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        onChanged: (_) => setState(() {}),
                                        onFieldSubmitted: (_) => _submitEmail(),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          labelText: 'Password',
                                          prefixIcon: const Icon(
                                            Icons.lock_outline,
                                          ),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons
                                                        .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                            ),
                                            onPressed: () => setState(
                                              () => _obscurePassword =
                                                  !_obscurePassword,
                                            ),
                                          ),
                                        ),
                                        validator: (val) {
                                          if (val == null || val.length < 8) {
                                            return 'Password must be at least 8 characters';
                                          }
                                          if (!RegExp(r'[A-Z]').hasMatch(val)) {
                                            return 'Include at least 1 uppercase letter';
                                          }
                                          if (!RegExp(
                                            r'[^A-Za-z0-9]',
                                          ).hasMatch(val)) {
                                            return 'Include at least 1 special character';
                                          }
                                          return null;
                                        },
                                      ),
                                      if (_passwordController
                                          .text
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            _PasswordRuleChip(
                                              label: '8+ chars',
                                              met:
                                                  _passwordController
                                                      .text
                                                      .length >=
                                                  8,
                                            ),
                                            _PasswordRuleChip(
                                              label: '1 uppercase',
                                              met: RegExp(r'[A-Z]').hasMatch(
                                                _passwordController.text,
                                              ),
                                            ),
                                            _PasswordRuleChip(
                                              label: '1 special char',
                                              met: RegExp(r'[^A-Za-z0-9]')
                                                  .hasMatch(
                                                    _passwordController.text,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: AppPrimaryButton(
                                              label: _isSignUpMode
                                                  ? 'Continue'
                                                  : 'Sign In',
                                              isLoading: _isLoading,
                                              onPressed: _submitEmail,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          SizedBox(
                                            height: 50,
                                            width: 50,
                                            child: OutlinedButton(
                                              onPressed: () {
                                                AnalyticsService.instance
                                                    .logButtonTap(
                                                      'signin_close_email_card',
                                                    );
                                                FocusScope.of(
                                                  context,
                                                ).unfocus();
                                                setState(
                                                  () => _emailExpanded = false,
                                                );
                                              },
                                              style: OutlinedButton.styleFrom(
                                                padding: EdgeInsets.zero,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (!_isSignUpMode) ...[
                                        const SizedBox(height: 10),
                                        Center(
                                          child: TextButton(
                                            onPressed: () {
                                              AnalyticsService.instance
                                                  .logButtonTap(
                                                    'signin_forgot_password',
                                                  );
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ForgotPasswordScreen(
                                                        initialEmail:
                                                            _emailController
                                                                .text
                                                                .trim(),
                                                      ),
                                                ),
                                              );
                                            },
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: Text(
                                              'Forgot Password?',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.transparent,
                                                shadows: [
                                                  Shadow(
                                                    color: isDark
                                                        ? Colors.white
                                                        : Colors.black,
                                                    offset: const Offset(0, -3),
                                                  ),
                                                ],
                                                decoration:
                                                    TextDecoration.underline,
                                                decorationColor: isDark
                                                    ? Colors.white
                                                    : Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            : InkWell(
                                onTap: () {
                                  AnalyticsService.instance.logButtonTap(
                                    'signin_continue_with_email',
                                  );
                                  setState(() => _emailExpanded = true);
                                },
                                borderRadius: BorderRadius.circular(999),
                                child: SizedBox(
                                  height: 54,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.email_outlined,
                                        size: 20,
                                        color: isDark
                                            ? Colors.white
                                            : ThemeService.onPrimary,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Continue with Email',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white
                                              : ThemeService.onPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Continue with Google (always visible under the card)
                    SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: _isGoogleLoading ? null : _submitGoogle,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? Colors.white
                              : const Color(0xFF1E1E1E),
                          foregroundColor: isDark
                              ? const Color(0xFF1E1E1E)
                              : Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        icon: _isGoogleLoading
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: isDark
                                      ? const Color(0xFF1E1E1E)
                                      : Colors.white,
                                ),
                              )
                            : const SizedBox(
                                width: 20,
                                height: 20,
                                child: CustomPaint(
                                  painter: _GoogleLogoPainter(),
                                ),
                              ),
                        label: const Text(
                          'Continue with Google',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'By using PaynGuest you agree to our Terms and Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AnimatedSizedBox extends StatelessWidget {
  const AnimatedSizedBox({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      height: height,
    );
  }
}

class _PasswordRuleChip extends StatelessWidget {
  const _PasswordRuleChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = met
        ? const Color(0xFF16A34A)
        : (isDark ? Colors.grey.shade400 : Colors.grey.shade600);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: met
            ? const Color(0xFF16A34A).withValues(alpha: 0.12)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            met ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: met ? FontWeight.w600 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;
    final strokeWidth = w * 0.2;
    final rect = Rect.fromCircle(
      center: center,
      radius: radius - strokeWidth / 2,
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Blue (right & bottom-right)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.25, 1.55, false, paint);

    // Green (bottom-left)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.3, 1.25, false, paint);

    // Yellow (left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.55, 1.05, false, paint);

    // Red (top)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.6, 1.85, false, paint);

    // Horizontal blue bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.5, h * 0.4, w * 0.45, strokeWidth),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
