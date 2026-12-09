import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state_provider.dart';
import '../../services/app_router.dart';
import '../../services/theme_service.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/role_selector.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _step3Key = GlobalKey<FormState>();
  final PageController _pageController = PageController();
  int _step = 0;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  final _pgNameController = TextEditingController();
  final _cityController = TextEditingController();

  UserRole _selectedRole = UserRole.user;
  String _countryCode = '+91';
  DateTime? _dob;
  Gender _gender = Gender.male;
  bool _obscurePassword = true;
  bool _isLoading = false;

  static const List<String> _stepTitles = [
    'Role & Account',
    'Personal Details',
    'Address & PG Info',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _pgNameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 10, now.month, now.day),
    );
    if (picked != null) {
      setState(() => _dob = picked);
    }
  }

  void _nextStep() {
    if (_step == 0) {
      if (_step1Key.currentState != null &&
          !_step1Key.currentState!.validate()) {
        return;
      }
    } else if (_step == 1) {
      if (_step2Key.currentState != null &&
          !_step2Key.currentState!.validate()) {
        return;
      }
      if (_dob == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select your Date of Birth')),
        );
        return;
      }
    } else if (_step == 2) {
      if (_step3Key.currentState != null &&
          !_step3Key.currentState!.validate()) {
        return;
      }
      _submit();
      return;
    }

    setState(() => _step++);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _prevStep() {
    if (_step > 0) {
      setState(() => _step--);
      _pageController.animateToPage(
        _step,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _submit() async {
    setState(() => _isLoading = true);

    final city = _cityController.text.trim();
    final addr = _addressController.text.trim();
    final fullAddress = city.isNotEmpty ? '$addr, $city' : addr;

    final fullPhone = '$_countryCode${_phoneController.text.trim()}';
    final appState = context.read<AppStateProvider>();

    try {
      final isDup = await appState.isPhoneAlreadyRegistered(fullPhone);
      if (isDup) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This mobile number is already registered.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final profile = UserProfile(
        role: _selectedRole,
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        dob: _dob,
        address: fullAddress,
        phone: fullPhone,
        gender: _gender,
      );

      await appState.signUp(
        profile: profile,
        password: _passwordController.text,
      );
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

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Responsive.centeredContainer(
            context: context,
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              if (_step > 0) {
                                _prevStep();
                              } else {
                                context.go(AppRoutes.signIn);
                              }
                            },
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: _step > 0
                                ? 'Previous step'
                                : 'Back to Sign In',
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Create Account',
                              style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                fontStyle: FontStyle.italic,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : ThemeService.onPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: ThemeService.primary.withValues(
                                alpha: isDark ? 0.22 : 0.65,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_step + 1} / ${_stepTitles.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? ThemeService.primary
                                    : ThemeService.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: List.generate(_stepTitles.length, (i) {
                          final active = i <= _step;
                          return Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              height: 6,
                              margin: EdgeInsets.only(
                                right: i < _stepTitles.length - 1 ? 8 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? ThemeService.primary
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.14)
                                          : Colors.black.withValues(
                                              alpha: 0.08,
                                            )),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Step ${_step + 1} of ${_stepTitles.length} • ${_stepTitles[_step]}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.grey.shade300
                              : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      // STEP 1: ROLE + EMAIL + PASSWORD
                      Form(
                        key: _step1Key,
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 16,
                          ),
                          children: [
                            RoleSelector(
                              selectedRole: _selectedRole,
                              onChanged: (role) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedRole = role);
                              },
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Email is required';
                                }
                                final emailRegex = RegExp(
                                  r'^[\w\.-]+@[\w\.-]+\.\w{2,}$',
                                );
                                if (!emailRegex.hasMatch(val.trim())) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                              validator: (val) =>
                                  (val == null || val.length < 6)
                                  ? 'Password must be at least 6 characters'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('Already have an account? '),
                                TextButton(
                                  onPressed: () => context.go(AppRoutes.signIn),
                                  child: const Text('Sign In'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // STEP 2: PERSONAL DETAILS + TAP-TO-SELECT GENDER
                      Form(
                        key: _step2Key,
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 16,
                          ),
                          children: [
                            TextFormField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Full Name',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                  ? 'Full name is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  height: 56,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.grey.shade400,
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _countryCode,
                                      items:
                                          const [
                                                '+91',
                                                '+1',
                                                '+44',
                                                '+971',
                                                '+65',
                                              ]
                                              .map(
                                                (code) => DropdownMenuItem(
                                                  value: code,
                                                  child: Text(
                                                    code,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _countryCode = v);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                                    decoration: const InputDecoration(
                                      labelText: 'Phone Number (10 digits)',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                    ),
                                    validator: (val) {
                                      if (val == null ||
                                          val.trim().length != 10) {
                                        return 'Enter a valid 10-digit phone number';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            InkWell(
                              onTap: _pickDob,
                              borderRadius: BorderRadius.circular(14),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Date of Birth (DOB)',
                                  prefixIcon: Icon(Icons.cake_outlined),
                                  suffixIcon: Icon(
                                    Icons.calendar_today_outlined,
                                  ),
                                ),
                                child: Text(
                                  _dob == null
                                      ? 'Select Date of Birth'
                                      : DateFormat('dd MMM yyyy').format(_dob!),
                                  style: TextStyle(
                                    color: _dob == null
                                        ? Colors.grey.shade600
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _addressController,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Address',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                  ? 'Address is required'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Gender',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: Gender.values
                                  .map(
                                    (g) => ChoiceChip(
                                      label: Text(g.label),
                                      selected: _gender == g,
                                      onSelected: (_) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _gender = g);
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),

                      // STEP 3: ADDRESS & PG INFO
                      Form(
                        key: _step3Key,
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 16,
                          ),
                          children: [
                            if (_selectedRole == UserRole.pgOwner) ...[
                              TextFormField(
                                controller: _pgNameController,
                                decoration: const InputDecoration(
                                  labelText: 'PG Name',
                                  prefixIcon: Icon(Icons.apartment_outlined),
                                ),
                                validator: (val) =>
                                    (val == null || val.trim().isEmpty)
                                    ? 'PG name is required'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                            ],
                            TextFormField(
                              controller: _addressController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: _selectedRole == UserRole.pgOwner
                                    ? 'PG Address'
                                    : 'Address',
                                prefixIcon: const Icon(
                                  Icons.location_on_outlined,
                                ),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                  ? 'Address is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _cityController,
                              decoration: InputDecoration(
                                labelText: _selectedRole == UserRole.pgOwner
                                    ? 'City'
                                    : 'Preferred City',
                                prefixIcon: const Icon(
                                  Icons.location_city_outlined,
                                ),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                  ? 'City is required'
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 8, pad, 16),
                  child: Row(
                    children: [
                      if (_step > 0) ...[
                        Expanded(
                          child: AppOutlinedButton(
                            label: 'Back',
                            onPressed: _prevStep,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: AppPrimaryButton(
                          label: _step < _stepTitles.length - 1
                              ? 'Next'
                              : 'Sign Up as ${_selectedRole.label}',
                          isLoading: _isLoading,
                          onPressed: _nextStep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
