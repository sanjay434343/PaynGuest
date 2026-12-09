import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/role_selector.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _nameKey = GlobalKey<FormState>();
  final _phoneKey = GlobalKey<FormState>();
  final _addressKey = GlobalKey<FormState>();
  final PageController _pageController = PageController();
  late final FixedExtentScrollController _dayController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _yearController;

  int _step = 0;

  final _nameFocus = FocusNode();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _pgNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();

  UserRole _selectedRole = UserRole.user;
  String _countryCode = '+91';
  bool _isCheckingPhone = false;
  late int _birthDay;
  late int _birthMonth;
  late int _birthYear;
  DateTime? _dob;
  Gender _gender = Gender.male;
  bool _isLoading = false;

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const int _minYear = 1960;
  static const int _maxYear = 2012;
  static const int _totalSteps = 7;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.logScreenView('CompleteProfileScreen');
    final user = FirebaseAuth.instance.currentUser;
    if (user?.displayName != null && user!.displayName!.trim().isNotEmpty) {
      _nameController.text = user.displayName!.trim();
    }
    _birthDay = 1;
    _birthMonth = 1;
    _birthYear = 2002;
    _dob = DateTime(_birthYear, _birthMonth, _birthDay);
    _dayController = FixedExtentScrollController(initialItem: _birthDay - 1);
    _monthController = FixedExtentScrollController(initialItem: _birthMonth - 1);
    _yearController = FixedExtentScrollController(
      initialItem: _maxYear - _birthYear,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    _nameFocus.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _pgNameController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step == 0) {
      HapticFeedback.lightImpact();
      AnalyticsService.instance.logButtonTap('complete_profile_role_next');
      _goToStep(1);
    } else if (_step == 1) {
      if (!_nameKey.currentState!.validate()) return;
      HapticFeedback.lightImpact();
      AnalyticsService.instance.logButtonTap('complete_profile_name_next');
      _goToStep(2);
    } else if (_step == 2) {
      if (!_phoneKey.currentState!.validate() || _isCheckingPhone) return;
      _checkPhoneAndAdvance();
    } else if (_step == 3) {
      HapticFeedback.lightImpact();
      _dob = DateTime(_birthYear, _birthMonth, _birthDay);
      AnalyticsService.instance.logButtonTap('complete_profile_dob_next');
      _goToStep(4);
    } else if (_step == 4) {
      HapticFeedback.lightImpact();
      AnalyticsService.instance.logButtonTap('complete_profile_gender_next');
      _goToStep(5);
    } else if (_step == 5) {
      if (!_addressKey.currentState!.validate()) return;
      HapticFeedback.lightImpact();
      AnalyticsService.instance.logButtonTap('complete_profile_review_next');
      _goToStep(6);
    } else if (_step == 6) {
      HapticFeedback.mediumImpact();
      AnalyticsService.instance.logButtonTap('complete_profile_submit');
      _submit();
    }
  }

  Future<void> _checkPhoneAndAdvance() async {
    final fullPhone = '$_countryCode${_phoneController.text.trim()}';
    setState(() => _isCheckingPhone = true);
    final isDup = await context
        .read<AppStateProvider>()
        .isPhoneAlreadyRegistered(fullPhone);
    if (!mounted) return;
    setState(() => _isCheckingPhone = false);
    if (isDup) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This mobile number is already registered.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    AnalyticsService.instance.logButtonTap('complete_profile_phone_next');
    _goToStep(3);
  }

  void _prevStep() {
    if (_step > 0) {
      HapticFeedback.selectionClick();
      AnalyticsService.instance.logButtonTap('complete_profile_back');
      _goToStep(_step - 1);
    }
  }

  void _goToStep(int target) {
    setState(() => _step = target);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
    if (target == 1) {
      Future.delayed(const Duration(milliseconds: 320), () {
        if (mounted) _nameFocus.requestFocus();
      });
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _submit() async {
    final dob = _dob ?? DateTime(_birthYear, _birthMonth, _birthDay);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _isLoading = true);
    try {
      final profile = UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        role: _selectedRole,
        name: _nameController.text.trim(),
        phone: '$_countryCode${_phoneController.text.trim()}',
        dob: dob,
        gender: _gender,
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),
        emailVerified: user.emailVerified,
        setupCompleted: true,
      );
      await context.read<AppStateProvider>().completeProfile(profile: profile);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _stepHeader({
    required String title,
    required String subtitle,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _previewRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: isLast
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
              ),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    var age = now.year - _birthYear;
    if (now.month < _birthMonth ||
        (now.month == _birthMonth && now.day < _birthDay)) {
      age--;
    }

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Responsive.centeredContainer(
            context: context,
            maxWidth: 560,
            child: Column(
              children: [
                // Top progress bar + counter
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: List.generate(_totalSteps, (i) {
                            final active = i <= _step;
                            return Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOutCubic,
                                height: 5,
                                margin: EdgeInsets.only(
                                  right: i < _totalSteps - 1 ? 6 : 0,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? ThemeService.primary
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.14)
                                          : Colors.black.withValues(alpha: 0.08)),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_step + 1}/$_totalSteps',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.grey.shade300
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                // Step pages
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      // STEP 1: CENTERED ROLE SELECTION
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: pad),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _stepHeader(
                              title: 'How will you use\nPaynGuest?',
                              subtitle:
                                  'Choose whether you are looking for a stay or managing your PG.',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 28),
                            RoleSelector(
                              selectedRole: _selectedRole,
                              onChanged: (role) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedRole = role);
                              },
                            ),
                          ],
                        ),
                      ),

                      // STEP 2: SWEET / GRACEFUL NAME (Hey [Name],)
                      Form(
                        key: _nameKey,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _stepHeader(
                                title: "What's your\nsweet name?",
                                subtitle:
                                    'Your graceful name helps PG owners and hosts greet you warmly.',
                                isDark: isDark,
                              ),
                              const SizedBox(height: 36),
                              GestureDetector(
                                onTap: () => _nameFocus.requestFocus(),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 12,
                                  runSpacing: 10,
                                  children: [
                                    const Text(
                                      'Hey',
                                      style: TextStyle(
                                        fontFamily: 'PlayfairDisplay',
                                        fontStyle: FontStyle.italic,
                                        fontSize: 40,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _nameController.text
                                                .trim()
                                                .isNotEmpty
                                            ? ThemeService.primary
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: _nameController.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? ThemeService.primary
                                              : Colors.grey.shade400,
                                          width: 1.8,
                                        ),
                                      ),
                                      child: IntrinsicWidth(
                                        child: TextFormField(
                                          controller: _nameController,
                                          focusNode: _nameFocus,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          onChanged: (_) => setState(() {}),
                                          style: _nameController.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? const TextStyle(
                                                  fontFamily: 'DancingScript',
                                                  fontSize: 40,
                                                  fontWeight: FontWeight.w700,
                                                  color: ThemeService.onPrimary,
                                                )
                                              : TextStyle(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.grey.shade700,
                                                ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            contentPadding: EdgeInsets.zero,
                                            border: InputBorder.none,
                                            hintText: '• Add name',
                                            hintStyle: TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.grey.shade500,
                                            ),
                                          ),
                                          validator: (val) => (val == null ||
                                                  val.trim().isEmpty)
                                              ? 'Please enter your name'
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      ',',
                                      style: TextStyle(
                                        fontFamily: 'PlayfairDisplay',
                                        fontStyle: FontStyle.italic,
                                        fontSize: 40,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // STEP 3: MOBILE NUMBER
                      Form(
                        key: _phoneKey,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _stepHeader(
                                title: "What's your\nmobile number?",
                                subtitle:
                                    'Used for direct PG callbacks and important stay updates.',
                                isDark: isDark,
                              ),
                              const SizedBox(height: 32),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 56,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF1E293B)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.14)
                                            : Colors.black
                                                .withValues(alpha: 0.12),
                                      ),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: _countryCode,
                                        items: const [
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
                                                    fontWeight: FontWeight.w600,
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
                                        labelText: 'Mobile Number',
                                        hintText: 'e.g. 9876543210',
                                        prefixIcon: Icon(Icons.phone_outlined),
                                      ),
                                      validator: (val) =>
                                          (val == null ||
                                                  val.trim().length != 10)
                                              ? 'Enter a valid 10-digit mobile number'
                                              : null,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // STEP 4: BIRTH YEAR WHEEL (LIKE REFERENCE)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: pad,
                          vertical: 24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _stepHeader(
                              title: 'What year were\nyou born?',
                              subtitle:
                                  'Helps personalize your stay recommendations.',
                              isDark: isDark,
                            ),
                            const Spacer(),
                            SizedBox(
                              height: 240,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ListWheelScrollView.useDelegate(
                                          controller: _dayController,
                                          itemExtent: 48,
                                          perspective: 0.002,
                                          diameterRatio: 1.6,
                                          physics:
                                              const FixedExtentScrollPhysics(
                                            parent: BouncingScrollPhysics(),
                                          ),
                                          onSelectedItemChanged: (idx) {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _birthDay = (idx % 31) + 1;
                                              _dob = DateTime(
                                                _birthYear,
                                                _birthMonth,
                                                _birthDay,
                                              );
                                            });
                                          },
                                          childDelegate:
                                              ListWheelChildLoopingListDelegate(
                                            children: List.generate(31, (idx) {
                                              final d = idx + 1;
                                              final selected = d == _birthDay;
                                              return Center(
                                                child: Text(
                                                  d.toString().padLeft(2, '0'),
                                                  style: TextStyle(
                                                    fontSize:
                                                        selected ? 22 : 16,
                                                    fontWeight: selected
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? (isDark
                                                            ? Colors.white
                                                            : const Color(
                                                                0xFF0F172A,
                                                              ))
                                                        : Colors.grey.shade500,
                                                  ),
                                                ),
                                              );
                                            }),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: ListWheelScrollView.useDelegate(
                                          controller: _monthController,
                                          itemExtent: 48,
                                          perspective: 0.002,
                                          diameterRatio: 1.6,
                                          physics:
                                              const FixedExtentScrollPhysics(
                                            parent: BouncingScrollPhysics(),
                                          ),
                                          onSelectedItemChanged: (idx) {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _birthMonth = (idx % 12) + 1;
                                              _dob = DateTime(
                                                _birthYear,
                                                _birthMonth,
                                                _birthDay,
                                              );
                                            });
                                          },
                                          childDelegate:
                                              ListWheelChildLoopingListDelegate(
                                            children: List.generate(12, (idx) {
                                              final m = idx + 1;
                                              final selected = m == _birthMonth;
                                              return Center(
                                                child: Text(
                                                  _months[idx],
                                                  style: TextStyle(
                                                    fontSize:
                                                        selected ? 22 : 16,
                                                    fontWeight: selected
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? (isDark
                                                            ? Colors.white
                                                            : const Color(
                                                                0xFF0F172A,
                                                              ))
                                                        : Colors.grey.shade500,
                                                  ),
                                                ),
                                              );
                                            }),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: ListWheelScrollView.useDelegate(
                                          controller: _yearController,
                                          itemExtent: 48,
                                          perspective: 0.002,
                                          diameterRatio: 1.6,
                                          physics:
                                              const FixedExtentScrollPhysics(
                                            parent: BouncingScrollPhysics(),
                                          ),
                                          onSelectedItemChanged: (idx) {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _birthYear = _maxYear - idx;
                                              _dob = DateTime(
                                                _birthYear,
                                                _birthMonth,
                                                _birthDay,
                                              );
                                            });
                                          },
                                          childDelegate:
                                              ListWheelChildBuilderDelegate(
                                            childCount: _maxYear - _minYear + 1,
                                            builder: (context, idx) {
                                              final yr = _maxYear - idx;
                                              final selected = yr == _birthYear;
                                              return Center(
                                                child: Text(
                                                  '$yr',
                                                  style: TextStyle(
                                                    fontSize:
                                                        selected ? 22 : 16,
                                                    fontWeight: selected
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? (isDark
                                                            ? Colors.white
                                                            : const Color(
                                                                0xFF0F172A,
                                                              ))
                                                        : Colors.grey.shade500,
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                          ],
                        ),
                      ),

                      // STEP 5: GENDER
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: pad,
                          vertical: 24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _stepHeader(
                              title: 'How do you\nidentify?',
                              subtitle:
                                  'Helps us match you with Boys, Girls, or Unisex PGs.',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 36),
                            Row(
                              children: Gender.values.map((g) {
                                final selected = _gender == g;
                                final assetPath = switch (g) {
                                  Gender.male => 'assets/images/male.png',
                                  Gender.female => 'assets/images/women.png',
                                  Gender.other => null,
                                };
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: g != Gender.values.last ? 10 : 0,
                                    ),
                                    child: InkWell(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        setState(() => _gender = g);
                                      },
                                      borderRadius: BorderRadius.circular(18),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        height: 150,
                                        padding: const EdgeInsets.fromLTRB(
                                          8,
                                          14,
                                          8,
                                          0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? ThemeService.primary
                                                  .withValues(alpha: 0.22)
                                              : (isDark
                                                  ? const Color(0xFF1E293B)
                                                  : Colors.white),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: selected
                                                ? ThemeService.primary
                                                : (isDark
                                                    ? Colors.white
                                                        .withValues(alpha: 0.12)
                                                    : const Color(0xFFE2E8F0)),
                                            width: selected ? 2.2 : 1,
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              g.label,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: isDark
                                                    ? Colors.white
                                                    : const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const Spacer(),
                                            if (assetPath != null)
                                              Image.asset(
                                                assetPath,
                                                height: 92,
                                                fit: BoxFit.contain,
                                                alignment:
                                                    Alignment.bottomCenter,
                                              )
                                            else
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 18,
                                                ),
                                                child: Icon(
                                                  Icons.diversity_3_rounded,
                                                  size: 46,
                                                  color: selected
                                                      ? (isDark
                                                          ? ThemeService.primary
                                                          : const Color(
                                                              0xFF0F172A,
                                                            ))
                                                      : Colors.grey.shade500,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),

                      // STEP 6: ADDRESS & PG INFO
                      Form(
                        key: _addressKey,
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 24,
                          ),
                          children: [
                            _stepHeader(
                              title: 'Where are\nyou based?',
                              subtitle: _selectedRole == UserRole.pgOwner
                                  ? 'Add your PG name and address so tenants can find you.'
                                  : 'Helps us surface nearby PGs in your area.',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 24),
                            if (_selectedRole == UserRole.pgOwner) ...[
                              TextFormField(
                                controller: _pgNameController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'PG / Hostel Name',
                                  hintText: 'e.g. GreenView Residency',
                                  prefixIcon: Icon(Icons.apartment_rounded),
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
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Street / Area Address',
                                hintText: 'e.g. 12th Main, Indiranagar',
                                prefixIcon: Icon(Icons.home_outlined),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                      ? 'Address is required'
                                      : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _cityController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'City',
                                hintText: 'e.g. Bengaluru',
                                prefixIcon: Icon(Icons.location_city_outlined),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty)
                                      ? 'City is required'
                                      : null,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Quick pick city',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                'Bengaluru',
                                'Chennai',
                                'Coimbatore',
                                'Pollachi',
                                'Hyderabad',
                                'Pune',
                              ]
                                  .map(
                                    (c) => ActionChip(
                                      label: Text(
                                        c,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _cityController.text = c);
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),

                      // STEP 7: PREVIEW ALL INPUTS
                      ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: pad,
                          vertical: 24,
                        ),
                        children: [
                          _stepHeader(
                            title: 'Review your\ndetails',
                            subtitle:
                                'Everything looks good? Tap Save & Continue to proceed.',
                            isDark: isDark,
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.1)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              children: [
                                _previewRow(
                                  'Role',
                                  _selectedRole == UserRole.pgOwner
                                      ? 'PG Owner'
                                      : 'User',
                                ),
                                _previewRow('Name', _nameController.text.trim()),
                                _previewRow(
                                    'Mobile', _phoneController.text.trim()),
                                _previewRow(
                                  'Date of Birth',
                                  '${_birthDay.toString().padLeft(2, '0')} ${_months[_birthMonth - 1]} $_birthYear ($age yrs)',
                                ),
                                _previewRow('Gender', _gender.label),
                                if (_selectedRole == UserRole.pgOwner &&
                                    _pgNameController.text.trim().isNotEmpty)
                                  _previewRow(
                                      'PG Name', _pgNameController.text.trim()),
                                _previewRow(
                                    'Address', _addressController.text.trim()),
                                _previewRow(
                                  'City',
                                  _cityController.text.trim(),
                                  isLast: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Bottom navigation bar
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 8, pad, 20),
                  child: Row(
                    children: [
                      if (_step > 0) ...[
                        SizedBox(
                          height: 52,
                          width: 52,
                          child: OutlinedButton(
                            onPressed: _isLoading ? null : _prevStep,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: const CircleBorder(),
                            ),
                            child: const Icon(Icons.arrow_back_ios_new_rounded,
                                size: 18),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: _isLoading ? null : _nextStep,
                            style: FilledButton.styleFrom(
                              backgroundColor: isDark
                                  ? ThemeService.primary
                                  : const Color(0xFF0F172A),
                              foregroundColor: isDark
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _step < _totalSteps - 1
                                            ? 'Next'
                                            : 'Save & Continue',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (_step < _totalSteps - 1) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.arrow_forward_rounded,
                                            size: 18),
                                      ],
                                    ],
                                  ),
                          ),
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
