import 'package:flutter/material.dart';
import '../localization/app_localizations.dart';
import '../theme/almanac_tokens.dart';
import 'adaptive.dart';
import 'almanac_buttons.dart';
import 'almanac_card.dart';

/// Адаптивная оболочка для публичных страниц (/book, /plan, сессия).
class PublicPageScaffold extends StatelessWidget {
  const PublicPageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions,
  });

  final String title;
  final Widget child;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canPop = Navigator.of(context).canPop();
    final trailing = actions ?? const <Widget>[];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AlmanacDecor.scaffoldGradient(scheme),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AlmanacSpacing.xs,
                ),
                child: AlmanacCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlmanacSpacing.xs,
                    vertical: AlmanacSpacing.xxs + 2,
                  ),
                  child: SizedBox(
                    height: AlmanacSizes.topBarHeight - 8,
                    child: Row(
                      children: [
                        if (canPop)
                          AlmanacIconButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            variant: AlmanacIconButtonVariant.surface,
                            onPressed: () => Navigator.of(context).maybePop(),
                          )
                        else
                          const SizedBox(width: AlmanacSizes.navButtonSize),
                        AlmanacGap.xxs,
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        AlmanacGap.xxs,
                        if (trailing.isNotEmpty)
                          ...trailing
                        else
                          const SizedBox(width: AlmanacSizes.navButtonSize),
                      ],
                    ),
                  ),
                ),
              ),
              AlmanacGap.sm,
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AlmanacSizes.maxContentWidth,
                        ),
                        child: Padding(
                          padding: context.isMobileWidth
                              ? const EdgeInsets.symmetric(
                                  horizontal: AlmanacSpacing.sm,
                                  vertical: AlmanacSpacing.sm,
                                )
                              : context.screenPadding(constraints.maxWidth),
                          child: child,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Пустое состояние для публичных страниц.
class PublicPageEmptyState extends StatelessWidget {
  const PublicPageEmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PublicPageScaffold(
      title: l10n.appName,
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: context.almanacColors.muted),
        ),
      ),
    );
  }
}
