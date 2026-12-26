import 'package:flutter/material.dart';

import 'motion.dart';
import 'tokens.dart';

/// The small capitals above a [GroupedCard].
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(32, 24, 32, 8),
  });

  final String title;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: padding,
        child: Text(
          title.toUpperCase(),
          semanticsLabel: title,
          style: theme.textTheme.labelMedium?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Rows that belong together, on one card, split by inset hairlines.
class GroupedCard extends StatelessWidget {
  const GroupedCard({
    super.key,
    required this.children,
    this.dividerIndent = Space.md,
  });

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(Radii.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) Divider(indent: dividerIndent),
            child,
          ],
        ],
      ),
    );
  }
}

/// A single choice on a grey track with a white thumb that slides to the
/// chosen segment.
class SlidingSegments<T extends Object> extends StatelessWidget {
  const SlidingSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final keys = segments.keys.toList();
    final index = keys.indexOf(selected);
    final radius = BorderRadius.circular(Radii.control - 2);
    return Container(
      height: 40,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (index >= 0)
            AnimatedAlign(
              duration: AppMotion.reduced(context)
                  ? Duration.zero
                  : AppMotion.duration,
              curve: AppMotion.curve,
              alignment: AlignmentDirectional(
                keys.length == 1 ? 0 : index / (keys.length - 1) * 2 - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / keys.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF636366) : Colors.white,
                    borderRadius: radius,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final key in keys)
                Expanded(
                  child: Semantics(
                    button: true,
                    inMutuallyExclusiveGroup: true,
                    selected: key == selected,
                    child: Pressable(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(key),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              segments[key]!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontSize: 13,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One tab of [AppTabBar].
class AppTab {
  const AppTab({required this.icon, required this.label, this.key});

  final IconData icon;
  final String label;
  final Key? key;
}

/// The bar with the main sections at the bottom of the screen.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  final List<AppTab> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.bar,
        border: Border(
          top: BorderSide(color: context.palette.separator, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final (i, tab) in tabs.indexed)
              Expanded(
                child: Semantics(
                  key: tab.key,
                  button: true,
                  selected: i == index,
                  label: tab.label,
                  excludeSemantics: true,
                  onTap: () => onChanged(i),
                  child: Pressable(
                    pressedScale: 0.92,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Icon(
                              tab.icon,
                              size: 26,
                              color: i == index
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            Text(
                              tab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: i == index
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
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
