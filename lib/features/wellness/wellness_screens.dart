import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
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
    extends State<WellnessQuestionDiscussionScreen> with WidgetsBindingObserver {
  final _replyCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> _replies = [];
  bool _loading = true;
  bool _isFetching = false;
  Timer? _pollTimer;

  int get _questionId =>
      int.tryParse(widget.questionData['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadReplies();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          state != AppLifecycleState.paused &&
          state != AppLifecycleState.detached) {
        _loadReplies(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _replyCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadReplies(silent: true);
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

  bool _repliesChanged(
      List<Map<String, dynamic>> a, List<Map<String, dynamic>> b) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (a[i]['id'] != b[i]['id'] || a[i]['text'] != b[i]['text']) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadReplies({bool silent = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    if (!silent && _replies.isEmpty) {
      setState(() => _loading = true);
    }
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
      final changed = _repliesChanged(_replies, list);
      if (changed || _loading) {
        setState(() {
          _replies = list;
          _loading = false;
        });
        if (changed) _scrollToBottom();
      }
    } catch (_) {
      if (mounted && _loading) setState(() => _loading = false);
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _sendReply() async {
    final txt = _replyCtrl.text.trim();
    if (txt.isEmpty) return;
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

  bool _isMyReply(Map<String, dynamic> r, String displayBy) {
    final prefs = AppPreferences.instance;
    final myId = prefs.id.toString();
    final createdById = r['created_by_id']?.toString() ?? '';
    if (myId.isNotEmpty && myId != '0' && createdById == myId) {
      return true;
    }
    final myName = '${prefs.firstName} ${prefs.lastName}'.trim().toLowerCase();
    final userType = r['created_by_user_type']?.toString() ?? '';
    return userType == '5' &&
        myName.isNotEmpty &&
        displayBy.trim().toLowerCase() == myName;
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.questionData;
    final catLabel = q['wellness_center_category']?.toString() ?? 'Discussion';
    final screenW = MediaQuery.sizeOf(context).width;
    final isSmall = screenW < 360;
    final maxBubbleW = screenW * 0.78;
    final questionAnswer = (q['answer']?.toString() ?? '').trim();

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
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
                padding: EdgeInsets.fromLTRB(
                  isSmall ? 10 : 14,
                  14,
                  isSmall ? 10 : 14,
                  6,
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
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
                          Text(
                            '${q['created_timestamp'] ?? ''} • ${q['created_by_user_name'] ?? '-'}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: isSmall ? 10.5 : 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lightBlue,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            q['question']?.toString() ?? '',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: isSmall ? 14 : 15,
                              color: AppColors.darkBlue,
                            ),
                          ),
                          if (questionAnswer.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              questionAnswer,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: isSmall ? 12 : 13,
                                color: AppColors.greyDark,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      top: -10,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.darkBlue, AppColors.lightBlue],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          catLabel,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const EvmShimmerList(count: 4, height: 64)
                    : _replies.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                AppStrings.of(context).get('lblLeaveAReply'),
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
                              final isMe = _isMyReply(r, displayBy);
                              final initial = displayBy != '-'
                                  ? displayBy.trim()[0].toUpperCase()
                                  : '?';

                              final bubble = ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: maxBubbleW),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: isMe
                                        ? const LinearGradient(
                                            colors: [
                                              AppColors.darkBlue,
                                              AppColors.lightBlue,
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color: isMe ? null : Colors.white,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(16),
                                      topRight: const Radius.circular(16),
                                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                                      bottomRight:
                                          Radius.circular(isMe ? 4 : 16),
                                    ),
                                    border: isMe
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
                                        if (!isMe) ...[
                                          Text(
                                            displayBy,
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
                                          r['text']?.toString() ?? '',
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: isSmall ? 13 : 13.5,
                                            color: isMe
                                                ? Colors.white
                                                : AppColors.black,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Align(
                                          alignment: Alignment.bottomRight,
                                          child: Text(
                                            ts,
                                            style: TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontSize: 9.5,
                                              color: isMe
                                                  ? Colors.white70
                                                  : AppColors.greyDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  mainAxisAlignment: isMe
                                      ? MainAxisAlignment.end
                                      : MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (!isMe) ...[
                                      CircleAvatar(
                                        radius: isSmall ? 13 : 15,
                                        backgroundColor: AppColors.darkBlue,
                                        child: Text(
                                          initial,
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
                          controller: _replyCtrl,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 13 : 14,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                AppStrings.of(context).get('lblLeaveAReply'),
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
                      onTap: _sendReply,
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
}
