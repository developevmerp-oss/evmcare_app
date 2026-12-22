import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/profile_sync_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/login_screen.dart';

/// Exact port of `Fragment_Settings.java`.
class SettingsScreen extends StatelessWidget {
  final VoidCallback onMenuPressed;
  final VoidCallback onProfileUpdated;

  const SettingsScreen({
    super.key,
    required this.onMenuPressed,
    required this.onProfileUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    const div = Divider(height: 1, thickness: 0.7, color: Color(0xFF616161));
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblSetting'),
                onMenu: onMenuPressed,
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    14,
                    14,
                    MediaQuery.paddingOf(context).bottom + 14,
                  ),
                  children: [
                    EvmCard(
                      borderRadius: 11,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SettingsTile(
                            assetIcon: 'assets/images/ic_user_for_settings.png',
                            fallbackIcon: Icons.person_outline,
                            title: s.get('lblPersonalInfo'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(
                                    onProfileUpdated: onProfileUpdated),
                              ),
                            ),
                          ),
                          div,
                          _SettingsTile(
                            assetIcon: 'assets/images/emergency.png',
                            fallbackIcon: Icons.emergency_outlined,
                            title: s.get('lblEmergencyInfo'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EmergencyInfoScreen(),
                              ),
                            ),
                          ),
                          div,
                          _SettingsTile(
                            assetIcon: 'assets/images/ic_lock.png',
                            fallbackIcon: Icons.lock_outline,
                            title: s.get('lblChangePass'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ChangePasswordScreen(),
                              ),
                            ),
                          ),
                          div,
                          _SettingsTile(
                            assetIcon: 'assets/images/ic_info.png',
                            fallbackIcon: Icons.info_outline,
                            title: s.get('lblAboutUs'),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const AboutUsScreen()),
                            ),
                          ),
                          div,
                          _SettingsTile(
                            assetIcon: 'assets/images/ic_contract.png',
                            fallbackIcon: Icons.description_outlined,
                            title: s.get('lblTermsAndCondition'),
                            onTap: () => launchUrl(
                              Uri.parse(
                                  'https://evmcare.com/termsnconditions.html'),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                          div,
                          _SettingsTile(
                            assetIcon: 'assets/images/privacy_policy_icon.png',
                            fallbackIcon: Icons.privacy_tip_outlined,
                            title: s.get('lblPrivacyPolicy'),
                            onTap: () => launchUrl(
                              Uri.parse(
                                  'https://evmcare.com/privacypolicy.html'),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String assetIcon;
  final IconData fallbackIcon;
  final String title;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.assetIcon,
    required this.fallbackIcon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Image.asset(
        assetIcon,
        width: 24,
        height: 24,
        errorBuilder: (_, __, ___) =>
            Icon(fallbackIcon, color: AppColors.blue),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: AppColors.black,
        ),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.greyDark),
      onTap: onTap,
    );
  }
}

/// Exact port of `Fragment_Profile.java`.
class ProfileScreen extends StatefulWidget {
  final VoidCallback onProfileUpdated;
  const ProfileScreen({super.key, required this.onProfileUpdated});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  int _avatarEpoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileSyncService.instance.version.addListener(_onRemoteProfileChanged);
    _loadProfile();
  }

  @override
  void dispose() {
    ProfileSyncService.instance.version.removeListener(_onRemoteProfileChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadProfile();
    }
  }

  void _onRemoteProfileChanged() {
    final latest = ProfileSyncService.instance.latestProfile;
    if (!mounted || latest == null) return;
    setState(() {
      _profile = Map<String, dynamic>.from(latest);
      _loading = false;
      _avatarEpoch++;
    });
  }

  Future<void> _loadProfile() async {
    if (_profile == null) {
      setState(() => _loading = true);
    }
    AuthNetworkImage.refreshCache(
      ApiEndpoints.getPatientProfile,
      queryParams: const {'docType': 'ProfilePic'},
      force: true,
    );
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.getProfile);
      if (!mounted) return;
      if (res is Map) {
        final p = Map<String, dynamic>.from(res);
        final prefs = AppPreferences.instance;
        await prefs.setId(int.tryParse(p['id']?.toString() ?? '0') ?? 0);
        await prefs.setFirstName(p['first_name']?.toString() ?? '');
        await prefs.setLastName(p['last_name']?.toString() ?? '');
        await prefs.setMobile(p['mobile']?.toString() ?? '');
        await prefs.setEmail(p['email']?.toString() ?? '');
        widget.onProfileUpdated();
        setState(() {
          _profile = p;
          _loading = false;
          _avatarEpoch++;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = _profile ?? {};
    final genderInt = int.tryParse(p['gender']?.toString() ?? '0') ?? 0;
    final genderStr = genderInt == 1
        ? s.get('lblMale')
        : genderInt == 2
            ? s.get('lblFemale')
            : s.get('lblAny');
    final maritalInt = int.tryParse(p['marital_status']?.toString() ?? '0') ?? 0;
    final maritalStr = maritalInt == 1 ? 'Married' : 'Unmarried';
    final nat = p['nationality']?.toString() ?? 'null';

    return Scaffold(
      backgroundColor: AppColors.white,
      floatingActionButton: _profile == null
          ? null
          : FloatingActionButton(
              backgroundColor: AppColors.darkBlue,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              onPressed: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) =>
                        ProfileUpdateScreen(profileObj: _profile!),
                  ),
                );
                if (updated == true) _loadProfile();
              },
              child: const Icon(Icons.edit),
            ),
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblProfile'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularLoader())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          MediaQuery.paddingOf(context).bottom + 84,
                        ),
                        children: [
                          Center(
                            child: AuthNetworkImage(
                              key: ValueKey('profile-pic-$_avatarEpoch'),
                              endpoint: ApiEndpoints.getPatientProfile,
                              queryParams: const {'docType': 'ProfilePic'},
                              placeholderAsset: 'assets/images/user_image.jpeg',
                              width: 100,
                              height: 100,
                              circular: true,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _heading('Basic Details'),
                          _kv(s.get('lblName'),
                              '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'),
                          _kv(s.get('lblEmail'), p['email']?.toString()),
                          _kv(s.get('lblMobile'), p['mobile']?.toString()),
                          _kv(s.get('lblBirthDate'), p['dob']?.toString()),
                          _kv(s.get('lblGender'), genderStr),
                          _kv('Middle Name', p['grand_father_name']?.toString()),
                          _kv('Mother Name', p['mother_name']?.toString()),
                          _kv(
                              'Religion',
                              p['religion_id']?.toString() == 'null'
                                  ? ''
                                  : p['religion_id']?.toString()),
                          if (nat != 'null' && nat.isNotEmpty)
                            _kv('Nationality', nat),
                          _kv('Marital Status', maritalStr),
                          const Divider(
                              height: 24, color: AppColors.cardStroke),
                          _heading('Contact Address'),
                          _kv(
                            s.get('lblAddress'),
                            [
                              p['house_no'],
                              p['street'],
                              p['city'],
                              p['region'],
                              p['country'],
                              p['pincode'],
                            ]
                                .where((e) =>
                                    e != null &&
                                    e.toString().isNotEmpty &&
                                    e.toString() != 'null')
                                .join(', '),
                          ),
                          const Divider(
                              height: 24, color: AppColors.cardStroke),
                          _heading('Insurance Details'),
                          _kv('Insurance Provider',
                              p['insaurance_provider_name']?.toString()),
                          _kv('Policy Type', p['insaurance_type']?.toString()),
                          _kv('TIN', p['insaurance_tin']?.toString()),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heading(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.blue,
          ),
        ),
      );

  Widget _kv(String k, String? v) {
    final display = (v == null || v.isEmpty || v == 'null') ? '-' : v;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(k,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: AppColors.greyDark)),
          ),
          Expanded(
              child: Text(display,
                  style: const TextStyle(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

/// Exact port of `Fragment_Profile_Update.java`.
class ProfileUpdateScreen extends StatefulWidget {
  final Map<String, dynamic> profileObj;
  const ProfileUpdateScreen({super.key, required this.profileObj});

  @override
  State<ProfileUpdateScreen> createState() => _ProfileUpdateScreenState();
}

class _ProfileUpdateScreenState extends State<ProfileUpdateScreen> {
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _middleCtrl;
  late final TextEditingController _motherCtrl;
  late final TextEditingController _houseCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _insProvCtrl;
  late final TextEditingController _insTypeCtrl;
  late final TextEditingController _insTinCtrl;

  String _dob = '';
  int _genderIdx = 0; // 0=Any, 1=Male, 2=Female
  int _religionId = 1;
  int _nationalityId = 0;
  int _maritalIdx = 0; // 0=Married(1), 1=Unmarried(2)
  int _regionId = 0;
  int _cityId = 0;

  List<Map<String, dynamic>> _countries = [];
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];
  File? _croppedImage;

  static const _religions = [
    'Orthodox',
    'Muslim',
    'Catholic',
    'Protestant',
    'Local beliefs',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.profileObj;
    _firstCtrl = TextEditingController(text: p['first_name']?.toString() ?? '');
    _lastCtrl = TextEditingController(text: p['last_name']?.toString() ?? '');
    _emailCtrl = TextEditingController(text: p['email']?.toString() ?? '');
    _middleCtrl =
        TextEditingController(text: p['grand_father_name']?.toString() ?? '');
    _motherCtrl =
        TextEditingController(text: p['mother_name']?.toString() ?? '');
    _houseCtrl = TextEditingController(text: p['house_no']?.toString() ?? '');
    _streetCtrl = TextEditingController(text: p['street']?.toString() ?? '');
    _insProvCtrl = TextEditingController(
        text: p['insaurance_provider_name']?.toString() ?? '');
    _insTypeCtrl =
        TextEditingController(text: p['insaurance_type']?.toString() ?? '');
    _insTinCtrl =
        TextEditingController(text: p['insaurance_tin']?.toString() ?? '');

    _dob = p['dob']?.toString() ?? '';
    final rawGender = int.tryParse(p['gender']?.toString() ?? '0') ?? 0;
    _genderIdx = (rawGender >= 0 && rawGender <= 2) ? rawGender : 0;
    final rawRel = p['religion_id']?.toString() ?? '';
    final relIdx = _religions.indexOf(rawRel);
    _religionId = relIdx >= 0
        ? relIdx + 1
        : (int.tryParse(rawRel) ?? 1).clamp(1, _religions.length);
    final ms = int.tryParse(p['marital_status']?.toString() ?? '1') ?? 1;
    _maritalIdx = (ms - 1).clamp(0, 1);
    _nationalityId =
        int.tryParse(p['nationality_id']?.toString() ?? '0') ?? 0;
    _regionId = int.tryParse(p['region_id']?.toString() ?? '0') ?? 0;
    _cityId = int.tryParse(p['city_id']?.toString() ?? '0') ?? 0;

    _loadCountriesAndRegions();
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _emailCtrl.dispose();
    _middleCtrl.dispose();
    _motherCtrl.dispose();
    _houseCtrl.dispose();
    _streetCtrl.dispose();
    _insProvCtrl.dispose();
    _insTypeCtrl.dispose();
    _insTinCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCountriesAndRegions() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.get(ApiEndpoints.countryList),
        ApiClient.instance
            .get(ApiEndpoints.regionList, paramString: 'country_id=1'),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) {
          _countries = (results[0] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[1] is List) {
          _regions = (results[1] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      });
      if (_regionId != 0) _loadCities(_regionId);
    } catch (_) {}
  }

  Future<void> _loadCities(int regionId) async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.cityList, paramString: 'region_id=$regionId');
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _cities = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _pickAndCropImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      maxWidth: 800,
      maxHeight: 800,
      compressQuality: 85,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Edit Photo',
          toolbarColor: AppColors.darkBlue,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.primary,
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: 'Edit Photo',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );
    if (cropped != null && mounted) {
      setState(() => _croppedImage = File(cropped.path));
    }
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_firstCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterFirstName'));
      return;
    }
    if (_lastCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterLastName'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      if (_croppedImage != null) {
        await ApiClient.instance.uploadFile(
          ApiEndpoints.uploadPatientProfile,
          file: _croppedImage!,
          docType: 'ProfilePic',
        );
        final uploadedBytes = await _croppedImage!.readAsBytes();
        AuthNetworkImage.seedCache(
          ApiEndpoints.getPatientProfile,
          const {'docType': 'ProfilePic'},
          uploadedBytes,
        );
      }

      final payload = Map<String, dynamic>.from(widget.profileObj);
      void setIfPresent(String k, dynamic val) {
        if (payload.containsKey(k)) payload[k] = val;
      }

      setIfPresent('first_name', _firstCtrl.text.trim());
      setIfPresent('last_name', _lastCtrl.text.trim());
      setIfPresent('email', _emailCtrl.text.trim());
      setIfPresent('dob', _dob);
      setIfPresent('gender', _croppedImage == null ? _genderIdx : _genderIdx + 1);
      setIfPresent('grand_father_name', _middleCtrl.text.trim());
      setIfPresent('mother_name', _motherCtrl.text.trim());
      setIfPresent(
          'religion_id',
          _religions[(_religionId - 1).clamp(0, _religions.length - 1)]);
      if (_nationalityId != 0) setIfPresent('nationality_id', _nationalityId);
      setIfPresent('marital_status', _maritalIdx + 1);
      if (_houseCtrl.text.trim().isNotEmpty) {
        setIfPresent('house_no', int.tryParse(_houseCtrl.text.trim()) ?? 0);
      }
      setIfPresent('street', _streetCtrl.text.trim());
      setIfPresent('region_id', _regionId);
      setIfPresent('city_id', _cityId);
      setIfPresent('insaurance_provider_name', _insProvCtrl.text.trim());
      setIfPresent('insaurance_type', _insTypeCtrl.text.trim());
      setIfPresent('insaurance_tin', _insTinCtrl.text.trim());

      final res = await ApiClient.instance.post(
        ApiEndpoints.saveProfile,
        body: payload,
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['obj']?.toString() ?? e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Widget _sectionHeading(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.blue,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblUpdateProfile'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Stack(
                          children: [
                            _croppedImage != null
                                ? ClipOval(
                                    child: Image.file(_croppedImage!,
                                        width: 100,
                                        height: 100,
                                        fit: BoxFit.cover))
                                : AuthNetworkImage(
                                    endpoint: ApiEndpoints.getPatientProfile,
                                    queryParams: const {'docType': 'ProfilePic'},
                                    placeholderAsset:
                                        'assets/images/user_image.jpeg',
                                    width: 100,
                                    height: 100,
                                    circular: true,
                                  ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: CircleAvatar(
                                backgroundColor: AppColors.blue,
                                radius: 18,
                                child: IconButton(
                                  icon: const Icon(Icons.camera_alt,
                                      color: Colors.white, size: 18),
                                  onPressed: _pickAndCropImage,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _sectionHeading('Basic Details'),
                      TextField(
                        controller: _firstCtrl,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblFirstName')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _lastCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: s.get('lblLastName')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: s.get('lblEmail')),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: DateTime(1995),
                            firstDate: DateTime(1920),
                            lastDate: DateTime.now(),
                          );
                          if (d != null && mounted) {
                            setState(() => _dob =
                                '${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}/${d.year}');
                          }
                        },
                        child: InputDecorator(
                          decoration: evmRoundedInputDecoration(
                            hint: s.get('lblBirthDate'),
                            suffixIcon: const Icon(Icons.calendar_today,
                                size: 18, color: AppColors.blue),
                          ),
                          child: Text(_dob.isEmpty ? s.get('lblBirthDate') : _dob),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: (_genderIdx >= 0 && _genderIdx <= 2)
                            ? _genderIdx
                            : 0,
                        decoration:
                            evmRoundedInputDecoration(hint: s.get('lblGender')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblAny'))),
                          DropdownMenuItem(
                              value: 1, child: Text(s.get('lblMale'))),
                          DropdownMenuItem(
                              value: 2, child: Text(s.get('lblFemale'))),
                        ],
                        onChanged: (v) =>
                            setState(() => _genderIdx = v ?? 0),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _middleCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: 'Middle Name'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _motherCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: 'Mother Name'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _religionId.clamp(1, _religions.length),
                        decoration:
                            evmRoundedInputDecoration(hint: 'Religion'),
                        items: List.generate(
                          _religions.length,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(_religions[i]),
                          ),
                        ),
                        onChanged: (v) => setState(() => _religionId = v ?? 1),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _countries.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _nationalityId)
                            ? _nationalityId
                            : 0,
                        isExpanded: true,
                        decoration:
                            evmRoundedInputDecoration(hint: 'Nationality'),
                        items: [
                          const DropdownMenuItem(
                              value: 0, child: Text('Select Nationality')),
                          ..._countries.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) =>
                            setState(() => _nationalityId = v ?? 0),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _maritalIdx.clamp(0, 1),
                        decoration:
                            evmRoundedInputDecoration(hint: 'Marital Status'),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Married')),
                          DropdownMenuItem(value: 1, child: Text('Unmarried')),
                        ],
                        onChanged: (v) => setState(() => _maritalIdx = v ?? 0),
                      ),
                      _sectionHeading('Contact Address'),
                      TextField(
                        controller: _houseCtrl,
                        keyboardType: TextInputType.number,
                        decoration: evmRoundedInputDecoration(hint: 'House No'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _streetCtrl,
                        decoration: evmRoundedInputDecoration(hint: 'Street'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _regions.any((r) =>
                                int.tryParse(r['id']?.toString() ?? '0') ==
                                _regionId)
                            ? _regionId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectRegion')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectRegion'))),
                          ..._regions.map((r) => DropdownMenuItem(
                                value:
                                    int.tryParse(r['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(r['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _regionId = v ?? 0;
                            _cityId = 0;
                            _cities = [];
                          });
                          if (_regionId != 0) _loadCities(_regionId);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _cities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _cityId)
                            ? _cityId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectCity')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectCity'))),
                          ..._cities.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) => setState(() => _cityId = v ?? 0),
                      ),
                      _sectionHeading('Insurance Details'),
                      TextField(
                        controller: _insProvCtrl,
                        decoration: evmRoundedInputDecoration(
                            hint: 'Insurance Provider'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _insTypeCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: 'Policy Type'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _insTinCtrl,
                        decoration: evmRoundedInputDecoration(hint: 'TIN'),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: EvmGradientButton(
                    text: s.get('lblSaveProfile'),
                    onPressed: _save,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Exact port of `Fragment_Emergency_Info.java`.
class EmergencyInfoScreen extends StatefulWidget {
  const EmergencyInfoScreen({super.key});

  @override
  State<EmergencyInfoScreen> createState() => _EmergencyInfoScreenState();
}

class _EmergencyInfoScreenState extends State<EmergencyInfoScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileSyncService.instance.version.addListener(_onRemoteProfileChanged);
    _load();
  }

  @override
  void dispose() {
    ProfileSyncService.instance.version.removeListener(_onRemoteProfileChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _load();
    }
  }

  void _onRemoteProfileChanged() {
    final latest = ProfileSyncService.instance.latestProfile;
    if (!mounted || latest == null) return;
    setState(() {
      _profile = Map<String, dynamic>.from(latest);
      _loading = false;
    });
  }

  Future<void> _load() async {
    if (_profile == null) {
      setState(() => _loading = true);
    }
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.getProfile);
      if (!mounted) return;
      if (res is Map) {
        setState(() {
          _profile = Map<String, dynamic>.from(res);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = _profile ?? {};
    final addr = [
      p['emergency_contact_house_no'],
      p['emergency_contact_street'],
      p['emergencyContactCity'],
      p['emergencyContactRegion'],
      p['emergencyContactCountry'],
      p['emergency_contact_pincode'],
    ]
        .where((e) =>
            e != null && e.toString().isNotEmpty && e.toString() != 'null')
        .join(', ');

    return Scaffold(
      backgroundColor: AppColors.white,
      floatingActionButton: _profile == null
          ? null
          : FloatingActionButton(
              backgroundColor: AppColors.darkBlue,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              onPressed: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) =>
                        EmergencyInfoUpdateScreen(profileObj: _profile!),
                  ),
                );
                if (updated == true) _load();
              },
              child: const Icon(Icons.edit),
            ),
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblEmergencyInfo'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularLoader())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          MediaQuery.paddingOf(context).bottom + 84,
                        ),
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Basic Details',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.blue,
                              ),
                            ),
                          ),
                          _row(s.get('lblFirstName'),
                              p['emergency_contact_first_name']),
                          _row(s.get('lblLastName'),
                              p['emergency_contact_last_name']),
                          _row(
                              s.get('lblEmail'), p['emergency_contact_email']),
                          _row(
                              s.get('lblMobile'), p['emergency_contact_mobile']),
                          _row('Religion', p['emergency_contact_religion']),
                          _row('Residence No',
                              p['emergency_contact_residence_no']),
                          const Divider(
                              height: 24, color: AppColors.cardStroke),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Contact Address',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.blue,
                              ),
                            ),
                          ),
                          _row(s.get('lblAddress'), addr),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(String k, dynamic v) {
    final txt = (v == null || v.toString().isEmpty || v.toString() == 'null')
        ? '-'
        : v.toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: MediaQuery.sizeOf(context).width < 360 ? 110 : 130,
              child: Text(k,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.greyDark))),
          Expanded(child: Text(txt)),
        ],
      ),
    );
  }
}

/// Exact port of `Fragment_Emergency_Info_Update.java`.
class EmergencyInfoUpdateScreen extends StatefulWidget {
  final Map<String, dynamic> profileObj;
  const EmergencyInfoUpdateScreen({super.key, required this.profileObj});

  @override
  State<EmergencyInfoUpdateScreen> createState() =>
      _EmergencyInfoUpdateScreenState();
}

class _EmergencyInfoUpdateScreenState extends State<EmergencyInfoUpdateScreen> {
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _mobileCtrl;
  late final TextEditingController _resCtrl;
  late final TextEditingController _houseCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _pinCtrl;

  List<Map<String, dynamic>> _countries = [];
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];
  int _countryId = 0;
  int _regionId = 0;
  int _cityId = 0;
  String _religion = 'Orthodox';

  static const _religions = [
    'Orthodox',
    'Muslim',
    'Catholic',
    'Protestant',
    'Local beliefs',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.profileObj;
    _firstCtrl = TextEditingController(
        text: p['emergency_contact_first_name']?.toString() ?? '');
    _lastCtrl = TextEditingController(
        text: p['emergency_contact_last_name']?.toString() ?? '');
    _emailCtrl = TextEditingController(
        text: p['emergency_contact_email']?.toString() ?? '');
    _mobileCtrl = TextEditingController(
        text: p['emergency_contact_mobile']?.toString() ?? '');
    _resCtrl = TextEditingController(
        text: p['emergency_contact_residence_no']?.toString() ?? '');
    _houseCtrl = TextEditingController(
        text: p['emergency_contact_house_no']?.toString() ?? '');
    _streetCtrl = TextEditingController(
        text: p['emergency_contact_street']?.toString() ?? '');
    _pinCtrl = TextEditingController(
        text: p['emergency_contact_pincode']?.toString() ?? '');

    _countryId = int.tryParse(
            p['emergency_contact_country_id']?.toString() ?? '0') ??
        0;
    _regionId = int.tryParse(
            p['emergency_contact_region_id']?.toString() ?? '0') ??
        0;
    _cityId =
        int.tryParse(p['emergency_contact_city_id']?.toString() ?? '0') ?? 0;
    final rel = p['emergency_contact_religion']?.toString() ?? '';
    if (_religions.contains(rel)) _religion = rel;
    _loadCountries();
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _emailCtrl.dispose();
    _mobileCtrl.dispose();
    _resCtrl.dispose();
    _houseCtrl.dispose();
    _streetCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCountries() async {
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.countryList);
      if (mounted && res is List) {
        setState(() {
          _countries =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
      if (_countryId != 0) _loadRegions(_countryId);
    } catch (_) {}
  }

  Future<void> _loadRegions(int cid) async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.regionList, paramString: 'country_id=$cid');
      if (mounted && res is List) {
        setState(() {
          _regions =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
      if (_regionId != 0) _loadCities(_regionId);
    } catch (_) {}
  }

  Future<void> _loadCities(int rid) async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.cityList, paramString: 'region_id=$rid');
      if (mounted && res is List) {
        setState(() {
          _cities =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_firstCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterFirstName'));
      return;
    }
    if (_lastCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterLastName'));
      return;
    }
    if (_emailCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterEmail'));
      return;
    }
    if (_mobileCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterMobile'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final payload = Map<String, dynamic>.from(widget.profileObj);
      void setIfPresent(String k, dynamic v) {
        if (payload.containsKey(k)) payload[k] = v;
      }

      setIfPresent('emergency_contact_first_name', _firstCtrl.text.trim());
      setIfPresent('emergency_contact_last_name', _lastCtrl.text.trim());
      setIfPresent('emergency_contact_email', _emailCtrl.text.trim());
      setIfPresent('emergency_contact_mobile', _mobileCtrl.text.trim());
      setIfPresent('emergency_contact_residence_no', _resCtrl.text.trim());
      setIfPresent('emergency_contact_religion', _religion);
      setIfPresent('emergency_contact_house_no', _houseCtrl.text.trim());
      setIfPresent('emergency_contact_street', _streetCtrl.text.trim());
      setIfPresent('emergency_contact_country_id', _countryId);
      setIfPresent('emergency_contact_region_id', _regionId);
      setIfPresent('emergency_contact_city_id', _cityId);
      setIfPresent(
        'emergency_contact_pincode',
        int.tryParse(_pinCtrl.text.trim()) ?? 0,
      );

      final res = await ApiClient.instance.post(
        ApiEndpoints.saveProfileEmergency,
        body: payload,
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblEmergencyInfo'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _firstCtrl,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblPersonFirstName')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _lastCtrl,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblPersonLastName')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: s.get('lblEmail')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _mobileCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: s.get('lblMobile')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _resCtrl,
                        decoration:
                            evmRoundedInputDecoration(hint: 'Residence No'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _religion,
                        decoration: evmRoundedInputDecoration(hint: 'Religion'),
                        items: _religions
                            .map((r) =>
                                DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _religion = v ?? 'Orthodox'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _houseCtrl,
                        decoration: evmRoundedInputDecoration(hint: 'House No'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _streetCtrl,
                        decoration: evmRoundedInputDecoration(hint: 'Street'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _countries.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _countryId)
                            ? _countryId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectCountry')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectCountry'))),
                          ..._countries.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _countryId = v ?? 0;
                            _regionId = 0;
                            _cityId = 0;
                            _regions = [];
                            _cities = [];
                          });
                          if (_countryId != 0) _loadRegions(_countryId);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _regions.any((r) =>
                                int.tryParse(r['id']?.toString() ?? '0') ==
                                _regionId)
                            ? _regionId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectRegion')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectRegion'))),
                          ..._regions.map((r) => DropdownMenuItem(
                                value:
                                    int.tryParse(r['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(r['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _regionId = v ?? 0;
                            _cityId = 0;
                            _cities = [];
                          });
                          if (_regionId != 0) _loadCities(_regionId);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _cities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _cityId)
                            ? _cityId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectCity')),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectCity'))),
                          ..._cities.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) => setState(() => _cityId = v ?? 0),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: evmRoundedInputDecoration(hint: 'Pincode'),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: EvmGradientButton(
                    text: s.get('lblSaveEmergencyInfo'),
                    onPressed: _save,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Exact port of `Fragment_Change_Password.java`.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConf = true;

  static final RegExp _passwordRegex = RegExp(
    r'^(?=.*[0-9])(?=.*[a-z])(?=.*[A-Z])(?=.*[@#$%^&+=!*])(?=\S+$).{8,}$',
  );

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    final oldP = _oldCtrl.text;
    final newP = _newCtrl.text;
    final confP = _confirmCtrl.text;

    if (oldP.isEmpty) {
      showToast(context, s.get('edtCurrentPassword'));
      return;
    }
    if (newP.isEmpty) {
      showToast(context, s.get('edtNewPassword'));
      return;
    }
    if (confP.isEmpty) {
      showToast(context, s.get('edtConfirmPassword'));
      return;
    }
    if (!_passwordRegex.hasMatch(newP)) {
      showToast(context, s.get('lblPasswordCriteriaDoesNotMatch'));
      return;
    }
    if (oldP == newP) {
      showToast(context, s.get('NewPasswordSameAsOldPassword'));
      return;
    }
    if (confP != newP) {
      showToast(context, s.get('samePassword'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.changePassword,
        body: {'oldPassword': oldP, 'newPassword': confP},
      );
      if (!mounted) return;
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      if (res is Map && res['response_code']?.toString() == '200') {
        try {
          await ApiClient.instance.post(ApiEndpoints.logout, body: {});
        } catch (_) {}
        try {
          final dir = await getApplicationSupportDirectory();
          final f = File('${dir.path}/LoggedData.txt');
          if (await f.exists()) await f.delete();
        } catch (_) {}
        AuthNetworkImage.clearCache();
        await AppPreferences.instance.clearAll();
        if (!mounted) return;
        LoadingDialog.hide(context);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      } else {
        LoadingDialog.hide(context);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblChangePass'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _oldCtrl,
                        obscureText: _obscureOld,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblOldPassword'),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureOld
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _obscureOld = !_obscureOld),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newCtrl,
                        obscureText: _obscureNew,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblNewPassword'),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureNew
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _obscureNew = !_obscureNew),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: _obscureConf,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblConfirmPassword'),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureConf
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _obscureConf = !_obscureConf),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.get('lblPasswordCriteria'),
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.greyDark),
                      ),
                      const SizedBox(height: 18),
                      EvmGradientButton(
                        text: s.get('lblSavePass'),
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Exact port of `Fragment_About_Us.java`.
class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final isSmall = screenW < 360;
    final hPad = isSmall ? 14.0 : 18.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblAboutUs'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    hPad,
                    16,
                    hPad,
                    16,
                  ),
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSmall ? 16 : 24,
                        vertical: isSmall ? 16 : 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.blueLightStroke,
                          width: 0.9,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x08064E89),
                            blurRadius: 5,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: isSmall ? 96 : 114,
                            child: Image.asset(
                              'assets/images/evm_logo_new.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Image.asset(
                                'assets/images/evmcare_logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Healing Virtually, Caring Globally',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: isSmall ? 13 : 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    EvmCard(
                      padding: EdgeInsets.all(isSmall ? 14 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.get('lblAboutUs'),
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: isSmall ? 15 : 16,
                              color: AppColors.darkBlue,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.get('Aboutus'),
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: isSmall ? 12.5 : 13.5,
                              height: 1.5,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _redPill(
                      Icons.phone_rounded,
                      s.get('lblSupportNo'),
                      () => launchUrl(
                        Uri.parse(
                            'tel:${s.get('lblSupportNo').replaceAll(' ', '')}'),
                      ),
                      isSmall: isSmall,
                    ),
                    const SizedBox(height: 10),
                    _redPill(
                      Icons.email_rounded,
                      s.get('lblEmailAboutUs'),
                      () => launchUrl(Uri.parse(
                          'mailto:${s.get('lblEmailAboutUs')}?subject=Support&body=')),
                      isSmall: isSmall,
                    ),
                    const SizedBox(height: 10),
                    _redPill(
                      Icons.language_rounded,
                      'https://evmcare.com/',
                      () => launchUrl(
                        Uri.parse('https://evmcare.com/'),
                        mode: LaunchMode.externalApplication,
                      ),
                      isSmall: isSmall,
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPad,
                    8,
                    hPad,
                    MediaQuery.paddingOf(context).bottom + 14,
                  ),
                  child: EvmGradientButton(
                    text: s.get('lblBackToSetting'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _redPill(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool isSmall = false,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isSmall ? 14 : 16,
            vertical: isSmall ? 11 : 12,
          ),
          decoration: BoxDecoration(
            color: AppColors.red,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22B71C1C),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: isSmall ? 18 : 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: isSmall ? 12.5 : 13.5,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white70,
                size: 14,
              ),
            ],
          ),
        ),
      );
}
