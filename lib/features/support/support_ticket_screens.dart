import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of `Fragment_Support_Ticket_List`, `Fragment_Generate_Support_Ticket`,
/// and `Fragment_Support_Ticket_Details`.
class SupportTicketListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const SupportTicketListScreen({super.key, required this.onMenuPressed});

  @override
  State<SupportTicketListScreen> createState() =>
      _SupportTicketListScreenState();
}

class _SupportTicketListScreenState extends State<SupportTicketListScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.supportTicketList,
        body: {
          'mobile': AppPreferences.instance.mobile,
          'by_type': 5,
          'status': 1,
        },
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _tickets = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'null') return '';
    try {
      final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US').parse(raw);
      return DateFormat('MM/dd/yyyy', 'en_US').format(dt);
    } catch (_) {
      return raw.split(' ').first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _tickets
        : _tickets
            .where((t) => (t['reasons_text']?.toString() ?? '')
                .toLowerCase()
                .contains(q))
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblSupportTicketListTitle'),
                onMenu: widget.onMenuPressed,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 5),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: evmRoundedInputDecoration(
                    hintText: s.get('lblSearch'),
                    prefixIcon: const Icon(Icons.search, color: AppColors.greyDark),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadTickets,
                  child: _loading
                      ? const EvmShimmerList(count: 5, height: 110)
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final t = filtered[i];
                            final statusInt = int.tryParse(
                                    t['ticket_status']?.toString() ?? '0') ??
                                0;
                            final isOpen = statusInt == 1;
                            final statusLabel =
                                isOpen ? s.get('lblOpen') : s.get('lblClosed');
                            final dateOnly = _formatDate(
                                t['created_timestamp']?.toString());
                            final rawReason =
                                t['reasons_text']?.toString() ?? '';
                            final reasonText =
                                (rawReason.isEmpty || rawReason == 'null')
                                    ? '-'
                                    : rawReason;

                            void openDetails() {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SupportTicketDetailsScreen(
                                    bundle: {
                                      'id': t['id'],
                                      'ticket_status': isOpen ? 'Open' : 'Closed',
                                      'created_timestamp': dateOnly,
                                      'reasons_text': t['reasons_text'],
                                      'issue_text': t['issue_text'],
                                      'title': t['title'],
                                    },
                                  ),
                                ),
                              );
                            }

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 6,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${s.get('lblDate')} : ',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.black,
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    dateOnly,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppColors.black,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${s.get('lblSupportTicketId')} : ',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.black,
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    '${t['id'] ?? ''}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors.black,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 4,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 10),
                                              child: Text(
                                                statusLabel,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: isOpen
                                                      ? AppColors.green
                                                      : AppColors.greyDark,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            EvmGradientButton(
                                              text: s.get('lblViewDetails'),
                                              uppercase: true,
                                              height: 36,
                                              borderRadius: 8,
                                              onPressed: openDetails,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${s.get('lblReason')} : ',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.black,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          reasonText,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${s.get('lblTitle')} : ',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.black,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          t['title']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  10,
                  10,
                  10,
                  10 + MediaQuery.of(context).padding.bottom,
                ),
                child: EvmGradientButton(
                  text: s.get('lblGenerateSupportTicket'),
                  height: 48,
                  borderRadius: 10,
                  onPressed: () async {
                    final added = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => const GenerateSupportTicketScreen(),
                      ),
                    );
                    if (added == true) _loadTickets();
                  },
                ),
              ),
            ],
          ),
          const EvmPlusRedWatermark(),
        ],
      ),
    );
  }
}

class GenerateSupportTicketScreen extends StatefulWidget {
  const GenerateSupportTicketScreen({super.key});

  @override
  State<GenerateSupportTicketScreen> createState() =>
      _GenerateSupportTicketScreenState();
}

class _GenerateSupportTicketScreenState
    extends State<GenerateSupportTicketScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  List<Map<String, dynamic>> _reasons = [];
  int _selectedReasonId = 0;

  @override
  void initState() {
    super.initState();
    _loadReasons();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReasons() async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.reasonList, paramString: 'type=8');
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _reasons =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    if (_selectedReasonId == 0) {
      showToast(context, s.get('lblSelectReason'));
      return;
    }
    if (_titleCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterTitle'));
      return;
    }
    if (_descCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterDescription'));
      return;
    }

    final prefs = AppPreferences.instance;
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.supportTicketSave,
        body: {
          'name': '${prefs.firstName} ${prefs.lastName}'.trim(),
          'email': prefs.email,
          'mobile': prefs.mobile,
          'by_type': 5,
          'reasons_text_id': _selectedReasonId,
          'title': _titleCtrl.text.trim(),
          'issue_text': _descCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        showToast(context, res['obj']?.toString() ?? '');
        Navigator.of(context).pop(true);
      } else if (res is Map) {
        final msg = (res['obj'] ?? res['msg'] ?? res['message'] ?? '').toString();
        if (msg.isNotEmpty) showToast(context, msg);
      }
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
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblGenerateTicket'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RequiredLabel(s.get('lblReason')),
                      const SizedBox(height: 7),
                      EvmSpinnerField<int>(
                        value: _selectedReasonId,
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(s.get('lblSelectReason')),
                          ),
                          ..._reasons.map(
                            (r) => DropdownMenuItem(
                              value: int.tryParse(
                                      r['id']?.toString() ?? '0') ??
                                  0,
                              child: Text(r['text']?.toString() ?? ''),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedReasonId = v ?? 0),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.get('lblTitle'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 7),
                      TextField(
                        controller: _titleCtrl,
                        decoration: evmRoundedInputDecoration(
                          hintText: s.get('lblTitle'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.get('lblDescription'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 7),
                      TextField(
                        controller: _descCtrl,
                        minLines: 5,
                        maxLines: 5,
                        decoration: evmRoundedInputDecoration(
                          hintText: s.get('lblDescription'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  10 + MediaQuery.of(context).padding.bottom,
                ),
                child: EvmGradientButton(
                  text: s.get('lblGenerateTicket'),
                  height: 48,
                  borderRadius: 10,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
          const EvmPlusRedWatermark(),
        ],
      ),
    );
  }
}

class SupportTicketDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> bundle;
  const SupportTicketDetailsScreen({super.key, required this.bundle});

  @override
  State<SupportTicketDetailsScreen> createState() =>
      _SupportTicketDetailsScreenState();
}

class _SupportTicketDetailsScreenState
    extends State<SupportTicketDetailsScreen> with WidgetsBindingObserver {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _isFetching = false;
  bool _pendingRefresh = false;
  bool _shownEmptyToast = false;
  Timer? _pollTimer;

  int get _ticketId =>
      int.tryParse(widget.bundle['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadMessages();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          state != AppLifecycleState.paused &&
          state != AppLifecycleState.detached) {
        _loadMessages(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadMessages(silent: true);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool _messagesChanged(
      List<Map<String, dynamic>> a, List<Map<String, dynamic>> b) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (a[i]['id'] != b[i]['id'] || a[i]['text'] != b[i]['text']) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isFetching) {
      if (!silent) _pendingRefresh = true;
      return;
    }
    _isFetching = true;
    if (!silent && _messages.isEmpty) {
      setState(() => _loading = true);
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.supportTicketDiscussionList,
        body: {'support_ticket_id': _ticketId, 'status': 1},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      final changed = _messagesChanged(_messages, list);
      if (changed || _loading) {
        setState(() {
          _messages = list;
          _loading = false;
        });
        if (changed) _scrollToBottom();
      }
      if (!silent && list.isEmpty && !_shownEmptyToast && mounted) {
        _shownEmptyToast = true;
        showToast(
            context, AppStrings.of(context).get('lblNoResponseFromAdminTeam'));
      }
    } catch (_) {
      if (mounted && _loading) setState(() => _loading = false);
    } finally {
      _isFetching = false;
      if (_pendingRefresh && mounted) {
        _pendingRefresh = false;
        _loadMessages(silent: true);
      }
    }
  }

  Future<void> _send() async {
    final txt = _msgCtrl.text.trim();
    if (txt.isEmpty) return;
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.supportTicketDiscussionSave,
        body: {'support_ticket_id': _ticketId, 'text': txt},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        _msgCtrl.clear();
        _loadMessages();
      } else if (res is Map) {
        final msg = (res['obj'] ?? res['msg'] ?? res['message'] ?? '').toString();
        if (msg.isNotEmpty) showToast(context, msg);
      }
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.bundle;
    final isOpen = b['ticket_status']?.toString() == 'Open';
    final rawReason = b['reasons_text']?.toString() ?? '';
    final reasonText =
        (rawReason.isEmpty || rawReason == 'null') ? '-' : rawReason;
    final screenW = MediaQuery.sizeOf(context).width;
    final isSmall = screenW < 360;
    final maxBubbleW = screenW * 0.78;
    final infoFontSize = isSmall ? 11.5 : 12.5;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblSupportTicketDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isSmall ? 10 : 14,
                  12,
                  isSmall ? 10 : 14,
                  6,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.blueLightStroke),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x12064E89),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.get('lblSupportTicketId')} : ${b['id'] ?? ''}',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: isSmall ? 12.5 : 13.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkBlue,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isOpen
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFECEFF1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              isOpen ? s.get('lblOpen') : s.get('lblClosed'),
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isOpen
                                    ? const Color(0xFF2E7D32)
                                    : AppColors.greyDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _ticketInfoRow(
                        s.get('lblDate'),
                        b['created_timestamp']?.toString() ?? '',
                        infoFontSize,
                      ),
                      const SizedBox(height: 4),
                      _ticketInfoRow(
                        s.get('lblReason'),
                        reasonText,
                        infoFontSize,
                      ),
                      const SizedBox(height: 4),
                      _ticketInfoRow(
                        s.get('lblTitle'),
                        b['title']?.toString() ?? '',
                        infoFontSize,
                      ),
                      const SizedBox(height: 4),
                      _ticketInfoRow(
                        s.get('lblDescription'),
                        b['issue_text']?.toString() ?? '',
                        infoFontSize,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const EvmShimmerList(count: 4, height: 64)
                    : _messages.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                s.get('lblNoResponseFromAdminTeam'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 13,
                                  color: AppColors.greyDark,
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollCtrl,
                            padding: EdgeInsets.fromLTRB(
                              isSmall ? 10 : 14,
                              8,
                              isSmall ? 10 : 14,
                              12,
                            ),
                            itemCount: _messages.length,
                            itemBuilder: (_, i) {
                              final m = _messages[i];
                              final isPatient =
                                  (m['created_by_id']?.toString() ?? 'null') ==
                                      'null';
                              final rawTs =
                                  m['created_timestamp']?.toString() ?? '';
                              final shifted =
                                  DateTimeUtils.addThreeHoursFormatted(rawTs);
                              final formattedTs = shifted.isNotEmpty
                                  ? shifted
                                  : rawTs;

                              final bubble = ConstrainedBox(
                                constraints:
                                    BoxConstraints(maxWidth: maxBubbleW),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: isPatient
                                        ? const LinearGradient(
                                            colors: [
                                              AppColors.darkBlue,
                                              AppColors.lightBlue,
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color: isPatient ? null : Colors.white,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(16),
                                      topRight: const Radius.circular(16),
                                      bottomLeft: Radius.circular(
                                          isPatient ? 16 : 4),
                                      bottomRight: Radius.circular(
                                          isPatient ? 4 : 16),
                                    ),
                                    border: isPatient
                                        ? null
                                        : Border.all(
                                            color: AppColors.blueLightStroke,
                                            width: 0.8,
                                          ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x0F000000),
                                        blurRadius: 4,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: IntrinsicWidth(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (!isPatient) ...[
                                          Text(
                                            s.get('lblSupport'),
                                            style: TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontSize: isSmall ? 11 : 11.5,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.darkBlue,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                        ],
                                        Text(
                                          m['text']?.toString() ?? '',
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: isSmall ? 13 : 13.5,
                                            color: isPatient
                                                ? Colors.white
                                                : AppColors.black,
                                            height: 1.35,
                                          ),
                                        ),
                                        if (formattedTs.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Align(
                                            alignment: Alignment.bottomRight,
                                            child: Text(
                                              formattedTs,
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 9.5,
                                                color: isPatient
                                                    ? Colors.white70
                                                    : AppColors.greyDark,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  mainAxisAlignment: isPatient
                                      ? MainAxisAlignment.end
                                      : MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (!isPatient) ...[
                                      CircleAvatar(
                                        radius: isSmall ? 13 : 15,
                                        backgroundColor: AppColors.darkBlue,
                                        child: Text(
                                          s.get('lblSupport').isNotEmpty
                                              ? s
                                                  .get('lblSupport')
                                                  .trim()[0]
                                                  .toUpperCase()
                                              : 'S',
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: isSmall ? 11 : 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    bubble,
                                  ],
                                ),
                              );
                            },
                          ),
              ),
              if (isOpen)
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: AppColors.cardStroke, width: 0.8),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    isSmall ? 10 : 12,
                    8,
                    isSmall ? 10 : 12,
                    MediaQuery.paddingOf(context).bottom + 8,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F6FA),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.cardStroke),
                          ),
                          child: TextField(
                            controller: _msgCtrl,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.newline,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: isSmall ? 13 : 14,
                            ),
                            decoration: InputDecoration(
                              hintText: s.get('lblSendMessage'),
                              hintStyle: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: isSmall ? 13 : 14,
                                color: AppColors.greyDark,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _send,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [AppColors.darkBlue, AppColors.lightBlue],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x33064E89),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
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

  Widget _ticketInfoRow(String label, String value, double fontSize) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label : ',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: AppColors.black,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: fontSize,
              color: AppColors.greyDark,
            ),
          ),
        ),
      ],
    );
  }
}
