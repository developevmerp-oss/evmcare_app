import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../network/api_client.dart';
import '../storage/app_preferences.dart';
import '../utils/date_time_utils.dart';

/// Callback registered by `MainDrawerShell` so pushed routes can open the drawer.
VoidCallback? evmGlobalOpenDrawer;

/// Callback registered by `MainDrawerShell` to open the drawer over a pushed route
/// without popping back to the module's first screen.
void Function(BuildContext context)? evmGlobalOpenDrawerOnContext;

/// Top curved dark-blue header matching Android `@drawable/curve_box_bottom_20dp`.
class EvmAppHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final List<Widget>? actions;
  final String? rightTextAction;
  final VoidCallback? onRightTextAction;
  final String? rightText;
  final VoidCallback? onRightText;
  final bool showRightBackText;
  final bool showMenuButton;

  const EvmAppHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onMenu,
    this.actions,
    this.rightTextAction,
    this.onRightTextAction,
    this.rightText,
    this.onRightText,
    this.showRightBackText = true,
    this.showMenuButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final VoidCallback? rawMenu =
        onMenu ?? (showMenuButton ? evmGlobalOpenDrawer : null);
    final VoidCallback? effectiveMenu = rawMenu == null
        ? null
        : () {
            final nav = Navigator.of(context);
            if (nav.canPop() && evmGlobalOpenDrawerOnContext != null) {
              evmGlobalOpenDrawerOnContext!(context);
            } else {
              rawMenu.call();
            }
          };

    final bool showLeftBack = effectiveMenu == null && onBack != null;
    final bool showRightBack =
        onBack != null && showRightBackText && effectiveMenu != null;

    final screenW = MediaQuery.sizeOf(context).width;
    final titleFontSize = screenW < 360 ? 15.0 : 17.0;
    final rightFontSize = screenW < 360 ? 12.5 : 14.0;
    final rightHPad = screenW < 360 ? 6.0 : 10.0;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF064E89), Color(0xFF2196BD)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.28,
                  child: Image.asset(
                    'assets/images/plus.png',
                    width: 52,
                    height: 52,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                top: 4,
                bottom: 10,
                left: 6,
                right: 6,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    if (effectiveMenu != null)
                      IconButton(
                        icon: Image.asset(
                          'assets/images/ic_menu_icon.png',
                          width: 24,
                          height: 24,
                          color: Colors.white,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.menu, color: Colors.white),
                        ),
                        onPressed: effectiveMenu,
                      )
                    else if (showLeftBack)
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: onBack,
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (actions != null) ...actions!,
                          if ((rightTextAction ?? rightText) != null &&
                              (onRightTextAction ?? onRightText) != null)
                            InkWell(
                              onTap: onRightTextAction ?? onRightText,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: rightHPad, vertical: 8),
                                child: Text(
                                  (rightTextAction ?? rightText)!,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: rightFontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          if (showRightBack)
                            InkWell(
                              onTap: onBack,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: rightHPad, vertical: 8),
                                child: Text(
                                  s.get('lblBack'),
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: rightFontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom-right `@drawable/plus_red` watermark placed behind scrolling content.
class EvmPlusRedWatermark extends StatelessWidget {
  const EvmPlusRedWatermark({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Image.asset(
          'assets/images/plus_red.png',
          width: 110,
          height: 110,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Bordered white card matching Android `@drawable/grey_box_for_doctor_list`.
class EvmCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color borderColor;
  final Color backgroundColor;
  final double? width;
  final double? height;

  const EvmCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 13,
    this.borderColor = AppColors.cardStroke,
    this.backgroundColor = Colors.white,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
    if (width != null || height != null || margin != null) {
      card = Container(
        width: width,
        height: height,
        margin: margin,
        child: card,
      );
    }
    return card;
  }
}

/// Primary gradient CTA button matching Android `@drawable/gradient_btn_all`.
class EvmGradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final double borderRadius;
  final double height;
  final double? width;
  final bool uppercase;
  final Widget? trailing;
  final Widget? leading;
  final EdgeInsetsGeometry padding;

  const EvmGradientButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.borderRadius = 8,
    this.height = 44,
    this.width,
    this.uppercase = false,
    this.trailing,
    this.leading,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final label = uppercase ? text.toUpperCase() : text;
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final textWidget = Text(
      label,
      maxLines: label.contains('\n') ? 3 : 2,
      softWrap: true,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: isSmall ? 12 : 13,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
    );
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(borderRadius),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(borderRadius),
        child: Ink(
          width: width,
          padding: padding,
          decoration: BoxDecoration(
            gradient: onPressed != null
                ? const LinearGradient(
                    colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                : const LinearGradient(
                    colors: [AppColors.greyLight, AppColors.greyLight],
                  ),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 6)],
                Flexible(
                  child: label.contains('\n')
                      ? textWidget
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: textWidget,
                        ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vertical dashed divider matching Android `DashedLineView`.
class DashedDividerVertical extends StatelessWidget {
  final double height;
  final double width;
  final Color color;

  const DashedDividerVertical({
    super.key,
    this.height = 85,
    this.width = 1,
    this.color = AppColors.cardStroke,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _DashedLinePainter(color: color, vertical: true)),
    );
  }
}

/// Horizontal dashed divider matching Android `HorizontalDashedLineView`.
class DashedDividerHorizontal extends StatelessWidget {
  final double marginVertical;
  final double? width;
  final Color color;

  const DashedDividerHorizontal({
    super.key,
    this.marginVertical = 6,
    this.width,
    this.color = AppColors.cardStroke,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: marginVertical),
      child: SizedBox(
        width: width ?? double.infinity,
        height: 1,
        child: CustomPaint(
            painter: _DashedLinePainter(color: color, vertical: false)),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  final bool vertical;
  _DashedLinePainter({required this.color, required this.vertical});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    double pos = 0;
    final limit = vertical ? size.height : size.width;
    while (pos < limit) {
      final end = (pos + dash).clamp(0.0, limit);
      if (vertical) {
        canvas.drawLine(Offset(0, pos), Offset(0, end), paint);
      } else {
        canvas.drawLine(Offset(pos, 0), Offset(end, 0), paint);
      }
      pos += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.vertical != vertical;
}

/// 26dp circular icon badge matching `@drawable/ic_ellipse_26`.
class CircleIconBadge extends StatelessWidget {
  final String? asset;
  final Object? icon;
  final IconData fallbackIcon;
  final Color iconColor;
  final double size;
  final double? iconSize;

  const CircleIconBadge({
    super.key,
    this.asset,
    this.icon,
    this.fallbackIcon = Icons.info_outline,
    this.iconColor = AppColors.primary,
    this.size = 24,
    this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    final String? resolvedAsset = asset ?? (icon is String ? icon as String : null);
    final IconData resolvedIcon = icon is IconData ? icon as IconData : fallbackIcon;
    final double effectiveIconSize = iconSize ?? (size * 0.54);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.greyDark, width: 0.7),
      ),
      alignment: Alignment.center,
      child: resolvedAsset != null
          ? Image.asset(
              resolvedAsset,
              width: effectiveIconSize,
              height: effectiveIconSize,
              errorBuilder: (_, __, ___) =>
                  Icon(resolvedIcon, size: effectiveIconSize, color: iconColor),
            )
          : Icon(resolvedIcon, size: effectiveIconSize, color: iconColor),
    );
  }
}

/// Top-right green pill matching `@drawable/green_bg_curve` (`Profile Verified`).
class VerifiedProfileBadge extends StatelessWidget {
  final String? label;
  final String? text;
  const VerifiedProfileBadge({super.key, this.label, this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.greenPillBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/verify.png',
            width: 14,
            height: 14,
            color: AppColors.green,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.verified, size: 14, color: AppColors.green),
          ),
          const SizedBox(width: 4),
          Text(
            label ?? text ?? 'Profile Verified',
            style: const TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.green,
            ),
          ),
        ],
      ),
    );
  }
}

/// Joined flat-seam segmented toggle matching `rbtn_selector_left`/`middle`/`right`.
class SegmentedControlRow extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const SegmentedControlRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = MediaQuery.sizeOf(context).width < 360 ? 11.0 : 12.5;
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.darkBlue, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: List.generate(labels.length, (i) {
              final selected = i == selectedIndex;
              return Expanded(
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 38),
                    decoration: BoxDecoration(
                      gradient: selected
                          ? const LinearGradient(
                              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                            )
                          : null,
                      color: selected ? null : Colors.white,
                      border: i > 0
                          ? const Border(
                              left: BorderSide(
                                  color: AppColors.darkBlue, width: 0.9),
                            )
                          : null,
                    ),
                    alignment: Alignment.center,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: fontSize,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : AppColors.lblBlue,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Input decoration matching Android `@drawable/rounded_box11`.
InputDecoration evmRoundedInputDecoration({
  String? hintText,
  String? hint,
  String? labelText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  Color? fillColor,
  EdgeInsetsGeometry? contentPadding,
}) {
  return InputDecoration(
    hintText: hintText ?? hint,
    labelText: labelText,
    filled: true,
    fillColor: fillColor ?? Colors.white,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    contentPadding:
        contentPadding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.blue, width: 1),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.blue, width: 1),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.darkBlue, width: 1.4),
    ),
  );
}

/// Exact port of Android `Spinner` with `@drawable/spinner_bg` (1dp `#233861` border,
/// 10dp radius, `ic_down_arrow_grey` right arrow) and `@drawable/spinner_background_border` popup.
class EvmSpinnerField<T> extends StatelessWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final Widget? hint;
  final double minHeight;
  final double? menuMaxHeight;

  const EvmSpinnerField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.minHeight = 45,
    this.menuMaxHeight,
  });

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    DropdownMenuItem<T>? selectedItem;
    for (final item in items) {
      if (item.value == value) {
        selectedItem = item;
        break;
      }
    }

    return Builder(
      builder: (fieldCtx) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onChanged == null || items.isEmpty
            ? null
            : () => _openAnchoredMenu(fieldCtx),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF233861), width: 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: isSmall ? 13 : 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: selectedItem?.child ??
                      hint ??
                      const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 8),
              Image.asset(
                'assets/images/ic_down_arrow_grey.png',
                width: 15,
                height: 15,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: AppColors.greyDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAnchoredMenu(BuildContext fieldCtx) async {
    final renderBox = fieldCtx.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final topLeft = renderBox.localToGlobal(Offset.zero);
    final fieldSize = renderBox.size;
    final media = MediaQuery.of(fieldCtx);
    final screenH = media.size.height;
    final screenW = media.size.width;
    final bottomSafe = media.padding.bottom;
    final topSafe = media.padding.top;
    final isSmall = screenW < 360;

    final availableBelow = screenH - topLeft.dy - bottomSafe - 12;
    final availableAbove = (topLeft.dy + fieldSize.height) - topSafe - 12;
    final openBelow = availableBelow >= 160 || availableBelow >= availableAbove;
    final rawMaxH = openBelow ? availableBelow : availableAbove;
    final maxH = (menuMaxHeight != null && menuMaxHeight! < rawMaxH)
        ? menuMaxHeight!
        : rawMaxH.clamp(120.0, screenH * 0.72);

    final picked = await showGeneralDialog<T>(
      context: fieldCtx,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dialogCtx, _, __) {
        return Stack(
          children: [
            Positioned(
              left: topLeft.dx.clamp(8.0, screenW - fieldSize.width - 8.0),
              top: openBelow ? topLeft.dy : null,
              bottom: openBelow
                  ? null
                  : (screenH - (topLeft.dy + fieldSize.height)),
              width: fieldSize.width,
              child: Material(
                color: Colors.white,
                elevation: 8,
                shadowColor: Colors.black26,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0xFF233861), width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxH),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (_, idx) {
                      final item = items[idx];
                      final isSelected = item.value == value;
                      return InkWell(
                        onTap: item.enabled
                            ? () => Navigator.of(dialogCtx).pop(item.value)
                            : null,
                        child: Container(
                          width: double.infinity,
                          color: isSelected
                              ? AppColors.background
                              : Colors.transparent,
                          padding: EdgeInsets.symmetric(
                            horizontal: isSmall ? 12 : 16,
                            vertical: isSmall ? 10 : 12,
                          ),
                          child: DefaultTextStyle(
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: isSmall ? 13 : 14,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: item.enabled
                                  ? Colors.black87
                                  : AppColors.greyDark,
                            ),
                            child: item.child,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (picked != null || (items.any((e) => e.value == null))) {
      if (picked != null) onChanged?.call(picked);
    }
  }
}

/// Android-parity Wallet selection card (`wallet_solid` left icon, checkbox left, amount right).
class WalletSelectionCard extends StatelessWidget {
  final String countryLabel;
  final double walletAmount;
  final String currency;
  final bool useWallet;
  final ValueChanged<bool>? onChanged;

  const WalletSelectionCard({
    super.key,
    required this.countryLabel,
    required this.walletAmount,
    required this.currency,
    required this.useWallet,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final enabled = walletAmount > 0 && onChanged != null;
    return EvmCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Image.asset(
            'assets/images/wallet_solid.png',
            width: 30,
            height: 30,
            color: AppColors.primary,
            errorBuilder: (_, __, ___) => const Icon(
              Icons.account_balance_wallet,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  countryLabel,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.lblBlue,
                  ),
                ),
                InkWell(
                  onTap: enabled ? () => onChanged!(!useWallet) : null,
                  child: Row(
                    children: [
                      Checkbox(
                        value: useWallet,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        activeColor: AppColors.darkBlue,
                        onChanged: enabled ? (v) => onChanged!(v ?? false) : null,
                      ),
                      Flexible(
                        child: Text(
                          s.get('lblUseWalletAmount'),
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            color: enabled ? AppColors.black : AppColors.greyDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$currency ${DateTimeUtils.formatAmount(walletAmount)}',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: enabled ? AppColors.lblBlue : AppColors.greyDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Android-parity Bill Details card with expandable BookMyShow-style Platform Fee breakdown.
class BillDetailsCard extends StatefulWidget {
  final String feeLabel;
  final double feeAmount;
  final double platformFeeAmount;
  final double platformFeeBase;
  final double platformFeeTax;
  final double platformFeeTaxPercentage;
  final double usedWalletAmount;
  final double finalPayable;
  final String currency;

  const BillDetailsCard({
    super.key,
    required this.feeLabel,
    required this.feeAmount,
    this.platformFeeAmount = 0,
    this.platformFeeBase = 0,
    this.platformFeeTax = 0,
    this.platformFeeTaxPercentage = 0,
    required this.usedWalletAmount,
    required this.finalPayable,
    required this.currency,
  });

  @override
  State<BillDetailsCard> createState() => _BillDetailsCardState();
}

class _BillDetailsCardState extends State<BillDetailsCard> {
  bool _platformFeeExpanded = false;

  String _formatTaxLabel(AppStrings s, double taxPct) {
    final baseLabel = s.get('lblTax');
    final safePct = taxPct < 0 ? 0.0 : taxPct;
    final pctStr = safePct == safePct.roundToDouble()
        ? safePct.toInt().toString()
        : safePct.toStringAsFixed(1);
    return '$baseLabel ($pctStr%)';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final labelStyle = TextStyle(
      fontSize: isSmall ? 11.5 : 12,
      color: AppColors.greyDark,
    );
    final subLabelStyle = TextStyle(
      fontSize: isSmall ? 11 : 11.5,
      color: AppColors.greyDark,
    );
    final valueStyle = TextStyle(
      fontSize: isSmall ? 11.5 : 12,
      fontWeight: FontWeight.w600,
    );
    final subValueStyle = TextStyle(
      fontSize: isSmall ? 11 : 11.5,
      fontWeight: FontWeight.w500,
      color: AppColors.darkBlue,
    );

    return EvmCard(
      padding: EdgeInsets.all(isSmall ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.get('lblBillDetails'),
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: isSmall ? 13 : 14,
              fontWeight: FontWeight.bold,
              color: AppColors.lblBlue,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(widget.feeLabel, style: labelStyle)),
              const SizedBox(width: 8),
              Text(
                '${widget.currency} ${DateTimeUtils.formatAmount(widget.feeAmount)}',
                style: valueStyle,
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(
              () => _platformFeeExpanded = !_platformFeeExpanded,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            s.get('lblPlatformFee'),
                            style: labelStyle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _platformFeeExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: isSmall ? 16 : 18,
                          color: AppColors.lblBlue,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${widget.currency} ${DateTimeUtils.formatAmount(widget.platformFeeAmount)}',
                    style: valueStyle,
                  ),
                ],
              ),
            ),
          ),
          if (_platformFeeExpanded) ...[
            const SizedBox(height: 4),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isSmall ? 8 : 10,
                vertical: isSmall ? 6 : 8,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAFD),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.cardStroke),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          s.get('lblBaseAmount'),
                          style: subLabelStyle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.currency} ${DateTimeUtils.formatAmount(widget.platformFeeBase)}',
                        style: subValueStyle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _formatTaxLabel(s, widget.platformFeeTaxPercentage),
                          style: subLabelStyle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.currency} ${DateTimeUtils.formatAmount(widget.platformFeeTax)}',
                        style: subValueStyle,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(s.get('lblWalletAmount'), style: labelStyle),
              ),
              const SizedBox(width: 8),
              Text(
                '${widget.currency} ${DateTimeUtils.formatAmount(widget.usedWalletAmount)}',
                style: valueStyle,
              ),
            ],
          ),
          const DashedDividerHorizontal(marginVertical: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  s.get('lblTotalPayable'),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: isSmall ? 12.5 : 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lblBlue,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${widget.currency} ${DateTimeUtils.formatAmount(widget.finalPayable)}',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: isSmall ? 12.5 : 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.lblBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Floating sticky bottom pay bar matching `rlPayNow` across Android payment screens.
class StickyPayBottomBar extends StatelessWidget {
  final String paymentMethodLabel;
  final VoidCallback? onSelectPaymentMethod;
  final double finalPayable;
  final String currency;
  final bool forceBookNow;
  final bool hidePayUsing;
  final VoidCallback onPayPressed;

  const StickyPayBottomBar({
    super.key,
    required this.paymentMethodLabel,
    this.onSelectPaymentMethod,
    required this.finalPayable,
    required this.currency,
    this.forceBookNow = false,
    this.hidePayUsing = false,
    required this.onPayPressed,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isFree = forceBookNow || finalPayable <= 0;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.cardStroke, width: 1),
          boxShadow: const [
            BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Row(
          children: [
            if (!hidePayUsing)
              Expanded(
                flex: 4,
                child: InkWell(
                  onTap: isFree ? null : onSelectPaymentMethod,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.get('lblPayUsing'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13,
                                color: AppColors.lblBlue,
                              ),
                            ),
                            if (!isFree)
                              const Icon(
                                Icons.arrow_drop_up,
                                size: 20,
                                color: AppColors.lblBlue,
                              ),
                          ],
                        ),
                        Text(
                          isFree ? s.get('lblWallet') : paymentMethodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.lblBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              flex: 6,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: onPayPressed,
                  borderRadius: BorderRadius.circular(8),
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: isFree
                        ? Center(
                            child: Text(
                              s.get('lblBookNow').toUpperCase(),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '$currency ${DateTimeUtils.formatAmount(finalPayable)}',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  s.get('lblPayNow').toUpperCase(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Payment method bottom sheet matching `layout_payment_bottom_sheet.xml`.
Future<void> showEvmPaymentBottomSheet(
  BuildContext context, {
  required bool showSantim,
  required int selectedMethod,
  required ValueChanged<int> onSelect,
}) async {
  final s = AppStrings.of(context);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.get('lblSelectPaymentMethod'),
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.lblBlue,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.lblBlue),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
          const Divider(),
          if (showSantim)
            InkWell(
              onTap: () {
                onSelect(1);
                Navigator.of(ctx).pop();
              },
              child: EvmCard(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                borderColor:
                    selectedMethod == 1 ? AppColors.darkBlue : AppColors.cardStroke,
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/santim_pay_icon.png',
                      width: 32,
                      height: 32,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.payment, color: AppColors.darkBlue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.get('lblSantimPay'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lblBlue,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.greyDark),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Authenticated network image widget (mirrors `AndroidNetworking.get` + Basic/Bearer headers).
class AuthNetworkImage extends StatefulWidget {
  static String buildCacheKey(String endpoint, Map<String, dynamic>? queryParams) {
    final prefs = AppPreferences.instance;
    final userScope = '${prefs.id}:${prefs.token.hashCode}';
    final query = queryParams?.entries.map((e) => '${e.key}=${e.value}').join('&') ?? '';
    return '$userScope:$endpoint?$query';
  }

  static Future<File> _diskCacheFile(String key) async {
    final dir = await getApplicationSupportDirectory();
    final cacheDir = Directory('${dir.path}/img_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final hash = sha256.convert(utf8.encode(key)).toString();
    return File('${cacheDir.path}/$hash.bin');
  }

  static Future<void> _writeDiskCache(String key, Uint8List bytes) async {
    try {
      final f = await _diskCacheFile(key);
      await f.writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  static Future<Uint8List?> _readDiskCache(String key) async {
    try {
      final f = await _diskCacheFile(key);
      if (await f.exists()) {
        final bytes = await f.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearCache() async {
    _AuthNetworkImageState._memoryCache.clear();
    _AuthNetworkImageState._inFlight.clear();
    _AuthNetworkImageState._cacheVersion.value++;
    try {
      final dir = await getApplicationSupportDirectory();
      final cacheDir = Directory('${dir.path}/img_cache');
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  static void seedCache(
    String endpoint,
    Map<String, dynamic>? queryParams,
    Uint8List bytes,
  ) {
    final key = buildCacheKey(endpoint, queryParams);
    _AuthNetworkImageState._memoryCache[key] = bytes;
    _AuthNetworkImageState._cacheVersion.value++;
    _writeDiskCache(key, bytes);
  }

  /// Pre-warms a cached image (e.g. ProfilePic) from disk or network so it
  /// renders immediately with zero delay across Dashboard, Drawer, and Profile.
  static Future<void> warmCache(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    String requestType = 'Patient',
  }) async {
    final key = buildCacheKey(endpoint, queryParams);
    if (_AuthNetworkImageState._memoryCache.containsKey(key)) return;
    final disk = await _readDiskCache(key);
    if (disk != null) {
      _AuthNetworkImageState._memoryCache[key] = disk;
      _AuthNetworkImageState._cacheVersion.value++;
      return;
    }
    await _AuthNetworkImageState._fetchDeduplicated(
      key: key,
      endpoint: endpoint,
      queryParams: queryParams,
      requestType: requestType,
    );
  }

  /// Revalidates a cached image from the network without clearing the
  /// currently displayed bytes, so updates from other devices appear smoothly.
  static Future<void> refreshCache(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    String requestType = 'Patient',
    bool force = false,
  }) async {
    final key = buildCacheKey(endpoint, queryParams);
    final now = DateTime.now();
    final last = _AuthNetworkImageState._lastRefreshAt[key];
    if (!force && last != null && now.difference(last) < const Duration(seconds: 20)) {
      return;
    }
    _AuthNetworkImageState._lastRefreshAt[key] = now;
    if (!_AuthNetworkImageState._memoryCache.containsKey(key)) {
      final disk = await _readDiskCache(key);
      if (disk != null) {
        _AuthNetworkImageState._memoryCache[key] = disk;
        _AuthNetworkImageState._cacheVersion.value++;
      }
    }
    await _AuthNetworkImageState._fetchDeduplicated(
      key: key,
      endpoint: endpoint,
      queryParams: queryParams,
      requestType: requestType,
    );
  }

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
  static final Map<String, Future<Uint8List?>> _inFlight = {};
  static final Map<String, DateTime> _lastRefreshAt = {};
  static final ValueNotifier<int> _cacheVersion = ValueNotifier<int>(0);
  Uint8List? _bytes;

  String get _cacheKey =>
      AuthNetworkImage.buildCacheKey(widget.endpoint, widget.queryParams);

  static bool _bytesEqual(Uint8List? a, Uint8List b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Future<Uint8List?> _fetchDeduplicated({
    required String key,
    required String endpoint,
    Map<String, dynamic>? queryParams,
    required String requestType,
  }) {
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = () async {
      try {
        final data = await ApiClient.instance.getImageBytes(
          endpoint,
          queryParams: queryParams,
          requestType: requestType,
        );
        if (data != null && !_bytesEqual(_memoryCache[key], data)) {
          _memoryCache[key] = data;
          _cacheVersion.value++;
          await AuthNetworkImage._writeDiskCache(key, data);
        }
        return data;
      } finally {
        _inFlight.remove(key);
      }
    }();

    _inFlight[key] = future;
    return future;
  }

  @override
  void initState() {
    super.initState();
    _cacheVersion.addListener(_onCacheChanged);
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
  void dispose() {
    _cacheVersion.removeListener(_onCacheChanged);
    super.dispose();
  }

  void _onCacheChanged() {
    if (!mounted || widget.initialBytes != null || widget.endpoint.isEmpty) return;
    final cached = _memoryCache[_cacheKey];
    if (cached != null) {
      if (!identical(_bytes, cached)) {
        setState(() => _bytes = cached);
      }
    } else if (_bytes != null) {
      setState(() => _bytes = null);
      _load();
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
    final keyAtRequest = _cacheKey;
    // 1. Check fast local disk cache first for instant display
    final diskBytes = await AuthNetworkImage._readDiskCache(keyAtRequest);
    if (diskBytes != null) {
      _memoryCache[keyAtRequest] = diskBytes;
      if (mounted && keyAtRequest == _cacheKey) {
        setState(() => _bytes = diskBytes);
      }
      return;
    }

    // 2. Fetch from network (deduplicated across all widgets)
    final data = await _fetchDeduplicated(
      key: keyAtRequest,
      endpoint: widget.endpoint,
      queryParams: widget.queryParams,
      requestType: widget.requestType,
    );
    if (data != null && mounted && keyAtRequest == _cacheKey) {
      setState(() => _bytes = data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeW = (widget.width != null && widget.width!.isFinite && widget.width! > 0)
        ? (widget.width! * dpr).round()
        : null;
    final img = _bytes != null
        ? Image.memory(
            _bytes!,
            width: widget.width,
            height: widget.height,
            cacheWidth: decodeW,
            fit: widget.fit,
            gaplessPlayback: true,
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
  final formattedMessage =
      message.replaceAll(RegExp(r'\bfaq\b', caseSensitive: false), 'FAQ');
  final mq = MediaQuery.of(context);
  final hMargin = mq.size.width < 360 ? 12.0 : 16.0;
  final bottomMargin = (mq.padding.bottom > 0 ? mq.padding.bottom : 8.0) + 8.0;
  final fontSize = mq.size.width < 360 ? 12.5 : 13.5;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: EdgeInsets.fromLTRB(hMargin, 0, hMargin, bottomMargin),
        duration: const Duration(seconds: 2),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.darkBlue, AppColors.lightBlue],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.blueLightStroke, width: 0.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33064E89),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: AppColors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  formattedMessage,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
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

/// Gradient-bordered appointment card header pill (red-to-blue border, light fill).
class EvmAppointmentTitlePill extends StatelessWidget {
  final String? title;
  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final double? fontSize;

  const EvmAppointmentTitlePill({
    super.key,
    this.title,
    this.child,
    this.padding,
    this.fontSize,
  }) : assert(title != null || child != null);

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final radius = isSmall ? 16.0 : 18.0;
    const borderWidth = 1.3;
    return Container(
      padding: const EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFC62828), Color(0xFF0077B6)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Container(
        padding: padding ??
            EdgeInsets.symmetric(
              horizontal: isSmall ? 12 : 16,
              vertical: isSmall ? 4.5 : 5.5,
            ),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F0F2),
          borderRadius: BorderRadius.circular(radius - borderWidth),
        ),
        child: child ??
            Text(
              title!,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: fontSize ?? (isSmall ? 12.5 : 13.5),
                fontWeight: FontWeight.bold,
                color: AppColors.lblBlue,
              ),
            ),
      ),
    );
  }
}

/// Wraps a scrollable list to trigger [onLoadMore] automatically when the user
/// scrolls near the bottom, replacing manual "Load More" buttons.
class EvmInfiniteScrollListener extends StatelessWidget {
  final bool hasMore;
  final bool isLoading;
  final VoidCallback onLoadMore;
  final Widget child;

  const EvmInfiniteScrollListener({
    super.key,
    required this.hasMore,
    required this.isLoading,
    required this.onLoadMore,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (!hasMore || isLoading) return false;
        if (notification.metrics.axis == Axis.vertical) {
          final maxExtent = notification.metrics.maxScrollExtent;
          if (maxExtent <= 0) {
            onLoadMore();
            return false;
          }
          final viewport = notification.metrics.viewportDimension;
          final lead = viewport * 1.8 > 900.0 ? viewport * 1.8 : 900.0;
          final earlyByLead = maxExtent > lead ? maxExtent - lead : 0.0;
          final earlyByRatio = maxExtent * 0.4;
          final threshold =
              earlyByLead < earlyByRatio ? earlyByLead : earlyByRatio;
          if (notification.metrics.pixels >= threshold) {
            onLoadMore();
          }
        }
        return false;
      },
      child: child,
    );
  }
}

/// Responsive bottom shimmer placeholder shown while the next page loads.
class EvmLoadMoreShimmer extends StatelessWidget {
  final int count;

  const EvmLoadMoreShimmer({super.key, this.count = 1});

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isSmall ? 4 : 6),
      child: EvmShimmerList(
        count: count,
        height: isSmall ? 76 : 88,
      ),
    );
  }
}
