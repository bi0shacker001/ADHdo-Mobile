import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart' show TaskById;
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/core/time/clock_tick_provider.dart';
import 'package:vikunja_mobile/features/overview/application/task_plan_provider.dart';
import 'package:vikunja_mobile/features/sync/application/offline_state.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';
import 'package:vikunja_mobile/features/tasks/presentation/open/task_opener.dart';

/// The focused plan above the Overview's tasks: the tasks the server
/// selected for today, in its order. Nothing at all (the regular Overview)
/// without an explicit ADHdo Home profile on a server that offers the plan,
/// apart from one optional link to the task support settings where the
/// server can also save them, as the web's Home offers. Closed until the
/// user opens it, so no plan is read before then; the regular task sections
/// stay below either way.
class TaskPlanEntry extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<TaskPlanEntry> createState() => _TaskPlanEntryState();
}

class _TaskPlanEntryState extends ConsumerState<TaskPlanEntry> {
  String? _openedFor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accountId = ref.watch(activeAccountIdProvider);
    if (accountId == null) return const SizedBox.shrink();
    if (!ref.watch(taskPlanGateProvider)) {
      return ref.watch(taskSupportOfferProvider)
          ? _offer(context)
          : const SizedBox.shrink();
    }
    // The entry starts closed for each account, including after a switch.
    if (_openedFor != accountId) {
      return _card(context, expanded: false, children: const []);
    }
    if (ref.watch(offlineProvider) != null) {
      return _card(
        context,
        expanded: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(l10n.taskPlanOffline),
          ),
        ],
      );
    }
    final plan = ref.watch(taskPlanProvider).unwrapPrevious();
    return switch (plan) {
      AsyncData(value: null) => const SizedBox.shrink(),
      AsyncData(:final value?) when value.accountId == accountId => _card(
        context,
        expanded: true,
        children: [_content(context, value), _settingsLink(context)],
      ),
      AsyncError(:final error) => _card(
        context,
        expanded: true,
        children: [_failure(context, error)],
      ),
      _ => _card(
        context,
        expanded: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: LinearProgressIndicator(
              semanticsLabel: l10n.taskPlanLoading,
            ),
          ),
        ],
      ),
    };
  }

  Widget _card(
    BuildContext context, {
    required bool expanded,
    required List<Widget> children,
  }) {
    final l10n = context.l10n;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            expanded: expanded,
            child: ListTile(
              leading: const ExcludeSemantics(
                child: Icon(Icons.center_focus_strong),
              ),
              title: Semantics(
                header: true,
                headingLevel: 2,
                child: Text(l10n.taskPlanTitle),
              ),
              subtitle: Text(l10n.taskPlanSubtitle),
              trailing: ExcludeSemantics(
                child: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              ),
              onTap: () => setState(() {
                _openedFor = expanded
                    ? null
                    : ref.read(activeAccountIdProvider);
              }),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  /// The optional entry before a profile exists. It only opens the account
  /// settings, where the profile is edited and saved explicitly; visiting
  /// them saves nothing.
  Widget _offer(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: ListTile(
        leading: const ExcludeSemantics(child: Icon(Icons.tune)),
        title: Text(l10n.taskSupportOfferTitle),
        subtitle: Text(l10n.taskSupportOfferSubtitle),
        onTap: () => _openSettings(context),
      ),
    );
  }

  Widget _settingsLink(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () => _openSettings(context),
        child: Text(context.l10n.taskPlanSettings),
      ),
    ),
  );

  void _openSettings(BuildContext context) =>
      unawaited(GoRouter.of(context).push(AppRoutes.accountSettings));

  Widget _failure(BuildContext context, Object error) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error is NetworkFailure
                ? l10n.taskPlanOffline
                : l10n.taskPlanFailed,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => ref.invalidate(taskPlanProvider),
            child: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, TaskPlanView view) {
    final l10n = context.l10n;
    switch (view) {
      case TaskPlanTimeZoneUnavailable():
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(l10n.taskPlanTimeZoneUnavailable),
        );
      case TaskPlanReady():
        break;
    }
    final ready = view;
    final plan = ready.plan;
    if (ready.dayComplete) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 3,
              child: Text(
                l10n.taskPlanDayComplete,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(l10n.taskPlanDayCompleteBody(plan.doneToday, ready.budget)),
          ],
        ),
      );
    }
    if (plan.selected.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text(l10n.taskPlanEmpty),
      );
    }
    final next = ready.profile.presentation == TaskSupportPresentation.next;
    final shown = plan.presented(ready.profile, ready.budget);
    final showEffort = ready.profile.showEffort;
    final formatter = MomentFormatter.watch(context, ref);
    final now = ref.watch(clockTickProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in shown.indexed)
          _ItemTile(
            item: item,
            heading: next ? l10n.taskPlanNext : null,
            number: next ? null : index + 1,
            showEffort: showEffort,
            details: _details(context, item, formatter, now),
            onOpen: () {
              if (ref.read(activeAccountIdProvider) != ready.accountId) return;
              unawaited(
                ref
                    .read(taskOpenerProvider)
                    .openInActiveAccount(TaskById(item.id)),
              );
            },
          ),
      ],
    );
  }
}

/// What the web's Home shows beside each planned task, whatever the
/// profile: the user's share of a shared task and its real deadline, stated
/// as a fact, plus when the server recommends it if that is after the
/// deadline. The profile never hides or moves these.
List<String> _details(
  BuildContext context,
  TaskPlanItem item,
  MomentFormatter formatter,
  DateTime now,
) {
  final l10n = context.l10n;
  final deadline = item.deadline;
  return [
    if (item.sharedToday) l10n.taskPlanYourShare,
    if (deadline != null && deadline.isBefore(now))
      l10n.taskPlanWasDue(formatter.absolute(deadline))
    else if (deadline != null)
      l10n.taskPlanDeadline(formatter.absolute(deadline)),
    if (deadline != null && item.recommendedAt.isAfter(deadline))
      l10n.taskPlanRecommendedFrom(formatter.absolute(item.recommendedAt)),
  ];
}

class _ItemTile extends StatelessWidget {
  const new({
    required this.item,
    required this.heading,
    required this.number,
    required this.showEffort,
    required this.details,
    required this.onOpen,
  });

  final TaskPlanItem item;
  final String? heading;
  final int? number;
  final bool showEffort;
  final List<String> details;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final parts = [
      ?heading,
      if (showEffort) l10n.taskPlanEffort(item.effort),
      ...details,
    ];
    return ListTile(
      leading: number == null
          ? null
          : ExcludeSemantics(
              child: Text('$number.', style: theme.textTheme.titleMedium),
            ),
      title: Text(item.title),
      subtitle: parts.isEmpty ? null : Text(parts.join(' · ')),
      onTap: onOpen,
    );
  }
}
