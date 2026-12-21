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
      final res = await ApiClient.instance.get(
        ApiEndpoints.getWellnessCenterList,
      );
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
              .where(
                (e) => (e['name']?.toString() ?? '').toLowerCase().contains(q),
              )
              .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblWellnessCenterTitle'),
                onMenu: widget.onMenuPressed,
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: evmRoundedInputDecoration(
                    hint: s.get('lblSearch'),
                    prefixIcon: const Icon(Icons.search, color: AppColors.blue),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                0;
                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['name']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                        if ((item['description']?.toString() ??
                                                '')
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            item['description']?.toString() ??
                                                '',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.greyDark,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  EvmGradientButton(
                                    width:
                                        MediaQuery.sizeOf(context).width < 360
                                        ? 130
                                        : 148,
                                    height: 36,
                                    text: s.get('lblViewDiscussions'),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              WellnessDiscussionsScreen(
                                                categoryId: id,
                                                categoryName:
                                                    item['name']?.toString() ??
                                                    '',
                                              ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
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
    );
  }
}

class WellnessDiscussionsScreen extends StatefulWidget {
  final int categoryId;
  final String categoryName;
  const WellnessDiscussionsScreen({
    super.key,
    required this.categoryId,
    this.categoryName = '',
  });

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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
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
                              q['created_timestamp']?.toString(),
                            );
                            final catLabel =
                                (q['wellness_center_category']?.toString() ??
                                        '')
                                    .isNotEmpty
                                ? q['wellness_center_category'].toString()
                                : widget.categoryName;
                            return Padding(
                              padding: const EdgeInsets.only(
                                top: 10,
                                bottom: 10,
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  EvmCard(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      22,
                                      14,
                                      14,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '$ts | ${q['created_by_user_name'] ?? '-'}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.lightBlue,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          q['question']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                            color: AppColors.red,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          q['answer']?.toString() ?? '',
                                          maxLines: 5,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.black,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              minWidth: 140,
                                              maxWidth:
                                                  MediaQuery.sizeOf(context)
                                                          .width <
                                                      360
                                                  ? 156
                                                  : 175,
                                            ),
                                            child: EvmGradientButton(
                                              height: 36,
                                              text: s.get('lblViewDiscussion'),
                                              onPressed: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        WellnessQuestionDiscussionScreen(
                                                          questionData: {
                                                            ...q,
                                                            if (catLabel
                                                                .isNotEmpty)
                                                              'wellness_center_category':
                                                                  catLabel,
                                                            'created_timestamp':
                                                                ts,
                                                          },
                                                        ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (catLabel.isNotEmpty)
                                    Positioned(
                                      top: -2,
                                      left: 16,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE7E8EC),
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                        ),
                                        child: Text(
                                          catLabel,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: 195,
                        maxWidth: MediaQuery.sizeOf(context).width < 360
                            ? 215
                            : 240,
                      ),
                      child: EvmGradientButton(
                        height: 42,
                        text: s.get('lblStartANewDiscussion'),
                        trailing: const Icon(
                          Icons.arrow_forward,
                          color: Colors.white,
                          size: 17,
                        ),
                        onPressed: () async {
                          final added = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (_) => WellnessNewDiscussionScreen(
                                categoryId: widget.categoryId,
                              ),
                            ),
                          );
                          if (added == true) _load();
                        },
                      ),
                    ),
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
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblDiscussions'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'New Discussion',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _titleCtrl,
                        decoration: evmRoundedInputDecoration(
                          hint: 'Topic Title *',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _briefCtrl,
                        minLines: 4,
                        maxLines: 6,
                        decoration: evmRoundedInputDecoration(
                          hint: 'Topic Brief *',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: EvmGradientButton(
                      width: 165,
                      height: 40,
                      text: s.get('lblSubmitTopic'),
                      onPressed: _submit,
                    ),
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

class WellnessQuestionDiscussionScreen extends StatefulWidget {
  final Map<String, dynamic> questionData;
  const WellnessQuestionDiscussionScreen({
    super.key,
    required this.questionData,
  });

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
      await ApiClient.instance.post(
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
    final catLabel = q['wellness_center_category']?.toString() ?? 'Discussion';
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: catLabel,
                onBack: () => Navigator.of(context).pop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    EvmCard(
                      padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${q['created_timestamp'] ?? ''} | ${q['created_by_user_name'] ?? '-'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lightBlue,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            q['question']?.toString() ?? '',
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppColors.red,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            q['answer']?.toString() ?? '',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: -11,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7E8EC),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Text(
                          catLabel,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.blue,
                          ),
                        ),
                      ),
                    ),
                  ],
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
                          final by =
                              r['created_by_user_name']?.toString() ?? '';
                          final displayBy = (by.isEmpty || by == 'null')
                              ? '-'
                              : by;
                          final ts = DateTimeUtils.addThreeHoursFormatted(
                            r['created_timestamp']?.toString(),
                          );
                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$displayBy | $ts',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lightBlue,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  r['text']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.black,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 100,
                        child: TextField(
                          controller: _replyCtrl,
                          expands: true,
                          minLines: null,
                          maxLines: null,
                          textAlignVertical: TextAlignVertical.top,
                          decoration: evmRoundedInputDecoration(
                            hint: AppStrings.of(context).get('lblLeaveAReply'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      EvmGradientButton(
                        width: 175,
                        height: 40,
                        text: AppStrings.of(context).get('lblSubmitResponse'),
                        onPressed: _sendReply,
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
