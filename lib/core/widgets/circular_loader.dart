import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Exact port of Android `CircularLoader.java` (outer `#054f8b`, inner `#e6b322`, 500ms loop).
class CircularLoader extends StatefulWidget {
  final double size;
  const CircularLoader({super.key, this.size = 54});

  @override
  State<CircularLoader> createState() => _CircularLoaderState();
}

class _CircularLoaderState extends State<CircularLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) {
          return CustomPaint(
            painter: _CircularLoaderPainter(progress: _controller.value),
          );
        },
      ),
    );
  }
}

class _CircularLoaderPainter extends CustomPainter {
  final double progress;
  _CircularLoaderPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 4.5;
    final outerPaint = Paint()
      ..color = AppColors.loaderBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final innerPaint = Paint()
      ..color = AppColors.loaderGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = (math.min(size.width, size.height) / 2) - strokeWidth / 2;
    final innerRadius = outerRadius * 0.7;

    final outerStart = progress * 2 * math.pi;
    final innerStart = (1.0 - progress) * 2 * math.pi;
    const sweep = (270 / 180) * math.pi;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      outerStart,
      sweep,
      false,
      outerPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerRadius),
      innerStart,
      sweep,
      false,
      innerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class LoadingDialog {
  LoadingDialog._();

  static Route<void>? _activeRoute;
  static int _dialogSeq = 0;
  static int _activeId = 0;

  static void show(BuildContext context, [String message = 'Please wait...']) {
    if (_activeRoute != null && _activeRoute!.isActive) return;
    final id = ++_dialogSeq;
    _activeId = id;
    final hasMessage = message.trim().isNotEmpty;
    final navigator = Navigator.of(context, rootNavigator: true);

    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: hasMessage
            ? Dialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularLoader(size: 46),
                      const SizedBox(width: 18),
                      Flexible(
                        child: Text(
                          message,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : UnconstrainedBox(
                child: Material(
                  color: Colors.white,
                  elevation: 6,
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.all(22),
                    child: CircularLoader(size: 48),
                  ),
                ),
              ),
      ),
    );

    _activeRoute = route;
    navigator.push(route).then((_) {
      if (_activeId == id) {
        _activeRoute = null;
      }
    });
  }

  static void hide(BuildContext context) {
    final route = _activeRoute;
    if (route == null) return;
    _activeRoute = null;
    if (!route.isActive) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }
}
