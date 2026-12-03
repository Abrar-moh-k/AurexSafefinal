import 'package:flutter/material.dart';

class AccessibleActionButton extends StatelessWidget {
  const AccessibleActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
    this.tooltip,
    this.outlined = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String? tooltip;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    // تحديد نمط النص ليدعم خط Cairo بوضوح وأناقة
    const textStyle = TextStyle(
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w600,
    );

    final child = outlined
        ? OutlinedButton.icon(
            onPressed: isLoading ? null : onPressed,
            icon: _icon,
            label: Text(label, style: textStyle),
          )
        : FilledButton.icon(
            onPressed: isLoading ? null : onPressed,
            icon: _icon,
            label: Text(label, style: textStyle),
          );

    return Tooltip(
      message: tooltip ?? label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: child,
      ),
    );
  }

  Widget get _icon => isLoading
      ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Icon(icon);
}
