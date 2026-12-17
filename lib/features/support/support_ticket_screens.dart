import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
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
                      Container(
                        height: 45,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border:
                              Border.all(color: AppColors.blue, width: 1),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedReasonId,
                            isExpanded: true,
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
                        ),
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
    extends State<SupportTicketDetailsScreen> {
  final _msgCtrl = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;

  int get _ticketId =>
      int.tryParse(widget.bundle['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() => _loading = true);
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
      setState(() {
        _messages = list;
        _loading = false;
      });
      if (list.isEmpty && mounted) {
        showToast(context, AppStrings.of(context).get('lblNoResponseFromAdminTeam'));
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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
      _msgCtrl.clear();
      if (res is Map && res['response_code']?.toString() == '200') {
        _loadMessages();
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblSupportTicketDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              EvmCard(
                margin: const EdgeInsets.fromLTRB(10, 20, 10, 0),
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${s.get('lblSupportTicketId')} : ',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                        ),
                        Text(
                          '${b['id'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          isOpen ? s.get('lblOpen') : s.get('lblClosed'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isOpen ? AppColors.green : AppColors.greyDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                            b['created_timestamp']?.toString() ?? '',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                            b['title']?.toString() ?? '',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.get('lblDescription')} : ',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            b['issue_text']?.toString() ?? '',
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
              ),
              Expanded(
                child: _loading
                    ? const EvmShimmerList(count: 4, height: 60)
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(15, 15, 15, 10),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) {
                          final m = _messages[i];
                          final isPatient =
                              (m['created_by_id']?.toString() ?? 'null') ==
                                  'null';
                          final rawTs =
                              m['created_timestamp']?.toString() ?? '';
                          var formattedTs = rawTs.split(' ').first;
                          try {
                            final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US')
                                .parse(rawTs);
                            formattedTs =
                                DateFormat('MM/dd/yyyy', 'en_US').format(dt);
                          } catch (_) {}
                          final bubbleColor =
                              isPatient ? AppColors.lightBlue : AppColors.lblBlue;
                          return Align(
                            alignment: isPatient
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: EdgeInsets.fromLTRB(
                                isPatient ? 60 : 0,
                                0,
                                isPatient ? 0 : 60,
                                12,
                              ),
                              padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: bubbleColor, width: 1),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m['text']?.toString() ?? '',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: bubbleColor,
                                    ),
                                  ),
                                  if (formattedTs.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          top: 4, left: 8),
                                      child: Align(
                                        alignment: Alignment.bottomRight,
                                        widthFactor: 1,
                                        child: Text(
                                          formattedTs,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: bubbleColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (isOpen)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    10,
                    6,
                    10,
                    20 + MediaQuery.of(context).padding.bottom,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 90,
                        child: TextField(
                          controller: _msgCtrl,
                          decoration: evmRoundedInputDecoration(
                            hintText: s.get('lblSendMessage'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 10,
                        child: InkWell(
                          onTap: _send,
                          child: Image.asset(
                            'assets/images/send_icon.png',
                            height: 25,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.send,
                              color: AppColors.darkBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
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
