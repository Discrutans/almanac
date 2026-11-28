import 'package:flutter/material.dart';
import '../theme/almanac_tokens.dart';

/// Строка действия в хабе, меню даты и контекстных панелях.
class AlmanacActionTile extends StatelessWidget {
  const AlmanacActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.onSurface;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.xxs),
      shape: const RoundedRectangleBorder(
        borderRadius: AlmanacRadius.control,
      ),
      leading: Icon(icon, color: destructive ? scheme.error : scheme.primary),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.almanacColors.muted,
              ),
            ),
      onTap: onTap,
    );
  }
}
