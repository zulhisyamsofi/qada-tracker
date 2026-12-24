import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'controller.dart';
import 'localization.dart';
import 'model.dart';
import 'ui/app_theme.dart';
import 'ui/glass.dart';

String _date(BuildContext context, DateTime day) => DateFormat(
  'd MMMM y',
  Localizations.localeOf(context).languageCode,
).format(day);

/// Names the prayers owed from before tracking began.
String olderTitle(BuildContext context, DateTime startDate) =>
    tr(context, 'Before ${_date(context, startDate)}');

/// Contents of the Qada button that opens [OlderQadaPage].
class OlderQadaLabel extends StatelessWidget {
  const OlderQadaLabel({required this.entered, super.key});
  final bool entered;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          tr(context, entered ? 'Edit older qada' : 'Add older qada'),
        ),
      ),
      const Icon(Icons.chevron_right_rounded, size: 24),
    ],
  );
}

/// Enter or correct the prayers owed from before tracking began.
class OlderQadaPage extends ConsumerStatefulWidget {
  const OlderQadaPage({super.key});
  @override
  ConsumerState<OlderQadaPage> createState() => _OlderQadaPageState();
}

class _OlderQadaPageState extends ConsumerState<OlderQadaPage> {
  late final Journal journal = ref.read(journalProvider).requireValue;
  late final initial = {for (final p in Prayer.values) p: journal.olderLeft(p)};
  late final fields = {
    for (final p in Prayer.values)
      p: TextEditingController(text: initial[p] == 0 ? '' : '${initial[p]}'),
  };

  /// The last day before tracking began, which the dates cannot pass.
  late final lastDay = DateTime(
    journal.startDate.year,
    journal.startDate.month,
    journal.startDate.day - 1,
  );
  int? fromMonth, fromYear;
  late int toMonth = lastDay.month, toYear = lastDay.year;
  int exemptDays = 0;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  int entered(Prayer p) => int.tryParse(fields[p]!.text) ?? 0;

  Future<void> save() async {
    setState(() {
      saving = true;
      error = null;
    });
    // Only what was changed here, so a prayer made up meanwhile stays counted.
    final changed = {
      for (final p in Prayer.values)
        if (entered(p) != initial[p]) p: entered(p),
    };
    try {
      if (changed.isNotEmpty) {
        await ref
            .read(journalProvider.notifier)
            .change((j) => j.setOlderLeft(changed));
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mint = MintPalette.of(context);
    final total = Prayer.values.fold(0, (sum, p) => sum + entered(p));
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w800,
    );
    return GlassBackdrop(
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 4,
          toolbarHeight: 64,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(side: BorderSide.none),
            icon: const BackButtonIcon(),
          ),
          title: Text(
            tr(context, 'Older qada'),
            style: TextStyle(
              fontSize: mint == null ? 23 : 28,
              fontWeight: FontWeight.w800,
              letterSpacing: mint == null ? -.4 : -1,
            ),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    tr(
                      context,
                      'Prayers owed from before ${_date(context, journal.startDate)}, when you started. A rough number is fine.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _panel(
                  mint,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          tr(context, 'Not sure? Work it out from dates'),
                          style: heading,
                        ),
                      ),
                      _months(
                        'From',
                        fromMonth,
                        fromYear,
                        (month) => fromMonth = month,
                        (year) => fromYear = year,
                      ),
                      _months(
                        'To',
                        toMonth,
                        toYear,
                        (month) => toMonth = month,
                        (year) => toYear = year,
                      ),
                      _exempt(mint),
                      _fill(mint),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Semantics(
                    header: true,
                    child: Text(
                      tr(context, 'How many do you still owe?'),
                      style: heading,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final p in Prayer.values) _count(mint, p),
              ],
            ),
          ),
        ),
        // Stays above the keyboard while a number is typed.
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 652),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (error case final error?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            tr(context, error),
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      ),
                    FilledButton(
                      key: const ValueKey('save-older-qada'),
                      onPressed: saving ? null : save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 56),
                        textStyle: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                        shape: mint?.cards ?? false
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              )
                            : null,
                      ),
                      child: Text(
                        tr(
                          context,
                          total == 0
                              ? 'Save'
                              : 'Save ${formatCount(context, total)} prayers',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(MintPalette? mint, Widget child) => mint == null
      ? GlassCard(
          margin: EdgeInsets.zero,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        )
      : Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: mint.soft,
            borderRadius: BorderRadius.circular(24),
            border: MediaQuery.highContrastOf(context)
                ? Border.all(color: mint.line)
                : null,
          ),
          child: child,
        );

  bool get _large => MediaQuery.textScalerOf(context).scale(1) > 1.3;

  Widget _months(
    String label,
    int? month,
    int? year,
    ValueChanged<int> onMonth,
    ValueChanged<int> onYear,
  ) {
    final locale = Localizations.localeOf(context).languageCode;
    final months = _select('$label month', 'Month', month, {
      for (var m = 1; m <= 12; m++)
        m: DateFormat('MMMM', locale).format(DateTime(2026, m)),
    }, onMonth);
    final years = _select('$label year', 'Year', year, {
      for (var y = lastDay.year; y >= earliestJournalDay.year; y--) y: '$y',
    }, onYear);
    final name = Text(
      tr(context, label),
      style: Theme.of(context).textTheme.bodyLarge,
    );
    // Enlarged text needs the whole width for each control.
    if (_large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [name, months, years],
      );
    }
    return Row(
      spacing: 8,
      children: [
        SizedBox(width: 54, child: name),
        Expanded(flex: 8, child: months),
        Expanded(flex: 6, child: years),
      ],
    );
  }

  Widget _select(
    String label,
    String hint,
    int? value,
    Map<int, String> options,
    ValueChanged<int> onChanged,
  ) {
    final mint = MintPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: tr(context, label),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
        decoration: _control(mint),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            key: ValueKey('older-${label.toLowerCase().replaceAll(' ', '-')}'),
            value: value,
            hint: Text(tr(context, hint)),
            isExpanded: true,
            menuMaxHeight: 360,
            borderRadius: BorderRadius.circular(18),
            dropdownColor: mint?.soft ?? scheme.surfaceContainerHigh,
            icon: const Icon(Icons.expand_more_rounded, size: 22),
            style: Theme.of(context).textTheme.bodyLarge,
            items: [
              for (final MapEntry(:key, value: text) in options.entries)
                DropdownMenuItem(
                  value: key,
                  child: Text(text, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => onChanged(value));
            },
          ),
        ),
      ),
    );
  }

  BoxDecoration _control(MintPalette? mint) {
    final scheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      color: mint?.background ?? scheme.primaryContainer.withValues(alpha: .5),
      borderRadius: BorderRadius.circular(14),
      border: MediaQuery.highContrastOf(context)
          ? Border.all(color: scheme.outline)
          : null,
    );
  }

  Widget _exempt(MintPalette? mint) {
    Widget step(String label, IconData icon, int next) => IconButton(
      tooltip: tr(context, label),
      onPressed: next < 0 || next > 15
          ? null
          : () => setState(() => exemptDays = next),
      style: IconButton.styleFrom(
        fixedSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        side: BorderSide.none,
        backgroundColor: _control(mint).color,
        disabledBackgroundColor: _control(mint).color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: Icon(icon, size: 22),
    );
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, 'Exempt days a month'),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              Text(
                tr(context, 'Such as menstruation'),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontSize: 13.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        step('Fewer exempt days', Icons.remove_rounded, exemptDays - 1),
        SizedBox(
          width: 38,
          child: Text(
            '$exemptDays',
            key: const ValueKey('older-exempt-days'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        step('More exempt days', Icons.add_rounded, exemptDays + 1),
      ],
    );
  }

  Widget _fill(MintPalette? mint) {
    final month = fromMonth, year = fromYear;
    Map<Prayer, int>? counts;
    var label = 'Choose a From month and year';
    if (month != null && year != null) {
      final from = DateTime(year, month), to = DateTime(toYear, toMonth);
      if (from.isAfter(to) || !from.isBefore(journal.startDate)) {
        label = 'Choose an earlier From date';
      } else {
        final found = journal.countBefore(from, to, exemptDays);
        final sum = found.values.fold(0, (a, b) => a + b);
        if (sum == 0) {
          label = 'No unrecorded prayers in these months';
        } else {
          counts = found;
          label = found.values.toSet().length == 1
              ? 'Fill in ${formatCount(context, found.values.first)} for each prayer'
              : 'Fill in ${formatCount(context, sum)} prayers';
        }
      }
    }
    return OutlinedButton(
      key: const ValueKey('fill-older-qada'),
      onPressed: counts == null
          ? null
          : () => setState(() {
              for (final p in Prayer.values) {
                fields[p]!.text = '${counts![p]}';
              }
              FocusScope.of(context).unfocus();
            }),
      style: OutlinedButton.styleFrom(
        foregroundColor: mint?.ink,
        // Disabled text is an instruction here, so it stays readable.
        disabledForegroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(48, 50),
      ),
      child: Text(tr(context, label), textAlign: TextAlign.center),
    );
  }

  Widget _count(MintPalette? mint, Prayer p) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
    final row = Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: Text(
              p.label,
              style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: _large ? 160 : 128,
          child: Semantics(
            label: p.label,
            child: TextField(
              key: ValueKey('older-count-${p.name}'),
              controller: fields[p],
              keyboardType: TextInputType.number,
              textInputAction: p == Prayer.isyak
                  ? TextInputAction.done
                  : TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium?.copyWith(fontSize: 20),
              decoration: InputDecoration(
                hintText: '0',
                hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                isDense: true,
                fillColor: _control(mint).color,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                enabledBorder: border(scheme.onSurfaceVariant, 1.5),
                focusedBorder: border(scheme.primary, 2.5),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 5, 5),
      decoration: BoxDecoration(
        color: mint?.soft ?? scheme.surface.withValues(alpha: .75),
        borderRadius: BorderRadius.circular(18),
        border: mint == null || MediaQuery.highContrastOf(context)
            ? Border.all(color: scheme.outlineVariant)
            : null,
      ),
      child: row,
    );
  }
}
