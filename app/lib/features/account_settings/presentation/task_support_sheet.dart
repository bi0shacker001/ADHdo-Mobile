import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/layout/readable_sheet.dart';
import 'package:vikunja_mobile/app/widgets/sheet_title.dart';
import 'package:vikunja_mobile/features/account_settings/presentation/account_settings_rows.dart';
import 'package:vikunja_mobile/features/common/presentation/settings_section.dart';

/// The one row that opens the ADHdo Home profile editor, disabled while
/// [onTap] is null.
Widget taskSupportSection({
  required AppLocalizations l10n,
  required TaskSupportProfile? profile,
  required VoidCallback? onTap,
  String? error,
}) => SettingsSection(
  title: l10n.taskSupportSection,
  children: [
    SettingChoiceTile(
      leading: const Icon(Icons.home_outlined),
      title: l10n.taskSupportRowTitle,
      value: profile == null ? l10n.taskSupportRowOff : l10n.taskSupportRowOn,
      error: error,
      onTap: onTap,
    ),
  ],
);

/// The edit the user saved or removed, or null when the sheet was
/// cancelled or dismissed; nothing is written then. [profile] is the
/// baseline of the edit.
Future<TaskSupportEdit?> showTaskSupportSheet(
  BuildContext context, {
  required TaskSupportProfile? profile,
}) {
  switch (Theme.of(context).platform) {
    case TargetPlatform.iOS || TargetPlatform.macOS:
      return showReadableCupertinoSheet<TaskSupportEdit>(
        context: context,
        showDragHandle: true,
        scrollableBuilder: (context, scrollController) => Material(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            top: false,
            child: _TaskSupportForm(
              baseline: profile,
              scrollController: scrollController,
            ),
          ),
        ),
      );
    case _:
      return showModalBottomSheet<TaskSupportEdit>(
        context: context,
        barrierLabel: sheetBarrierLabel(context),
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => _TaskSupportForm(baseline: profile),
      );
  }
}

class _TaskSupportForm extends StatefulWidget {
  const new({required this.baseline, this.scrollController});

  final TaskSupportProfile? baseline;
  final ScrollController? scrollController;

  @override
  State<_TaskSupportForm> createState() => _TaskSupportFormState();
}

class _TaskSupportFormState extends State<_TaskSupportForm> {
  late TaskSupportProfile _draft =
      widget.baseline ?? TaskSupportProfile.defaults;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final baseline = widget.baseline;
    Widget choices<T extends Object>(
      String questionLabel,
      T value,
      List<(T, String)> options,
      ValueChanged<T> onChanged,
    ) => Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (option, label) in options)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 48),
            child: ChoiceChip(
              label: Text(label, semanticsLabel: '$questionLabel: $label'),
              selected: value == option,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              visualDensity: VisualDensity.standard,
              onSelected: (_) => onChanged(option),
            ),
          ),
      ],
    );
    Widget question(
      String label,
      TaskSupportAnswer value,
      ValueChanged<TaskSupportAnswer> onChanged,
    ) => _Question(
      label: label,
      child: choices(label, value, [
        (TaskSupportAnswer.unanswered, l10n.taskSupportAnswerUnanswered),
        (TaskSupportAnswer.easier, l10n.taskSupportAnswerEasier),
        (TaskSupportAnswer.harder, l10n.taskSupportAnswerHarder),
      ], onChanged),
    );

    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(l10n.taskSupportSection),
          const SizedBox(height: 8),
          Text(l10n.taskSupportSheetIntro, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            l10n.taskSupportPrivacy,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          question(
            l10n.taskSupportStarting,
            _draft.starting,
            (value) => setState(() {
              _draft = _draft.copyWith(starting: value);
            }),
          ),
          question(
            l10n.taskSupportOrganizing,
            _draft.organizing,
            (value) => setState(() {
              _draft = _draft.copyWith(organizing: value);
            }),
          ),
          question(
            l10n.taskSupportEstimating,
            _draft.estimating,
            (value) => setState(() {
              _draft = _draft.copyWith(estimating: value);
            }),
          ),
          _Question(
            label: l10n.taskSupportPresentation,
            child: choices(
              l10n.taskSupportPresentation,
              _draft.presentation,
              [
                (
                  TaskSupportPresentation.next,
                  l10n.taskSupportPresentationNext,
                ),
                (
                  TaskSupportPresentation.checklist,
                  l10n.taskSupportPresentationChecklist,
                ),
              ],
              (value) => setState(() {
                _draft = _draft.copyWith(presentation: value);
              }),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.taskSupportShowEffort),
            value: _draft.showEffort,
            onChanged: (value) => setState(() {
              _draft = _draft.copyWith(showEffort: value);
            }),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (baseline != null)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(TaskSupportEdit(baseline: baseline)),
                  child: Text(l10n.taskSupportClear),
                ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context)
                    .pop(TaskSupportEdit(baseline: baseline, draft: _draft)),
                child: Text(l10n.taskSupportSave),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(label, style: Theme.of(context).textTheme.titleSmall),
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    ),
  );
}
