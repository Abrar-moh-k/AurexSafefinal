import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Responsive page shell.
///
/// Handles the things the brief calls out explicitly: safe areas (notches,
/// curved edges), keyboard insets (no button hiding under the keyboard),
/// max content width on tablets, and a scrollable body so no `RenderFlex`
/// overflow can be produced on 320px-wide devices or with the system font
/// scaled up.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const <Widget>[],
    this.bottomNavigationBar,
    this.leading,
    this.floatingActionButton,
    this.padded = true,
    this.refresh,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final Widget? bottomNavigationBar;
  final Widget? leading;
  final Widget? floatingActionButton;
  final bool padded;
  final Future<void> Function()? refresh;

  static const double maxContentWidth = 720;

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontal = width >= 600 ? AppTheme.s24 : AppTheme.s16;
        final body = padded
            ? Padding(
                padding: EdgeInsets.fromLTRB(
                    horizontal, AppTheme.s8, horizontal, AppTheme.s24),
                child: child,
              )
            : child;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxContentWidth),
            child: body,
          ),
        );
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        leading: leading,
        actions: actions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppPalette.border(context)),
        ),
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(
        top: false,
        child: refresh == null
            ? content
            : RefreshIndicator(
                onRefresh: refresh!,
                color: AppPalette.primary(context),
                child: content,
              ),
      ),
    );
  }
}

/// Scrollable form wrapper: keeps the primary button reachable above the
/// keyboard and lets long forms grow instead of overflowing.
class AppFormBody extends StatelessWidget {
  const AppFormBody({super.key, required this.children, this.footer});

  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final insets = MediaQuery.viewInsetsOf(context).bottom;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: insets > 0 ? insets + AppTheme.s16 : AppTheme.s24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: constraints.maxHeight - (insets > 0 ? insets : 0)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                if (footer != null) ...[
                  const SizedBox(height: AppTheme.s24),
                  footer!,
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Card used for grouped content (only when elements are logically related).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.s16),
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppPalette.surface(context),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: borderColor ?? AppPalette.border(context)),
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Section header with optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
      {super.key, required this.title, this.action, this.subtitle});

  final String title;
  final Widget? action;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.s12, top: AppTheme.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTheme.sectionTitle
                        .copyWith(color: AppPalette.textPrimary(context))),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!,
                      style: AppTheme.secondary
                          .copyWith(color: AppPalette.textMuted(context))),
                ],
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// Empty state used by every list screen.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppPalette.surfaceAlt(context),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppPalette.primary(context)),
            ),
            const SizedBox(height: AppTheme.s16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.cardTitle.copyWith(
                  color: AppPalette.textPrimary(context),
                  fontWeight: FontWeight.w700),
            ),
            if (message != null) ...[
              const SizedBox(height: AppTheme.s8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: AppTheme.secondary
                    .copyWith(color: AppPalette.textMuted(context)),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppTheme.s16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state with retry — used instead of leaking a raw exception.
class AppErrorState extends StatelessWidget {
  const AppErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 40, color: AppTheme.inkMuted),
            const SizedBox(height: AppTheme.s12),
            Text(
              message,
              textAlign: TextAlign.center,
              style:
                  AppTheme.body.copyWith(color: AppPalette.textMuted(context)),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppTheme.s16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small pill used for statuses and filters.
class StatusPill extends StatelessWidget {
  const StatusPill(
      {super.key, required this.label, required this.status, this.icon});

  final String label;
  final String status;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = AppPalette.statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppPalette.statusTint(context, status),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.caption
                  .copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent label-above-field wrapper (the brief forbids placeholder-only
/// labels, which are inaccessible and get lost once the field is filled).
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.child,
    this.helper,
    this.required = false,
  });

  final String label;
  final Widget child;
  final String? helper;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: AppTheme.caption.copyWith(
                  color: AppPalette.textPrimary(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            if (required)
              Text(' *',
                  style: AppTheme.caption.copyWith(
                      color: AppTheme.danger, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        child,
        if (helper != null) ...[
          const SizedBox(height: 4),
          Text(helper!,
              style: AppTheme.caption
                  .copyWith(color: AppPalette.textMuted(context))),
        ],
      ],
    );
  }
}
