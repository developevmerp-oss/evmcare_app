import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../network/api_client.dart';

/// Top curved dark-blue header used across Android fragments.
class EvmAppHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final List<Widget>? actions;

  const EvmAppHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onMenu,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF064E89), Color(0xFF2196BD)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(14),
        ),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        bottom: 14,
        left: 12,
        right: 12,
      ),
      child: Row(
        children: [
          if (onMenu != null)
            IconButton(
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: onMenu,
            ),
          if (onBack != null)
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
              onPressed: onBack,
            ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

/// Authenticated network image widget (mirrors `AndroidNetworking.get` + Basic/Bearer headers).
class AuthNetworkImage extends StatefulWidget {
  final String endpoint;
  final Map<String, dynamic>? queryParams;
  final String placeholderAsset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool circular;
  final String requestType;
  final Uint8List? initialBytes;
  final BorderRadius? borderRadius;

  const AuthNetworkImage({
    super.key,
    required this.endpoint,
    this.queryParams,
    required this.placeholderAsset,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.circular = false,
    this.requestType = 'Patient',
    this.initialBytes,
    this.borderRadius,
  });

  @override
  State<AuthNetworkImage> createState() => _AuthNetworkImageState();
}

class _AuthNetworkImageState extends State<AuthNetworkImage> {
  static final Map<String, Uint8List> _memoryCache = {};
  Uint8List? _bytes;

  String get _cacheKey =>
      '${widget.endpoint}?${widget.queryParams?.entries.map((e) => '${e.key}=${e.value}').join('&') ?? ''}';

  @override
  void initState() {
    super.initState();
    _bytes = widget.initialBytes;
    if (_bytes == null && widget.endpoint.isNotEmpty) {
      final cached = _memoryCache[_cacheKey];
      if (cached != null) {
        _bytes = cached;
      } else {
        _load();
      }
    }
  }

  @override
  void didUpdateWidget(covariant AuthNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endpoint != widget.endpoint ||
        oldWidget.queryParams.toString() != widget.queryParams.toString()) {
      _bytes = widget.initialBytes ?? _memoryCache[_cacheKey];
      if (_bytes == null && widget.endpoint.isNotEmpty) {
        _load();
      }
    }
  }

  Future<void> _load() async {
    final data = await ApiClient.instance.getImageBytes(
      widget.endpoint,
      queryParams: widget.queryParams,
      requestType: widget.requestType,
    );
    if (data != null && mounted) {
      _memoryCache[_cacheKey] = data;
      setState(() => _bytes = data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _bytes != null
        ? Image.memory(
            _bytes!,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            errorBuilder: (_, __, ___) => Image.asset(
              widget.placeholderAsset,
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
            ),
          )
        : Image.asset(
            widget.placeholderAsset,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
          );

    if (widget.circular) {
      return ClipOval(child: img);
    }
    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.circular(8),
      child: img,
    );
  }
}

class EvmShimmerList extends StatelessWidget {
  final int count;
  final double height;
  const EvmShimmerList({super.key, this.count = 8, this.height = 100});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: AppColors.greyShimmer,
        highlightColor: Colors.white,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.greyShimmer,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class RequiredLabel extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const RequiredLabel(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: text,
        style: style ??
            const TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
        children: const [
          TextSpan(
            text: ' *',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// Exact port of Fragment_Alert 4-line collapse with `Show More` / `Show Less`.
class ExpandableReadMoreText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const ExpandableReadMoreText({super.key, required this.text, this.style});

  @override
  State<ExpandableReadMoreText> createState() => _ExpandableReadMoreTextState();
}

class _ExpandableReadMoreTextState extends State<ExpandableReadMoreText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final textStyle = widget.style ??
        const TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 13,
          color: AppColors.black,
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final span = TextSpan(text: widget.text, style: textStyle);
        final tp = TextPainter(
          text: span,
          maxLines: 4,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: constraints.maxWidth);

        if (!tp.didExceedMaxLines) {
          return Text(widget.text, style: textStyle);
        }

        if (_expanded) {
          return RichText(
            text: TextSpan(
              style: textStyle,
              children: [
                TextSpan(text: widget.text),
                TextSpan(
                  text: ' ${s.get('lblShowLess')}',
                  style: const TextStyle(
                    color: AppColors.lightBlue,
                    fontWeight: FontWeight.w600,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => setState(() => _expanded = false),
                ),
              ],
            ),
          );
        }

        final endOffset = tp
            .getPositionForOffset(Offset(constraints.maxWidth * 0.72, tp.height))
            .offset;
        final safeEnd = endOffset.clamp(0, widget.text.length);
        final truncated = widget.text.substring(0, safeEnd).trimRight();

        return RichText(
          text: TextSpan(
            style: textStyle,
            children: [
              TextSpan(text: '$truncated... '),
              TextSpan(
                text: s.get('lblShowMore'),
                style: const TextStyle(
                  color: AppColors.lightBlue,
                  fontWeight: FontWeight.w600,
                ),
                recognizer: TapGestureRecognizer()
                  ..onTap = () => setState(() => _expanded = true),
              ),
            ],
          ),
        );
      },
    );
  }
}

void showToast(BuildContext context, String message) {
  if (message.isEmpty) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Montserrat'),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}

Future<void> showNoInternetDialog(
  BuildContext context, {
  required VoidCallback onRetry,
}) async {
  final s = AppStrings.of(context);
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 54, color: AppColors.red),
            const SizedBox(height: 12),
            Text(
              s.get('lblNotConnectedToInternet'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkBlue,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                onRetry();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    ),
  );
}
