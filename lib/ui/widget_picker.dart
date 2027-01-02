import 'package:flutter/material.dart';
import '../home_widget.dart';
import '../localization.dart';

/// The home-screen widget designs. Tapping one asks the launcher to add it.
class WidgetPicker extends StatelessWidget {
  const WidgetPicker({required this.onPick, super.key});
  final ValueChanged<HomeWidgetKind> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              tr(context, 'Choose a widget'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              context,
              'Widgets use your colors from Appearance. You can add more than one.',
            ),
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          for (final kind in HomeWidgetKind.values)
            Semantics(
              button: true,
              label:
                  '${tr(context, kind.label)}. ${tr(context, kind.description)}',
              excludeSemantics: true,
              onTap: () => onPick(kind),
              child: InkWell(
                key: ValueKey('widget-${kind.name}'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => onPick(kind),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(context, kind.label),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        tr(context, kind.description),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Image.asset(
                          'assets/widgets/${kind.name}.png',
                          // The pictures are twice the widgets' size.
                          scale: 2,
                          fit: BoxFit.scaleDown,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
