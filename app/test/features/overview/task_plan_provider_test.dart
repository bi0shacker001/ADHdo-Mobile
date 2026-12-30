import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/filters/filter_zone.dart';
import 'package:vikunja_mobile/core/platform/device_time_zone.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/core/time/clock_provider.dart';
import 'package:vikunja_mobile/features/overview/application/task_plan_provider.dart';

TaskPlanItem _item(int id) => TaskPlanItem(
  id: id,
  projectId: 1,
  title: 'Task $id',
  effort: 1,
  recommendedAt: DateTime.utc(2026),
  skipUntil: DateTime.utc(2026),
  claimable: true,
  sharedToday: false,
);

TaskPlan _plan(int id, {int done = 0}) => TaskPlan(
  selected: [_item(id)],
  conflicts: const [],
  unfit: const [],
  used: 1,
  doneToday: done,
);

final class _Port implements TaskPlanPort {
  new(this.answer);

  final Future<TaskPlan> Function(int budget, String timezone) answer;
  final calls = <(int, String)>[];

  @override
  Future<TaskPlan> read({required int budget, required String timezone}) {
    calls.add((budget, timezone));
    return answer(budget, timezone);
  }
}

final class _ActiveId extends Notifier<String?> {
  @override
  String? build() => 'a';

  // This harness deliberately exposes a command for switching accounts.
  // ignore: use_setters_to_change_properties
  void set(String? id) => state = id;
}

final _activeId = NotifierProvider<_ActiveId, String?>(_ActiveId.new);

void main() {
  // Sunday 2026-03-08 23:30 UTC is already Monday 2026-03-09 in Berlin.
  final instant = DateTime.utc(2026, 3, 8, 23, 30);
  const profile = TaskSupportProfile(
    presentation: TaskSupportPresentation.checklist,
  );

  late tz.Location berlin;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    ensureTimeZones();
    berlin = tz.getLocation('Europe/Berlin');
  });

  ProviderContainer container({
    UserSettings? settings,
    bool gate = true,
    tz.Location? zone,
    Map<String, _Port>? ports,
  }) {
    final result = ProviderContainer(
      overrides: [
        activeAccountIdProvider.overrideWith((ref) => ref.watch(_activeId)),
        taskPlanGateProvider.overrideWith((ref) => gate),
        userSettingsProvider.overrideWith(
          (ref) => Stream.value(
            settings ??
                const UserSettings(
                  taskSupport: profile,
                  effortBudgets: {0: 7, 1: 5},
                ),
          ),
        ),
        deviceTimeZoneReaderProvider.overrideWithValue(
          () async => zone ?? berlin,
        ),
        clockProvider.overrideWithValue(() => instant),
        taskPlanPortProvider.overrideWith(
          (ref, accountId) =>
              (ports ?? {'a': _Port((_, _) async => _plan(1))})[accountId]!,
        ),
      ],
    );
    addTearDown(result.dispose);
    return result;
  }

  Future<TaskPlanView?> read(ProviderContainer container) {
    container.listen(taskPlanProvider, (_, _) {});
    return container.read(taskPlanProvider.future);
  }

  test('without the gate there is no plan and no request', () async {
    final port = _Port((_, _) async => _plan(1));
    final c = container(gate: false, ports: {'a': port});

    expect(await read(c), isNull);
    expect(port.calls, isEmpty);
  });

  test(
    'the budget is the weekday of the planner zone, which is sent',
    () async {
      final port = _Port((_, _) async => _plan(1));
      final c = container(ports: {'a': port});

      final view = (await read(c))! as TaskPlanReady;

      // Monday (1) in Berlin, though it is still Sunday (0) in UTC.
      expect(port.calls, [(5, 'Europe/Berlin')]);
      expect(view.budget, 5);
      expect(view.accountId, 'a');
      expect(view.plan.selected.single.id, 1);
    },
  );

  test('the UTC zone takes the UTC weekday', () async {
    final port = _Port((_, _) async => _plan(1));
    final c = container(ports: {'a': port}, zone: tz.UTC);

    await read(c);

    expect(port.calls, [(7, tz.UTC.name)]);
  });

  test(
    "today's exact-date override wins, and another date's does not",
    () async {
      for (final (date, expected) in [('2026-03-09', 0), ('2026-03-08', 5)]) {
        final port = _Port((_, _) async => _plan(1));
        final c = container(
          ports: {'a': port},
          settings: UserSettings(
            taskSupport: profile,
            effortBudgets: const {1: 5},
            effortBudgetToday: EffortBudgetToday(date: date, budget: 0),
          ),
        );

        await read(c);

        expect(port.calls.single.$1, expected, reason: date);
      }
    },
  );

  test('a day without any budget asks for the default of 3', () async {
    final port = _Port((_, _) async => _plan(1));
    final c = container(
      ports: {'a': port},
      settings: const UserSettings(taskSupport: profile),
    );

    await read(c);

    expect(port.calls.single.$1, 3);
  });

  test('day completion follows done_today and the budget asked for', () async {
    final c = container(ports: {'a': _Port((_, _) async => _plan(1, done: 5))});

    final view = (await read(c))! as TaskPlanReady;

    expect(view.dayComplete, isTrue);
  });

  test('without an exact device zone no plan is asked for', () async {
    final port = _Port((_, _) async => _plan(1));
    final c = ProviderContainer(
      overrides: [
        activeAccountIdProvider.overrideWith((ref) => ref.watch(_activeId)),
        taskPlanGateProvider.overrideWith((ref) => true),
        userSettingsProvider.overrideWith(
          (ref) => Stream.value(const UserSettings(taskSupport: profile)),
        ),
        deviceTimeZoneReaderProvider.overrideWithValue(() async => null),
        taskPlanPortProvider.overrideWith((ref, accountId) => port),
      ],
    );
    addTearDown(c.dispose);

    expect(await read(c), isA<TaskPlanTimeZoneUnavailable>());
    expect(port.calls, isEmpty);
  });

  test('a failure is an error, never an empty plan', () async {
    final c = container(
      ports: {
        'a': _Port(
          (_, _) async =>
              throw const NetworkFailure(NetworkProblem.unreachable),
        ),
      },
    );

    await expectLater(read(c), throwsA(isA<NetworkFailure>()));
  });

  test(
    'a plan read for the previous account never answers the new one',
    () async {
      final slow = Completer<TaskPlan>();
      final a = _Port((_, _) => slow.future);
      final b = _Port((_, _) async => _plan(2));
      final c = container(ports: {'a': a, 'b': b})
        ..listen(taskPlanProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(a.calls, hasLength(1));

      c.read(_activeId.notifier).set('b');
      final view = (await c.read(taskPlanProvider.future))! as TaskPlanReady;
      slow.complete(_plan(1));
      await Future<void>.delayed(Duration.zero);

      expect(view.accountId, 'b');
      expect(view.plan.selected.single.id, 2);
      final now = c.read(taskPlanProvider).value! as TaskPlanReady;
      expect(now.accountId, 'b');
      expect(now.plan.selected.single.id, 2);
    },
  );
}
