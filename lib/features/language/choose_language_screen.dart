import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

class ChooseLanguageScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const ChooseLanguageScreen({super.key, required this.onMenuPressed});

  @override
  State<ChooseLanguageScreen> createState() => _ChooseLanguageScreenState();
}

class _ChooseLanguageScreenState extends State<ChooseLanguageScreen> {
  Future<void> _selectLanguage(String code) async {
    final localeProvider = context.read<LocaleProvider>();
    final s = AppStrings.of(context);

    if (code == 'am' && !localeProvider.isAmharicInSystemLocales()) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.get('lblLanguageNotFound')),
          content: Text(s.get('lblAddAmharicLanguage')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(s.get('lblOk')),
            ),
          ],
        ),
      );
      return;
    }

    await localeProvider.setLanguage(code);
    if (!mounted) return;
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.chooseLanguage,
        body: {'preferred_language_code': code},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isAmharic = context.watch<LocaleProvider>().isAmharic;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('TitleChooseLan'),
            onMenu: widget.onMenuPressed,
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Card(
                  color: Colors.white,
                  child: CheckboxListTile(
                    value: !isAmharic,
                    activeColor: AppColors.darkBlue,
                    title: const Text(
                      'English',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onChanged: (v) {
                      if (v == true && isAmharic) _selectLanguage('en');
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.white,
                  child: CheckboxListTile(
                    value: isAmharic,
                    activeColor: AppColors.darkBlue,
                    title: const Text(
                      'አማርኛ (Amharic)',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onChanged: (v) {
                      if (v == true && !isAmharic) _selectLanguage('am');
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
