import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/backend_dispatch_service.dart';
import '../../widgets/pg_photo_view.dart';

class OwnerPgFormScreen extends StatefulWidget {
  const OwnerPgFormScreen({super.key, this.existing});

  final PgModel? existing;

  @override
  State<OwnerPgFormScreen> createState() => _OwnerPgFormScreenState();
}

class _OwnerPgFormScreenState extends State<OwnerPgFormScreen> {
  static const Map<String, List<String>> _categorizedFeatures = {
    'Room & Comfort': ['WiFi', 'Power Backup', 'Housekeeping'],
    'Food & Kitchen': ['Kitchen Access', 'RO Water'],
    'Laundry & Care': ['Laundry', 'Washing Machine'],
    'Safety & Parking': ['Parking', 'CCTV', '24/7 Security', 'Biometric Entry'],
    'Lifestyle': ['Gym', 'Workspace'],
  };

  final _formKey = GlobalKey<FormState>();
  final PageController _pageController = PageController();
  int _step = 0;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _rentMinCtrl;
  late final TextEditingController _rentMaxCtrl;
  final TextEditingController _customFeatureCtrl = TextEditingController();

  late String _gender;
  late bool _isAc;
  late bool _hasFood;
  late Set<int> _selectedSharing;
  late Set<String> _selectedFeatures;
  late List<String> _photoUrls;
  final List<XFile> _pickedFiles = [];
  late double _lat;
  late double _lng;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppStateProvider>();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _contactCtrl = TextEditingController(
      text: ex?.contact ?? appState.userProfile?.phone ?? '',
    );
    _addressCtrl = TextEditingController(
      text: ex?.address ?? appState.userProfile?.address ?? '',
    );
    _cityCtrl = TextEditingController(text: ex?.city ?? 'Pollachi');
    _rentMinCtrl = TextEditingController(
      text: ex?.rentMin.toString() ?? '7000',
    );
    _rentMaxCtrl = TextEditingController(
      text: ex?.rentMax.toString() ?? '10000',
    );

    _gender = ex?.gender ?? 'Boys';
    _isAc = ex?.isAc ?? true;
    _hasFood = ex?.hasFood ?? true;
    _selectedSharing = Set<int>.from(ex?.sharingTypes ?? [2, 3]);
    _selectedFeatures = Set<String>.from(
      ex?.features ?? ['WiFi', 'Laundry', 'Parking'],
    );
    _photoUrls = List<String>.from(ex?.photos ?? []);
    _lat = ex?.latitude ?? appState.currentLat ?? 10.6589;
    _lng = ex?.longitude ?? appState.currentLng ?? 77.0087;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _rentMinCtrl.dispose();
    _rentMaxCtrl.dispose();
    _customFeatureCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }
    if (_pickedFiles.isEmpty && _photoUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one PG photo.')),
      );
      return;
    }
    setState(() => _isSaving = true);

    final appState = context.read<AppStateProvider>();
    final uid = appState.userProfile?.uid ?? 'owner_unknown';
    final existingId = widget.existing?.id;
    final nameNorm = _nameCtrl.text.trim().toLowerCase();
    final contactNorm = _contactCtrl.text.trim();
    final addressNorm = _addressCtrl.text.trim().toLowerCase();

    for (final other in appState.ownerPgs) {
      if (other.id == existingId) continue;
      if (other.name.trim().toLowerCase() == nameNorm) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A PG with this name already exists.')),
        );
        return;
      }
      if (other.contact.trim() == contactNorm) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This mobile number is already used by another PG.'),
          ),
        );
        return;
      }
      if (other.address.trim().toLowerCase() == addressNorm) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('A PG at this address already exists.'),
          ),
        );
        return;
      }
    }

    try {
      final pgsRef = FirebaseFirestore.instance.collection('pgs');
      final dupContact = await pgsRef
          .where('contact', isEqualTo: contactNorm)
          .limit(2)
          .get();
      if (dupContact.docs.any((d) => d.id != existingId)) {
        if (mounted) {
          setState(() => _isSaving = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('This mobile number is already registered to a PG.'),
            ),
          );
        }
        return;
      }
    } catch (_) {}

    final pgId =
        existingId ?? 'pg_${uid}_${DateTime.now().millisecondsSinceEpoch}';

    if (_pickedFiles.isNotEmpty) {
      final uploaded = await appState.uploadPgPhotos(pgId, _pickedFiles);
      _photoUrls.addAll(uploaded);
    }

    final pg = PgModel(
      id: pgId,
      ownerId: uid,
      name: _nameCtrl.text.trim(),
      contact: _contactCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      latitude: _lat,
      longitude: _lng,
      rentMin: int.tryParse(_rentMinCtrl.text.trim()) ?? 7000,
      rentMax: int.tryParse(_rentMaxCtrl.text.trim()) ?? 10000,
      gender: _gender,
      sharingTypes: _selectedSharing.toList()..sort(),
      isAc: _isAc,
      hasFood: _hasFood,
      features: _selectedFeatures.toList(),
      photos: _photoUrls,
      favouriteCount: widget.existing?.favouriteCount ?? 0,
    );

    await appState.saveOwnerPg(pg);
    if (widget.existing == null) {
      final profileEmail = appState.userProfile?.email.trim();
      final ownerEmail = (profileEmail != null && profileEmail.isNotEmpty)
          ? profileEmail
          : FirebaseAuth.instance.currentUser?.email;
      BackendDispatchService.instance.notifyNewPgAdded(
        pg: pg,
        ownerEmail: ownerEmail,
        ownerName: appState.userProfile?.name,
      );
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _nextStep() {
    if (_step == 0 && !_formKey.currentState!.validate()) return;
    if (_step < 2) {
      setState(() => _step++);
      _pageController.animateToPage(
        _step,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _save();
    }
  }

  void _prevStep() {
    if (_step > 0) {
      setState(() => _step--);
      _pageController.animateToPage(
        _step,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add Your PG' : 'Edit PG Details'),
      ),
      body: SafeArea(
        child: Responsive.centeredContainer(
          context: context,
          maxWidth: 680,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 8, pad, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: (_step + 1) / 3,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Step ${_step + 1} of 3 • ${['Basic Info', 'Room & Amenities', 'Photos & Location'][_step]}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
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
                    // SLIDE 1: BASIC INFO
                    Form(
                      key: _formKey,
                      child: ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: pad,
                          vertical: 16,
                        ),
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            decoration:
                                const InputDecoration(labelText: 'PG Name'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _contactCtrl,
                            keyboardType: TextInputType.phone,
                            decoration:
                                const InputDecoration(labelText: 'PG Contact'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _addressCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Address'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _cityCtrl,
                            decoration:
                                const InputDecoration(labelText: 'City / Area'),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _rentMinCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Min Rent (₹)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _rentMaxCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Max Rent (₹)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // SLIDE 2: ROOM & AMENITIES
                    ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: pad,
                        vertical: 16,
                      ),
                      children: [
                        const Text(
                          'Gender',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: ['Boys', 'Girls', 'Unisex']
                              .map(
                                (g) => ChoiceChip(
                                  label: Text(g),
                                  selected: _gender == g,
                                  onSelected: (_) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _gender = g);
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Room & Food',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('AC'),
                              selected: _isAc,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _isAc = true);
                              },
                            ),
                            ChoiceChip(
                              label: const Text('Non-AC'),
                              selected: !_isAc,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _isAc = false);
                              },
                            ),
                            ChoiceChip(
                              label: const Text('With Food'),
                              selected: _hasFood,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _hasFood = true);
                              },
                            ),
                            ChoiceChip(
                              label: const Text('Without Food'),
                              selected: !_hasFood,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _hasFood = false);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Sharing Types',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [1, 2, 3, 4].map((s) {
                            final active = _selectedSharing.contains(s);
                            return FilterChip(
                              label: Text('$s Sharing'),
                              selected: active,
                              onSelected: (v) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (v) {
                                    _selectedSharing.add(s);
                                  } else if (_selectedSharing.length > 1) {
                                    _selectedSharing.remove(s);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Amenities & Features (Tap to add)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                        ..._categorizedFeatures.entries.map((entry) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: entry.value.map((feat) {
                                    final active =
                                        _selectedFeatures.contains(feat);
                                    return FilterChip(
                                      label: Text(feat),
                                      selected: active,
                                      onSelected: (v) {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          if (v) {
                                            _selectedFeatures.add(feat);
                                          } else {
                                            _selectedFeatures.remove(feat);
                                          }
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customFeatureCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'Add custom feature...',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              onPressed: () {
                                final txt = _customFeatureCtrl.text.trim();
                                if (txt.isNotEmpty) {
                                  setState(() {
                                    _selectedFeatures.add(txt);
                                    _customFeatureCtrl.clear();
                                  });
                                }
                              },
                              child: const Text('Add'),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // SLIDE 3: PHOTOS & LOCATION
                    ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: pad,
                        vertical: 16,
                      ),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.photo_library_outlined),
                                label: Text(
                                  'Photos (${_photoUrls.length + _pickedFiles.length})',
                                ),
                                onPressed: () async {
                                  final imgs =
                                      await ImagePicker().pickMultiImage();
                                  if (imgs.isNotEmpty) {
                                    setState(() => _pickedFiles.addAll(imgs));
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.location_on_outlined),
                                label: const Text('Pin on Map'),
                                onPressed: () async {
                                  final picked = await showDialog<LatLng>(
                                    context: context,
                                    builder: (dCtx) {
                                      LatLng pin = LatLng(_lat, _lng);
                                      MapLibreMapController? dlgCtrl;
                                      Circle? pinCircle;
                                      return StatefulBuilder(
                                        builder: (dCtx, setDlgState) {
                                          Future<void> updatePin(
                                            LatLng coords,
                                          ) async {
                                            setDlgState(() => pin = coords);
                                            final c = dlgCtrl;
                                            if (c == null) return;
                                            if (pinCircle != null) {
                                              await c.updateCircle(
                                                pinCircle!,
                                                CircleOptions(geometry: coords),
                                              );
                                            } else {
                                              pinCircle = await c.addCircle(
                                                CircleOptions(
                                                  geometry: coords,
                                                  circleRadius: 10,
                                                  circleColor: '#2563EB',
                                                  circleStrokeWidth: 3,
                                                  circleStrokeColor: '#FFFFFF',
                                                ),
                                              );
                                            }
                                          }

                                          return AlertDialog(
                                            title: const Text(
                                              'Tap to Pin PG Location',
                                            ),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 320,
                                                  height: 260,
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      14,
                                                    ),
                                                    child: MapLibreMap(
                                                      initialCameraPosition:
                                                          CameraPosition(
                                                        target: pin,
                                                        zoom: 14,
                                                      ),
                                                      styleString:
                                                          'https://tiles.openfreemap.org/styles/liberty',
                                                      onMapCreated: (c) =>
                                                          dlgCtrl = c,
                                                      onStyleLoadedCallback:
                                                          () => updatePin(pin),
                                                      onMapClick: (_, coords) {
                                                        HapticFeedback
                                                            .selectionClick();
                                                        updatePin(coords);
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  'Lat: ${pin.latitude.toStringAsFixed(5)}  •  Lng: ${pin.longitude.toStringAsFixed(5)}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, pin),
                                                child:
                                                    const Text('Use Location'),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    setState(() {
                                      _lat = picked.latitude;
                                      _lng = picked.longitude;
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Icons.my_location_rounded,
                              size: 16,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Saved coordinates: ${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                HapticFeedback.selectionClick();
                                final appState =
                                    context.read<AppStateProvider>();
                                await appState.detectCurrentLocation();
                                if (!mounted) return;
                                if (appState.currentLat != null &&
                                    appState.currentLng != null) {
                                  setState(() {
                                    _lat = appState.currentLat!;
                                    _lng = appState.currentLng!;
                                  });
                                }
                              },
                              child: const Text('Use GPS'),
                            ),
                          ],
                        ),
                        if (_photoUrls.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 76,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _photoUrls.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (_, i) => ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: PgPhotoView(
                                  source: _photoUrls[i],
                                  width: 76,
                                  height: 76,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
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
                        label: _step < 2 ? 'Next' : 'Save PG Details',
                        isLoading: _isSaving,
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
    );
  }
}

