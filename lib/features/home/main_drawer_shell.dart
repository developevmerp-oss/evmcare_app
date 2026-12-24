import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/profile_sync_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../alerts/alert_list_screen.dart';
import '../appointments/grant_medical_access_screen.dart';
import '../appointments/institute_appointment_list_screen.dart';
import '../appointments/professional_appointment_list_screen.dart';
import '../auth/login_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../dashboard/instant_consultation_count_screen.dart';
import '../diagnostics/diagnostic_center_list_screen.dart';
import '../diagnostics/diagnostic_filter_screen.dart';
import '../events/event_list_screen.dart';
import '../families/families_list_screen.dart';
import '../home_care/home_care_list_screen.dart';
import '../home_care/home_care_visit_list_screen.dart';
import '../home_care/home_visit_packages_screen.dart';
import '../language/choose_language_screen.dart';
import '../medical_history/medical_history_list_screen.dart';
import '../membership/membership_plan_list_screen.dart';
import '../membership/purchased_plan_list_screen.dart';
import '../pharmacy/pharmacy_find_screen.dart';
import '../providers/hospital_list_screen.dart';
import '../providers/provider_list_screen.dart';
import '../settings/settings_screens.dart';
import '../support/support_ticket_screens.dart';
import '../wallet/wallet_list_screen.dart';
import '../wellness/wellness_screens.dart';

/// Exact port of Android `Doctor_List.java` NavigationDrawer + NavController shell.
class MainDrawerShell extends StatefulWidget {
  final String initialDestination;
  final Map<String, dynamic>? initialArgs;

  const MainDrawerShell({
    super.key,
    this.initialDestination = 'DashboardNew',
    this.initialArgs,
  });

  @override
  State<MainDrawerShell> createState() => _MainDrawerShellState();
}

class _MainDrawerShellState extends State<MainDrawerShell>
    with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late String _currentRoute;
  Map<String, dynamic>? _currentArgs;
  int _navEpoch = 0;
  int _avatarEpoch = 0;
  DateTime? _lastBackPressed;
  Timer? _profileSyncTimer;

  void _onProfileSynced() {
    if (mounted) {
      setState(() => _avatarEpoch++);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileSyncService.instance.version.addListener(_onProfileSynced);
    evmGlobalOpenDrawer = _openDrawer;
    evmGlobalOpenDrawerOnContext = _openDrawerOnContext;
    final pendingRoute = NotificationService.instance.consumePendingRoute();
    _currentRoute = pendingRoute ?? widget.initialDestination;
    _currentArgs = widget.initialArgs;
    NotificationService.instance.onNavigate = (route, {args}) {
      if (!mounted) return;
      if (route == 'professional_appointments') {
        _navigate('ProfessionalAppointmentList', args: args);
      } else if (route == 'institute_appointments') {
        _navigate('InstituteAppointmentList', args: args);
      } else if (route == 'home_care_visits') {
        _navigate('HomeCareVisitList', args: args);
      } else if (route == 'alert_list') {
        _navigate('AlertList', args: args);
      }
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ProfileSyncService.instance.syncNow(forceImage: true);
        NotificationService.instance.requestNotificationPermission();
        NotificationService.instance.consumePendingAlertIfAny();
        NotificationService.instance.consumePendingJoinIfAny();
      }
    });
    _profileSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        ProfileSyncService.instance.syncNow();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ProfileSyncService.instance.syncNow(forceImage: true);
      NotificationService.instance.consumePendingAlertIfAny();
      NotificationService.instance.consumePendingJoinIfAny();
    }
  }

  void _openDrawer() {
    ProfileSyncService.instance.syncNow(forceImage: true);
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openDrawerOnContext(BuildContext targetContext) {
    if (!mounted) return;
    ProfileSyncService.instance.syncNow(forceImage: true);
    showGeneralDialog<void>(
      context: targetContext,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(targetContext)
          .modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogCtx, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.centerLeft,
          child: _buildDrawer(dialogCtx),
        );
      },
      transitionBuilder: (dialogCtx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(-1.0, 0.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  @override
  void dispose() {
    _profileSyncTimer?.cancel();
    ProfileSyncService.instance.version.removeListener(_onProfileSynced);
    WidgetsBinding.instance.removeObserver(this);
    if (evmGlobalOpenDrawer == _openDrawer) {
      evmGlobalOpenDrawer = null;
    }
    if (evmGlobalOpenDrawerOnContext == _openDrawerOnContext) {
      evmGlobalOpenDrawerOnContext = null;
    }
    super.dispose();
  }

  void _navigate(String destination, {Map<String, dynamic>? args}) {
    if (mounted) {
      _scaffoldKey.currentState?.closeDrawer();
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    if (destination == 'DoctorList') {
      AppPreferences.instance.remove('doctor_data');
    } else if (destination == 'ProfessionalAppointmentList' &&
        args != null &&
        args.containsKey('show_family_bookings')) {
      AppPreferences.instance.setShowFamilyBookings(
        args['show_family_bookings'].toString(),
      );
    }
    setState(() {
      _currentRoute = destination;
      _currentArgs = args;
      _navEpoch++;
    });
  }

  Future<void> _confirmLogout() async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblLogoutMsg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.get('lblCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.get('lblYes')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(ApiEndpoints.logout, body: {});
    } catch (_) {}
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/LoggedData.txt');
      if (await f.exists()) await f.delete();
    } catch (_) {}
    AuthNetworkImage.clearCache();
    AuthNetworkImage.clearCache();
    await AppPreferences.instance.clearAll();
    if (!mounted) return;
    LoadingDialog.hide(context);
    showToast(context, s.get('lblYouHaveBeenSuccessfullyLogout'));
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Widget _buildBody() {
    switch (_currentRoute) {
      case 'DashboardNew':
        return DashboardScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'InstantConsultation':
        return InstantConsultationCountScreen(
          purchasedPlanArgs: _currentArgs,
          onMenuPressed: _openDrawer,
          onBack: () => _navigate(
            _currentArgs != null
                ? 'MembershipPlanPurchasedList'
                : 'DashboardNew',
          ),
          onNavigateDestination: _navigate,
        );
      case 'ProfessionalAppointmentList':
        return ProfessionalAppointmentListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'InstituteAppointmentList':
        return InstituteAppointmentListScreen(onMenuPressed: _openDrawer);
      case 'DoctorList':
        return ProviderListScreen(
          providerType: 1,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'PhysicianList':
        return ProviderListScreen(
          providerType: 2,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'NursingList':
        return ProviderListScreen(
          providerType: 3,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'ProfessionalList':
        return ProviderListScreen(
          providerType: 4,
          videoOrPersonSelected:
              int.tryParse(
                _currentArgs?['videoOrPersonSelected']?.toString() ?? '0',
              ) ??
              0,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'LaboratoryFilter':
        return DiagnosticFilterScreen(
          isImaging: false,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'LaboratoryList':
        return DiagnosticCenterListScreen(
          isImaging: false,
          selectedKeys: (_currentArgs?['selectedKeysList'] as List?)
              ?.map((e) => int.tryParse(e.toString()) ?? 0)
              .toList(),
          selectedValues: (_currentArgs?['selectedValuesList'] as List?)
              ?.map((e) => e.toString())
              .toList(),
          purchasedPlanLabId:
              int.tryParse(
                _currentArgs?['purchasedPlanLabId']?.toString() ?? '0',
              ) ??
              0,
          membershipPlanId:
              int.tryParse(
                _currentArgs?['membership_plan_id']?.toString() ?? '0',
              ) ??
              0,
          isFromPurchasedPlan: _currentArgs?['isFromPurchasedPlan'] == true,
          fromAppointmentDetail: _currentArgs?['fromAppointmentDetail'] == true,
          onMenuPressed: _openDrawer,
          onBack: () => _navigate('DashboardNew'),
          onNavigateDestination: _navigate,
        );
      case 'ImagineCenterFilter':
        return DiagnosticFilterScreen(
          isImaging: true,
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'ImagingList':
        return DiagnosticCenterListScreen(
          isImaging: true,
          selectedKeys: (_currentArgs?['selectedKeysList'] as List?)
              ?.map((e) => int.tryParse(e.toString()) ?? 0)
              .toList(),
          selectedValues: (_currentArgs?['selectedValuesList'] as List?)
              ?.map((e) => e.toString())
              .toList(),
          purchasedPlanLabId:
              int.tryParse(
                _currentArgs?['purchasedPlanLabId']?.toString() ?? '0',
              ) ??
              0,
          membershipPlanId:
              int.tryParse(
                _currentArgs?['membership_plan_id']?.toString() ?? '0',
              ) ??
              0,
          isFromPurchasedPlan: _currentArgs?['isFromPurchasedPlan'] == true,
          fromAppointmentDetail: _currentArgs?['fromAppointmentDetail'] == true,
          onMenuPressed: _openDrawer,
          onBack: () => _navigate('DashboardNew'),
          onNavigateDestination: _navigate,
        );
      case 'HomeCareList':
        return HomeCareListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'HospitalList':
        return HospitalListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'FindPharmacy':
        return PharmacyFindScreen(onMenuPressed: _openDrawer);
      case 'HomeCareVisitList':
        return HomeCareVisitListScreen(onMenuPressed: _openDrawer);
      case 'PackageBookingHomeCareList':
        return HomeVisitPackagesScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'EventList':
        return EventListScreen(onMenuPressed: _openDrawer);
      case 'AlertList':
        return AlertListScreen(onMenuPressed: _openDrawer);
      case 'FamiliesList':
        return FamiliesListScreen(onMenuPressed: _openDrawer);
      case 'EVMWalletList':
        return WalletListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'MembershipPlanList':
        return MembershipPlanListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'MembershipPlanPurchasedList':
        return PurchasedPlanListScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
      case 'MedicalHistory':
        return MedicalHistoryListScreen(onMenuPressed: _openDrawer);
      case 'WellnessCenterList':
        return WellnessCenterListScreen(onMenuPressed: _openDrawer);
      case 'ChooseLanguage':
        return ChooseLanguageScreen(onMenuPressed: _openDrawer);
      case 'SupportTicketList':
        return SupportTicketListScreen(onMenuPressed: _openDrawer);
      case 'Settings':
        return SettingsScreen(
          onMenuPressed: _openDrawer,
          onProfileUpdated: () => setState(() => _avatarEpoch++),
        );
      case 'GrantAccess':
        return GrantMedicalAccessScreen(
          grantAccessBundle: _currentArgs ?? const {},
          onBack: () => _navigate('DashboardNew'),
        );
      default:
        return DashboardScreen(
          onMenuPressed: _openDrawer,
          onNavigateDestination: _navigate,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          Navigator.of(context).pop();
          return;
        }
        if (_currentRoute != 'DashboardNew') {
          if (_currentRoute == 'InstantConsultation' && _currentArgs != null) {
            _navigate('MembershipPlanPurchasedList');
          } else {
            _navigate('DashboardNew');
          }
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressed != null &&
            now.difference(_lastBackPressed!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
        } else {
          _lastBackPressed = now;
          showToast(context, s.get('lblPressBackAgainToExit'));
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildDrawer(context),
        body: KeyedSubtree(
          key: ValueKey('$_currentRoute-$_navEpoch'),
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext drawerContext) {
    final s = AppStrings.of(drawerContext);
    final prefs = AppPreferences.instance;
    final name = '${prefs.firstName} ${prefs.lastName}'.trim();
    final email = prefs.email;
    final mobile = prefs.mobile;
    final screenW = MediaQuery.sizeOf(drawerContext).width;
    final drawerW = screenW < 360 ? screenW * 0.82 : 304.0;

    return Drawer(
      width: drawerW,
      backgroundColor: AppColors.darkBlue,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              color: AppColors.darkBlue,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: AuthNetworkImage(
                      key: ValueKey('drawer-pic-$_avatarEpoch'),
                      endpoint: ApiEndpoints.getPatientProfile,
                      queryParams: const {'docType': 'ProfilePic'},
                      placeholderAsset: 'assets/images/user_image.jpeg',
                      width: screenW < 360 ? 82 : 96,
                      height: screenW < 360 ? 82 : 96,
                      circular: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        name.isEmpty ? 'Your name' : name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (email.isNotEmpty && email != 'null') ...[
                        const SizedBox(height: 3),
                        Text(
                          email,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (mobile.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          mobile,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            const Divider(color: AppColors.grey, height: 1, thickness: 1),
            Expanded(
              child: ClipRect(
                child: Material(
                  color: AppColors.darkBlue,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      _drawerItem(
                        drawerContext,
                        'assets/images/ic_dashboard.png',
                        Icons.dashboard_outlined,
                        s.get('lblDashboard'),
                        'DashboardNew',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/ic_calendar.png',
                        Icons.flash_on_outlined,
                        s.get('InstantAppointments'),
                        'InstantConsultation',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.medical_services_outlined,
                        s.get('lblProfessionalAppointments'),
                        'ProfessionalAppointmentList',
                        onTapOverride: () {
                          AppPreferences.instance.setShowFamilyBookings('0');
                          Navigator.of(drawerContext).pop();
                          _navigate('ProfessionalAppointmentList');
                        },
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.biotech_outlined,
                        s.get('InstituteAppointment'),
                        'InstituteAppointmentList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/ic_stethoscope.png',
                        Icons.search_outlined,
                        s.get('lblSearchProfessionals'),
                        'ProfessionalList',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.science_outlined,
                        s.get('lblDashboardLaboratoryCenters'),
                        'LaboratoryFilter',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.medical_information_outlined,
                        s.get('lblDashboardImagingCenters'),
                        'ImagineCenterFilter',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_home_care.png',
                        Icons.home_work_outlined,
                        s.get('lblHomeCares'),
                        'HomeCareList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_hospital_icon.png',
                        Icons.local_hospital_outlined,
                        s.get('lblHospitalsClinics'),
                        'HospitalList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/ic_pharmacy.png',
                        Icons.local_pharmacy_outlined,
                        s.get('lblDashboardPharmacyStores'),
                        'FindPharmacy',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_home_visit_icon.png',
                        Icons.directions_walk_outlined,
                        s.get('lblScheduledHomeVisits'),
                        'HomeCareVisitList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_purchase_home_care_icon.png',
                        Icons.inventory_2_outlined,
                        s.get('lblMyHomecarePackages'),
                        'PackageBookingHomeCareList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_home_care.png',
                        Icons.event_outlined,
                        s.get('lblEvents'),
                        'EventList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/side_nav_home_care.png',
                        Icons.notifications_active_outlined,
                        s.get('lblAlerts'),
                        'AlertList',
                      ),
                      const Divider(
                        color: AppColors.greyBorder,
                        thickness: 0.7,
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/family.png',
                        Icons.family_restroom_outlined,
                        s.get('lblFamilyLinking'),
                        'FamiliesList',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/wallet.png',
                        Icons.account_balance_wallet_outlined,
                        s.get('lblSearchWallet'),
                        'EVMWalletList',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.card_membership_outlined,
                        s.get('lblMembershipPlanListTitle'),
                        'MembershipPlanList',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.verified_outlined,
                        s.get('lblMyMembershipPlan'),
                        'MembershipPlanPurchasedList',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.folder_shared_outlined,
                        s.get('lblMedicalHistoryListTitle'),
                        'MedicalHistory',
                      ),
                      const Divider(
                        color: AppColors.greyBorder,
                        thickness: 0.7,
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/wellness_center.png',
                        Icons.spa_outlined,
                        s.get('lblWellnessCenterTitle'),
                        'WellnessCenterList',
                      ),
                      const Divider(
                        color: AppColors.greyBorder,
                        thickness: 0.7,
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.language_outlined,
                        s.get('TitleChooseLan'),
                        'ChooseLanguage',
                      ),
                      _drawerItem(
                        drawerContext,
                        'assets/images/support_ticket.png',
                        Icons.support_agent_outlined,
                        s.get('lblSupport'),
                        'SupportTicketList',
                      ),
                      _drawerItem(
                        drawerContext,
                        null,
                        Icons.settings_outlined,
                        s.get('lblSetting'),
                        'Settings',
                      ),
                      ListTile(
                        dense: true,
                        visualDensity: const VisualDensity(vertical: -1),
                        minLeadingWidth: 26,
                        horizontalTitleGap: 14,
                        leading: Icon(
                          Icons.logout_outlined,
                          color: Colors.white,
                          size: screenW < 360 ? 20 : 22,
                        ),
                        title: Text(
                          s.get('Logout'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'Montserrat',
                            fontSize: 13.5,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(drawerContext).pop();
                          _confirmLogout();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(
    BuildContext drawerContext,
    String? iconAsset,
    IconData fallbackIcon,
    String title,
    String route, {
    VoidCallback? onTapOverride,
  }) {
    final selected = _currentRoute == route;
    final isSmall = MediaQuery.sizeOf(drawerContext).width < 360;
    final iconColor = Colors.white.withValues(alpha: 0.9);
    final pngSize = isSmall ? 18.0 : 20.0;
    final vecSize = isSmall ? 19.0 : 21.0;
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      minLeadingWidth: 26,
      horizontalTitleGap: 14,
      selected: selected,
      selectedTileColor: Colors.transparent,
      leading: iconAsset != null
          ? Image.asset(
              iconAsset,
              width: pngSize,
              height: pngSize,
              color: iconColor,
              errorBuilder: (_, __, ___) =>
                  Icon(fallbackIcon, color: iconColor, size: vecSize),
            )
          : Icon(fallbackIcon, color: iconColor, size: vecSize),
      title: Text(
        title,
        style: TextStyle(
          color: Colors.white,
          fontFamily: 'Montserrat',
          fontSize: isSmall ? 12.5 : 13.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      onTap:
          onTapOverride ??
          () {
            Navigator.of(drawerContext).pop();
            _navigate(route);
          },
    );
  }
}
