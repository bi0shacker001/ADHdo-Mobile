import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/filters/filter_zone.dart';
import 'package:vikunja_mobile/core/platform/device_time_zone.dart';
import 'package:vikunja_mobile/features/account_settings/presentation/account_settings_page.dart';
import 'package:vikunja_mobile/features/overview/application/task_plan_provider.dart';
import 'package:vikunja_mobile/features/overview/presentation/task_plan_entry.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../../helpers/sync_fakes.dart';

TaskPlanItem _item(
  int id,
  String title, {
  int effort = 2,
  DateTime? deadline,
  DateTime? recommendedAt,
  bool sharedToday = false,
}) => TaskPlanItem(
  id: id,
  projectId: 1,
  title: title,
  effort: effort,
  recommendedAt: recommendedAt ?? DateTime.utc(2026),
  skipUntil: DateTime.utc(2026),
  claimable: true,
  sharedToday: sharedToday,
  deadline: deadline,
);

final class _Port implements TaskPlanPort {
  new(this.answer);

  Future<TaskPlan> Function() answer;
  int calls = 0;

  @override
  Future<TaskPlan> read({required int budget, required String timezone}) {
    calls++;
    return answer();
  }
}

TaskPlan _plan({List<TaskPlanItem>? selected, int done = 0}) => TaskPlan(
  selected:
      selected ?? [_item(2, 'Call mum'), _item(3, 'Write report', effort: 5)],
  conflicts: const [],
  unfit: [_item(4, 'Hidden unfit')],
  used: 2,
  doneToday: done,
);

void main() {
  final now = DateTime(2026, 10, 10, 12);
  late SyncFakes data;

  setUpAll(ensureTimeZones);

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [sampleProject(id: 1, title: 'Work')];
    data.tasks.all = [
      sampleTask(id: 1, title: 'Pay the bill'),
      sampleTask(id: 2, title: 'Call mum'),
      sampleTask(id: 3, title: 'Write report'),
    ];
  });

  Future<void> pump(
    WidgetTester tester, {
    required _Port port,
    ServerConnection? connection,
    TaskSupportProfile? profile = TaskSupportProfile.defaults,
    Future<tz.Location?> Function()? zone,
    Size size = const Size(360, 1800),
  }) async {
    usePhoneSurface(tester, logicalSize: size);
    data.shared.settings = UserSettings(taskSupport: profile);
    await pumpSignedInApp(
      tester,
      sync: data,
      now: now,
      connection: connection ?? taskPlanServer(),
      overrides: [
        taskPlanPortProvider.overrideWith((ref, accountId) => port),
        deviceTimeZoneReaderProvider.overrideWithValue(
          zone ?? () async => tz.getLocation('Europe/Berlin'),
        ),
      ],
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text(en.taskPlanTitle));
    await tester.pumpAndSettle();
  }

  group('the regular Overview stays alone', () {
    testWidgets('without a configured profile', (tester) async {
      final port = _Port(() async => _plan());
      await pump(tester, port: port, profile: null);

      expect(find.byType(TaskPlanEntry), findsOneWidget);
      expect(find.text(en.taskPlanTitle), findsNothing);
      expect(find.byType(TaskRow), findsWidgets);
      expect(port.calls, 0);
    });

    testWidgets('apart from one optional task support link, which only '
        'opens the account settings', (tester) async {
      final port = _Port(() async => _plan());
      await pump(tester, port: port, profile: null);

      final offer = find.text(en.taskSupportOfferTitle);
      expect(offer, findsOneWidget);
      await tester.ensureVisible(offer);
      await tester.pumpAndSettle();
      await tester.tap(offer);
      await tester.pumpAndSettle();

      expect(find.byType(AccountSettingsPage), findsOneWidget);
      expect(data.shared.settings.taskSupport, isNull);
      expect(port.calls, 0);
    });

    for (final (name, connection) in [
      ('no plan version', taskPlanServer(planVersion: null)),
      ('plan version 2', taskPlanServer(planVersion: 2)),
      ('no /api/v2', taskPlanServer(apiVersions: const {ApiVersion.v1})),
    ]) {
      testWidgets('on a server with $name', (tester) async {
        final port = _Port(() async => _plan());
        await pump(tester, port: port, connection: connection);

        expect(find.text(en.taskPlanTitle), findsNothing);
        expect(find.byType(TaskRow), findsWidgets);
        expect(port.calls, 0);
      });

      testWidgets('and no task support link on a server with $name', (
        tester,
      ) async {
        await pump(
          tester,
          port: _Port(() async => _plan()),
          connection: connection,
          profile: null,
        );

        expect(find.text(en.taskSupportOfferTitle), findsNothing);
      });
    }
  });

  testWidgets('a configured profile gets no offer, and the open plan links '
      'to its settings', (tester) async {
    await pump(tester, port: _Port(() async => _plan()));
    expect(find.text(en.taskSupportOfferTitle), findsNothing);
    await open(tester);

    final link = find.text(en.taskPlanSettings);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(AccountSettingsPage), findsOneWidget);
  });

  group('the deadline and share stay visible whatever the profile', () {
    Finder inPlan(String text) => find.descendant(
      of: find.byType(TaskPlanEntry),
      matching: find.textContaining(text),
    );

    testWidgets('next: a shared task with a deadline still ahead', (
      tester,
    ) async {
      await pump(
        tester,
        port: _Port(
          () async => _plan(
            selected: [
              _item(
                2,
                'Call mum',
                deadline: DateTime.utc(2026, 10, 20, 17),
                sharedToday: true,
              ),
            ],
          ),
        ),
      );
      await open(tester);

      expect(
        inPlan(
          '${en.taskPlanNext} · ${en.taskPlanEffort(2)} · '
          '${en.taskPlanYourShare} · ${en.taskPlanDeadline('')}',
        ),
        findsOneWidget,
      );
      expect(inPlan(en.taskPlanWasDue('')), findsNothing);
    });

    testWidgets('checklist without effort: a passed deadline is stated as '
        'a fact, with a recommendation after it', (tester) async {
      await pump(
        tester,
        port: _Port(
          () async => _plan(
            selected: [
              _item(
                2,
                'Call mum',
                deadline: DateTime.utc(2026, 10, 1, 17),
                recommendedAt: DateTime.utc(2026, 10, 2, 9),
              ),
              _item(3, 'Write report'),
            ],
          ),
        ),
        profile: const TaskSupportProfile(
          presentation: TaskSupportPresentation.checklist,
          showEffort: false,
        ),
      );
      await open(tester);

      expect(inPlan(en.taskPlanWasDue('')), findsOneWidget);
      expect(inPlan(en.taskPlanRecommendedFrom('')), findsOneWidget);
      expect(inPlan(en.taskPlanDeadline('')), findsNothing);
      expect(inPlan(en.taskPlanYourShare), findsNothing);
      expect(inPlan(en.taskPlanEffort(2)), findsNothing);
      // The task without deadline or share has no detail line at all.
      final tiles = tester
          .widgetList<ListTile>(
            find.descendant(
              of: find.byType(TaskPlanEntry),
              matching: find.byType(ListTile),
            ),
          )
          .toList();
      expect(tiles.last.subtitle, isNull);
    });
  });

  testWidgets('is closed and reads nothing until opened; the entry is a '
      'header whose expanded state is announced', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      final port = _Port(() async => _plan());
      await pump(tester, port: port);

      expect(find.text(en.taskPlanTitle), findsOneWidget);
      expect(port.calls, 0);
      expect(find.semantics.byLabel(RegExp(en.taskPlanTitle)), findsWidgets);
      expect(find.semantics.byAction(SemanticsAction.tap), findsWidgets);
      final header = find.descendant(
        of: find.byType(TaskPlanEntry),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.expanded != null,
        ),
      );
      expect(
        tester.getSemantics(header),
        matchesSemantics(
          label: '${en.taskPlanTitle}\n${en.taskPlanSubtitle}',
          textDirection: TextDirection.ltr,
          hasTapAction: true,
          hasFocusAction: true,
          isButton: true,
          isHeader: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          hasExpandedState: true,
        ),
      );

      await open(tester);

      expect(port.calls, 1);
      expect(
        tester.getSemantics(header),
        matchesSemantics(
          label: '${en.taskPlanTitle}\n${en.taskPlanSubtitle}',
          textDirection: TextDirection.ltr,
          hasTapAction: true,
          hasFocusAction: true,
          isButton: true,
          isHeader: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          hasExpandedState: true,
          isExpanded: true,
        ),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('next shows the first selected task only, with effort', (
    tester,
  ) async {
    await pump(tester, port: _Port(() async => _plan()));
    await open(tester);

    expect(find.text('Call mum'), findsWidgets);
    expect(
      find.text('${en.taskPlanNext} · ${en.taskPlanEffort(2)}'),
      findsOneWidget,
    );
    expect(find.text('Hidden unfit'), findsNothing);
    // The regular tasks stay below the plan.
    expect(find.byType(TaskRow), findsWidgets);
  });

  testWidgets('checklist shows every selected task in the server order, and '
      'no effort when the profile hides it', (tester) async {
    await pump(
      tester,
      port: _Port(() async => _plan()),
      profile: const TaskSupportProfile(
        presentation: TaskSupportPresentation.checklist,
        showEffort: false,
      ),
    );
    await open(tester);

    final tiles = tester
        .widgetList<ListTile>(
          find.descendant(
            of: find.byType(TaskPlanEntry),
            matching: find.byType(ListTile),
          ),
        )
        .toList();
    expect(
      [for (final tile in tiles.skip(1)) (tile.title! as Text).data],
      ['Call mum', 'Write report'],
    );
    expect(find.textContaining(en.taskPlanEffort(2)), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TaskPlanEntry),
        matching: find.byType(Checkbox),
      ),
      findsNothing,
    );
    expect(find.byType(TaskRow), findsWidgets);
  });

  testWidgets(
    'the focus plan can be opened on a normal phone at 200% text size',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final handle = tester.ensureSemantics();
      try {
        await pump(
          tester,
          port: _Port(() async => _plan()),
          size: const Size(360, 800),
        );
        final header = find.text(en.taskPlanTitle);
        final scroll = find.byType(CustomScrollView).first;
        for (var i = 0; i < 8 && header.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(scroll, const Offset(0, -250));
          await tester.pumpAndSettle();
        }
        expect(header.hitTestable(), findsOneWidget);
        await open(tester);
        final row = find.descendant(
          of: find.byType(TaskPlanEntry),
          matching: find.text('Call mum'),
        );
        for (var i = 0; i < 8 && row.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(scroll, const Offset(0, -200));
          await tester.pumpAndSettle();
        }
        expect(row.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('a selected title opens the existing task details by id', (
    tester,
  ) async {
    await pump(tester, port: _Port(() async => _plan()));
    await open(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(TaskPlanEntry),
        matching: find.text('Call mum'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TaskDetailSheet), findsOneWidget);
  });

  testWidgets('says the day is complete only when something was done and '
      'the budget is reached', (tester) async {
    await pump(tester, port: _Port(() async => _plan(done: 3)));
    await open(tester);

    expect(find.text(en.taskPlanDayComplete), findsOneWidget);
    expect(find.text(en.taskPlanDayCompleteBody(3, 3)), findsOneWidget);
  });

  testWidgets('an empty selection is said, not hidden', (tester) async {
    await pump(tester, port: _Port(() async => _plan(selected: [])));
    await open(tester);

    expect(find.text(en.taskPlanEmpty), findsOneWidget);
  });

  testWidgets('an unknown device zone is said and nothing is requested', (
    tester,
  ) async {
    final port = _Port(() async => _plan());
    await pump(tester, port: port, zone: () async => null);
    await open(tester);

    expect(find.text(en.taskPlanTimeZoneUnavailable), findsOneWidget);
    expect(port.calls, 0);
  });

  testWidgets('offline says so, shows no earlier plan and retries', (
    tester,
  ) async {
    final port = _Port(() async => _plan());
    await pump(tester, port: port);
    await open(tester);
    final plannedTask = find.descendant(
      of: find.byType(TaskPlanEntry),
      matching: find.text('Call mum'),
    );
    expect(plannedTask, findsOneWidget);
    port.answer = () async =>
        throw const NetworkFailure(NetworkProblem.unreachable);
    containerOf(tester).invalidate(taskPlanProvider);
    await tester.pumpAndSettle();

    expect(find.text(en.taskPlanOffline), findsOneWidget);
    expect(plannedTask, findsNothing);

    port.answer = () async => _plan();
    await tester.tap(find.text(en.retry));
    await tester.pumpAndSettle();

    expect(find.text(en.taskPlanOffline), findsNothing);
    expect(plannedTask, findsOneWidget);
  });

  testWidgets('a malformed answer is a failure, not an empty plan', (
    tester,
  ) async {
    final port = _Port(() async => throw const UnexpectedResponse(200));
    await pump(tester, port: port);
    await open(tester);

    expect(find.text(en.taskPlanFailed), findsOneWidget);
    expect(find.text(en.taskPlanEmpty), findsNothing);
  });

  testWidgets('shows loading while the plan is read', (tester) async {
    final completer = Completer<TaskPlan>();
    await pump(tester, port: _Port(() => completer.future));
    await tester.tap(find.text(en.taskPlanTitle));
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsWidgets);

    completer.complete(_plan());
    await tester.pumpAndSettle();
    expect(find.text('Call mum'), findsWidgets);
  });
}
