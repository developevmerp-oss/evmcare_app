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
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblSupportTicketListTitle'),
            onMenu: widget.onMenuPressed,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: s.get('lblSearch'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                fillColor: Colors.white,
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadTickets,
              child: _loading
                  ? const EvmShimmerList(count: 5, height: 100)
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final t = filtered[i];
                        final statusInt = int.tryParse(
                                t['ticket_status']?.toString() ?? '0') ??
                            0;
                        final statusStr = statusInt == 1 ? 'Open' : 'Closed';
                        final dateOnly =
                            _formatDate(t['created_timestamp']?.toString());

                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              '#${t['id'] ?? ''} • ${t['title'] ?? ''}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary),
                            ),
                            subtitle: Text(
                              '${t['reasons_text'] ?? ''}\n$dateOnly',
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  statusStr,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: statusStr == 'Open'
                                        ? AppColors.green
                                        : AppColors.greyDark,
                                  ),
                                ),
                                Text(
                                  s.get('lblViewDetails'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.lightBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SupportTicketDetailsScreen(
                                    bundle: {
                                      'id': t['id'],
                                      'ticket_status': statusStr,
                                      'created_timestamp': dateOnly,
                                      'reasons_text': t['reasons_text'],
                                      'issue_text': t['issue_text'],
                                      'title': t['title'],
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final added = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const GenerateSupportTicketScreen(),
                  ),
                );
                if (added == true) _loadTickets();
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  s.get('lblGenerateSupportTicket'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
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
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblGenerateTicket'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RequiredLabel(s.get('lblReason')),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        value: _selectedReasonId,
                        isExpanded: true,
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectReason'))),
                          ..._reasons.map((r) => DropdownMenuItem(
                                value:
                                    int.tryParse(r['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(r['text']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedReasonId = v ?? 0),
                      ),
                      const SizedBox(height: 12),
                      RequiredLabel(s.get('lblTitle')),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _titleCtrl,
                        decoration: const InputDecoration(
                            border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      RequiredLabel(s.get('lblDescription')),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _descCtrl,
                        maxLines: 4,
                        decoration: const InputDecoration(
                            border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _submit,
                        child: Text(s.get('lblGenerateTicket')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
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
    final b = widget.bundle;
    final isOpen = b['ticket_status']?.toString() == 'Open';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: '#${b['id'] ?? ''} • ${b['title'] ?? 'Support Ticket'}',
            onBack: () => Navigator.of(context).pop(),
          ),
          Card(
            margin: const EdgeInsets.all(12),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(b['reasons_text']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        b['ticket_status']?.toString() ?? '',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isOpen ? AppColors.green : AppColors.greyDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(b['issue_text']?.toString() ?? ''),
                  const SizedBox(height: 4),
                  Text(b['created_timestamp']?.toString() ?? '',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.greyDark)),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const EvmShimmerList(count: 4, height: 60)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      final isPatient =
                          (m['created_by_id']?.toString() ?? 'null') == 'null';
                      final rawTs = m['created_timestamp']?.toString() ?? '';
                      var formattedTs = rawTs.split(' ').first;
                      try {
                        final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US')
                            .parse(rawTs);
                        formattedTs =
                            DateFormat('MM/dd/yyyy', 'en_US').format(dt);
                      } catch (_) {}
                      return Align(
                        alignment: isPatient
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isPatient
                                ? AppColors.grey
                                : AppColors.darkBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m['text']?.toString() ?? '',
                                style: TextStyle(
                                  color:
                                      isPatient ? Colors.black : Colors.white,
                                ),
                              ),
                              if (formattedTs.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    formattedTs,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isPatient
                                          ? AppColors.greyDark
                                          : Colors.white70,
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
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        isDense: true,
                        fillColor: Colors.white,
                        filled: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send, color: AppColors.darkBlue),
                    onPressed: _send,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
