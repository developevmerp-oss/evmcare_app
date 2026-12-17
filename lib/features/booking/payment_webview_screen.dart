import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/services/payment_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/common_widgets.dart';
import 'booking_status_screen.dart';

/// Exact port of Android `Fragment_WebView.java`, `Fragment_WebView_Laboratory.java`,
/// and `Fragment_Webview_Membership.java`.
class PaymentWebViewScreen extends StatefulWidget {
  final int webIrrId;
  final int type;
  final String paymentSelectionMethod; // 'Santim', 'Telebirr', 'Stripe', 'CyberSource', 'Flocash'
  final Map<String, String>? extraFormParams;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const PaymentWebViewScreen({
    super.key,
    required this.webIrrId,
    required this.type,
    required this.paymentSelectionMethod,
    this.extraFormParams,
    required this.onNavigateDestination,
  });

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _handledRedirect = false;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (url) {
            if (_isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
            }
          },
          onUrlChange: (change) {
            final url = change.url;
            if (url != null && _isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
            }
          },
          onNavigationRequest: (request) {
            final url = request.url;
            if (_isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
              return NavigationDecision.prevent;
            }
            if (!url.startsWith('http://') &&
                !url.startsWith('https://') &&
                url != 'about:blank' &&
                !url.startsWith('data:')) {
              _launchExternalScheme(url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (url) async {
            if (mounted) setState(() => _progress = 100);
            if (_isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
              return;
            }
            try {
              if (widget.paymentSelectionMethod == 'Santim') {
                await _controller.runJavaScript(
                  "var el = document.getElementsByClassName('h-screen')[0]; if (el) el.style.height = '5000px';",
                );
              } else if (widget.paymentSelectionMethod == 'Stripe') {
                await _controller.runJavaScript(
                  "var root = document.getElementById('root'); if (root) { root.style.height = '5000px'; root.style.overflow = 'auto'; }",
                );
              } else if (widget.paymentSelectionMethod == 'Telebirr') {
                await _controller.runJavaScript(
                  "try { navigator.javaEnabled = function() { return false; }; delete window.webdriver; } catch(e) {}",
                );
              }
            } catch (_) {}
          },
        ),
      );

    _loadPaymentForm();
  }

  Future<void> _launchExternalScheme(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
      if (url.startsWith('intent://')) {
        final fallbackMatch =
            RegExp(r'S\.browser_fallback_url=([^;]+)').firstMatch(url);
        if (fallbackMatch != null) {
          final decoded = Uri.decodeComponent(fallbackMatch.group(1)!);
          await _controller.loadRequest(Uri.parse(decoded));
        }
      }
    } catch (_) {}
  }

  bool _isBookingStatusRedirect(String url) {
    return url.contains(ApiEndpoints.paymentRedirectPrefix) ||
        url.contains(ApiEndpoints.legacyPaymentRedirectPrefix);
  }

  void _handleBookingRedirect(String url) {
    if (_handledRedirect || !mounted) return;
    _handledRedirect = true;

    final normalized = url.replaceFirst('#/bookingstatus', 'bookingstatus');
    final uri = Uri.tryParse(normalized);
    final params = uri?.queryParameters ?? {};
    final status = params['status'] ?? '';
    final msg = (params['msg'] ?? '').replaceAll('%20', ' ');
    final orderId = params['order_id'] ?? '';

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => BookingStatusScreen(
          bookingBundle: {
            'status': status,
            'msg': msg,
            'order_id': orderId,
            'type': widget.type,
            'is_amount_0': false,
          },
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  String _autoSubmitHtml(String actionUrl, Map<String, String> inputs) {
    final hiddenFields = inputs.entries
        .map((e) =>
            "<input type='hidden' name='${_escapeHtml(e.key)}' value='${_escapeHtml(e.value)}'/>")
        .join('\n');
    return '''
<!DOCTYPE html>
<html>
<body>
  <form id="paymentform" method="POST" action="${_escapeHtml(actionUrl)}">
    $hiddenFields
  </form>
  <script>document.getElementById('paymentform').submit();</script>
</body>
</html>
''';
  }

  String _escapeHtml(String v) => v
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  void _loadPaymentForm() {
    if (widget.paymentSelectionMethod == 'Santim' ||
        widget.paymentSelectionMethod == 'Telebirr' ||
        widget.paymentSelectionMethod == 'Stripe') {
      final path = widget.paymentSelectionMethod == 'Santim'
          ? ApiEndpoints.paymentSantim
          : (widget.paymentSelectionMethod == 'Telebirr'
              ? ApiEndpoints.paymentWebirr
              : ApiEndpoints.paymentStripe);
      final actionUrl = '${ApiEndpoints.baseUrl}$path';
      final bodyStr = 'id=${Uri.encodeQueryComponent('${widget.webIrrId}')}';
      _controller.loadRequest(
        Uri.parse(actionUrl),
        method: LoadRequestMethod.post,
        headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
        body: Uint8List.fromList(utf8.encode(bodyStr)),
      );
      return;
    }

    String actionUrl;
    Map<String, String> inputs;
    if (widget.paymentSelectionMethod == 'CyberSource') {
      actionUrl = 'https://secureacceptance.cybersource.com/pay';
      final raw = Map<String, String>.from(widget.extraFormParams ?? {});
      raw['signature'] = PaymentService.signCyberSource(raw);
      inputs = raw;
    } else {
      final prefs = AppPreferences.instance;
      actionUrl = 'https://fcms.flocash.com/ecom/ecommerce.do';
      inputs = {
        'merchant': 'info@evmcare.com',
        'merchant_name': 'Ethio Virtual Medicine PLC',
        'custom': '${prefs.id}',
        'customer_acc': prefs.email,
        'country': 'ET',
        'user_firstName': prefs.firstName,
        'user_lastName': prefs.lastName,
        'user_address': '${prefs.houseNo} ${prefs.street}',
        'user_city': prefs.city,
        'user_state': prefs.state,
        'user_postalCode': '${prefs.pinCode}',
        'user_email': prefs.email,
        'user_mobile': prefs.mobile,
        ...(widget.extraFormParams ?? {}),
      };
    }

    _controller.loadHtmlString(
      _autoSubmitHtml(actionUrl, inputs),
      baseUrl: ApiEndpoints.baseUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblPaymentDetails'),
            onBack: () => Navigator.of(context).pop(),
          ),
          if (_progress > 0 && _progress < 100)
            LinearProgressIndicator(
              value: _progress / 100.0,
              backgroundColor: AppColors.background,
              color: AppColors.darkBlue,
              minHeight: 3,
            ),
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
