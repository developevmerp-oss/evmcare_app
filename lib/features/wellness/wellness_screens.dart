import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of `Fragment_Wellness_Center_List`, `Fragment_Wellness_Center_Discussions`,
/// `Fragment_Wellness_center_New_Discussion`, and `Fragment_Wellness_Center_Question_Discussion`.
class WellnessCenterListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const WellnessCenterListScreen({super.key, required this.onMenuPressed});

  @override
  State<WellnessCenterListScreen> createState() =>
      _WellnessCenterListScreenState();
}

class _WellnessCenterListScreenState extends State<WellnessCenterListScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res =
          await ApiClient.instance.get(ApiEndpoints.getWellnessCenterList);
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _items
        : _items
            .where((e) =>
                (e['name']?.toString() ?? '').toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblWellnessCenterTitle'),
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
              onRefresh: _load,
              child: _loading
                  ? const EvmShimmerList(count: 5, height: 95)
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final item = filtered[i];
                        final id =
                            int.tryParse(item['id']?.toString() ?? '0') ?? 0;
                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              item['name']?.toString() ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary),
                            ),
                            subtitle: Text(item['description']?.toString() ?? ''),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkBlue,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        WellnessDiscussionsScreen(
                                            categoryId: id),
                                  ),
                                );
                              },
                              child: Text(s.get('lblViewDiscussions')),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class WellnessDiscussionsScreen extends StatefulWidget {
  final int categoryId;
  const WellnessDiscussionsScreen({super.key, required this.categoryId});

  @override
  State<WellnessDiscussionsScreen> createState() =>
      _WellnessDiscussionsScreenState();
}

class _WellnessDiscussionsScreenState extends State<WellnessDiscussionsScreen> {
  List<Map<String, dynamic>> _questions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.wellnessCenterQuestionsList,
        paramString: 'wellness_center_category_id=${widget.categoryId}',
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _questions = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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
            title: s.get('lblWellnessCenterQuestions'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? const EvmShimmerList(count: 5, height: 110)
                  : _questions.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _questions.length,
                          itemBuilder: (_, i) {
                            final q = _questions[i];
                            final ts = DateTimeUtils.addThreeHoursFormatted(
                                q['created_timestamp']?.toString());
                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(
                                  q['question']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary),
                                ),
                                subtitle: Text(
                                  '${q['answer'] ?? ''}\n${q['created_by_user_name'] ?? ''} • $ts',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          WellnessQuestionDiscussionScreen(
                                        questionData: {
                                          ...q,
                                          'created_timestamp': ts,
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
              borderRadius: BorderRadius.circular(24),
              onTap: () async {
                final added = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => WellnessNewDiscussionScreen(
                      categoryId: widget.categoryId,
                    ),
                  ),
                );
                if (added == true) _load();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_comment, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      s.get('lblStartANewDiscussion'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WellnessNewDiscussionScreen extends StatefulWidget {
  final int categoryId;
  const WellnessNewDiscussionScreen({super.key, required this.categoryId});

  @override
  State<WellnessNewDiscussionScreen> createState() =>
      _WellnessNewDiscussionScreenState();
}

class _WellnessNewDiscussionScreenState
    extends State<WellnessNewDiscussionScreen> {
  final _titleCtrl = TextEditingController();
  final _briefCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _briefCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    if (_titleCtrl.text.trim().isEmpty) {
      showToast(context, 'Please enter Topic Title');
      return;
    }
    if (_briefCtrl.text.trim().isEmpty) {
      showToast(context, 'Please enter Topic Brief');
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.wellnessCenterQuestionsSave,
        body: {
          'question': _titleCtrl.text.trim(),
          'answer': _briefCtrl.text.trim(),
          'wellness_center_category_id': widget.categoryId,
          'created_by_user_type': 5,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
            title: s.get('lblDiscussions'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'New Discussion',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Topic Title *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _briefCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Topic Brief *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _submit,
                      child: Text(s.get('lblSubmitTopic')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WellnessQuestionDiscussionScreen extends StatefulWidget {
  final Map<String, dynamic> questionData;
  const WellnessQuestionDiscussionScreen(
      {super.key, required this.questionData});

  @override
  State<WellnessQuestionDiscussionScreen> createState() =>
      _WellnessQuestionDiscussionScreenState();
}

class _WellnessQuestionDiscussionScreenState
    extends State<WellnessQuestionDiscussionScreen> {
  final _replyCtrl = TextEditingController();
  List<Map<String, dynamic>> _replies = [];
  bool _loading = true;

  int get _questionId =>
      int.tryParse(widget.questionData['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadReplies();
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReplies() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.wellnessCenterQuestionsDiscussionList,
        body: {'wellness_center_question_id': _questionId, 'status': 1},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _replies = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendReply() async {
    final txt = _replyCtrl.text.trim();
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.wellnessCenterQuestionsDiscussionSave,
        body: {
          'text': txt,
          'wellness_center_question_id': _questionId,
          'created_by_user_type': 5,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      _replyCtrl.clear();
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      _loadReplies();
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['obj']?.toString() ?? e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.questionData;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: q['wellness_center_category']?.toString() ?? 'Discussion',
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
                  Text(q['question']?.toString() ?? '',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(q['answer']?.toString() ?? ''),
                  const SizedBox(height: 4),
                  Text(
                    '${q['created_by_user_name'] ?? ''} • ${q['created_timestamp'] ?? ''}',
                    style:
                        const TextStyle(fontSize: 11, color: AppColors.greyDark),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const EvmShimmerList(count: 4, height: 70)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _replies.length,
                    itemBuilder: (_, i) {
                      final r = _replies[i];
                      final by = r['created_by_user_name']?.toString() ?? '';
                      final displayBy =
                          (by.isEmpty || by == 'null') ? '-' : by;
                      final ts = DateTimeUtils.addThreeHoursFormatted(
                          r['created_timestamp']?.toString());
                      return Card(
                        color: Colors.white,
                        child: ListTile(
                          title: Text(r['text']?.toString() ?? ''),
                          subtitle: Text('$displayBy • $ts'),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _replyCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: AppStrings.of(context).get('lblLeaveAReply'),
                    isDense: true,
                    fillColor: Colors.white,
                    filled: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _sendReply,
                  child: Text(AppStrings.of(context).get('lblSubmitResponse')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
