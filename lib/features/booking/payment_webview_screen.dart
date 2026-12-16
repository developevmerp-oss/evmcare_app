import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/constants/api_endpoints.dart';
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

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            if (_isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (url) {
            if (_isBookingStatusRedirect(url)) {
              _handleBookingRedirect(url);
              return;
            }
            if (widget.paymentSelectionMethod == 'Santim') {
              _controller.runJavaScript(
                "var el = document.getElementsByClassName('h-screen')[0]; if (el) el.style.height = '5000px';",
              );
            } else if (widget.paymentSelectionMethod == 'Stripe') {
              _controller.runJavaScript(
                "var root = document.getElementById('root'); if (root) { root.style.height = '5000px'; root.style.overflow = 'auto'; }",
              );
            } else if (widget.paymentSelectionMethod == 'Telebirr') {
              _controller.runJavaScript(
                "try { navigator.javaEnabled = function() { return false; }; delete window.webdriver; } catch(e) {}",
              );
            }
          },
        ),
      );

    _loadPaymentForm();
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
<body onload="document.forms[0].submit()">
  <form method="POST" action="${_escapeHtml(actionUrl)}">
    $hiddenFields
  </form>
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
    String actionUrl;
    Map<String, String> inputs;

    if (widget.paymentSelectionMethod == 'Santim') {
      actionUrl = '${ApiEndpoints.baseUrl}${ApiEndpoints.paymentSantim}';
      inputs = {'id': '${widget.webIrrId}'};
    } else if (widget.paymentSelectionMethod == 'Telebirr') {
      actionUrl = '${ApiEndpoints.baseUrl}${ApiEndpoints.paymentWebirr}';
      inputs = {'id': '${widget.webIrrId}'};
    } else if (widget.paymentSelectionMethod == 'Stripe') {
      actionUrl = '${ApiEndpoints.baseUrl}${ApiEndpoints.paymentStripe}';
      inputs = {'id': '${widget.webIrrId}'};
    } else if (widget.paymentSelectionMethod == 'CyberSource') {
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

    _controller.loadHtmlString(_autoSubmitHtml(actionUrl, inputs));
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
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
