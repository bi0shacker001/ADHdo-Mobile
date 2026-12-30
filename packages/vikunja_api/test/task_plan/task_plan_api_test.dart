import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

import '../helpers/fake_http_adapter.dart';
import '../helpers/server_connection.dart';

const _url =
    '$testServerRoot/api/v2/task-plan?budget=3&timezone=Europe%2FBerlin';

Map<String, Object?> _item({
  int id = 7,
  Object? deadline = 'absent',
  Map<String, Object?> extra = const {},
}) => {
  'id': id,
  'project_id': 2,
  'title': 'Write report',
  'effort': 2,
  'recommended_at': '2026-05-01T08:00:00Z',
  'skip_until': '2026-05-02T08:00:00+02:00',
  if (deadline != 'absent') 'deadline': deadline,
  'claimable': true,
  'shared_today': false,
  ...extra,
};

Map<String, Object?> _plan({
  List<Object?>? selected,
  Object? used = 2,
  Object? doneToday = 0,
}) => {
  'selected': selected ?? [_item(), _item(id: 8)],
  'conflicts': <Object?>[],
  'unfit': [_item(id: 9)],
  'used': used,
  'done_today': doneToday,
};

ServerConnection _connection({int? planVersion = 1, bool hasV2 = true}) {
  final info = ServerInfo(
    version: ServerVersion.tryParse('0.1.0'),
    taskPlanVersion: planVersion,
  );
  final apiVersions = {ApiVersion.v1, if (hasV2) ApiVersion.v2};
  return ServerConnection(
    rootUri: Uri.parse(testServerRoot),
    apiVersions: apiVersions,
    info: info,
    capabilities: ServerCapabilities.derive(
      info: info,
      apiVersions: apiVersions,
    ),
  );
}

TaskPlanPort _port(
  Map<String, FakeRoute> dioRoutes, {
  ServerConnection? connection,
}) => createTaskPlanPort(
  dio: fakeDio(dioRoutes),
  connection: connection ?? _connection(),
);

void main() {
  group('request', () {
    test(
      'GETs the exact route with budget and zone, in server order',
      () async {
        final dio = fakeDio({_url: json(_plan())});
        final port = createTaskPlanPort(dio: dio, connection: _connection());

        final plan = await port.read(budget: 3, timezone: 'Europe/Berlin');

        expect(adapterOf(dio).requestedUrls, [_url]);
        expect(adapterOf(dio).requests.single.method, 'GET');
        expect([for (final item in plan.selected) item.id], [7, 8]);
        expect(plan.unfit.single.id, 9);
        expect(plan.used, 2);
        expect(plan.doneToday, 0);
        expect(plan.selected.first.skipUntil, DateTime.utc(2026, 5, 2, 6));
        expect(plan.selected.first.deadline, isNull);
        expect(plan.selected.first.claimable, isTrue);
      },
    );

    test('a budget that is no nonnegative safe integer, or a blank zone, '
        'throws before any request', () async {
      final dio = fakeDio({});
      final port = createTaskPlanPort(dio: dio, connection: _connection());

      for (final budget in [-1, 9007199254740992]) {
        await expectLater(
          port.read(budget: budget, timezone: 'UTC'),
          throwsArgumentError,
        );
      }
      for (final zone in ['', ' UTC', 'UTC ']) {
        await expectLater(
          port.read(budget: 1, timezone: zone),
          throwsArgumentError,
        );
      }
      expect(adapterOf(dio).requests, isEmpty);
    });
  });

  group('support', () {
    test('without task_plan_version exactly 1 or /api/v2, NotFound before '
        'any request', () async {
      for (final connection in [
        _connection(planVersion: null),
        _connection(planVersion: 2),
        _connection(planVersion: 0),
        _connection(hasV2: false),
      ]) {
        final dio = fakeDio({_url: json(_plan())});
        final port = createTaskPlanPort(dio: dio, connection: connection);
        await expectLater(
          port.read(budget: 3, timezone: 'Europe/Berlin'),
          throwsA(isA<NotFound>()),
        );
        expect(adapterOf(dio).requests, isEmpty);
      }
    });

    test('the connection supports the plan only on v2 with version 1', () {
      expect(_connection().supportsTaskPlan, isTrue);
      expect(_connection(planVersion: 2).supportsTaskPlan, isFalse);
      expect(_connection(hasV2: false).supportsTaskPlan, isFalse);
    });
  });

  group('strict parsing', () {
    Future<Object?> read(Object? body) async {
      final port = _port({_url: json(body)});
      try {
        return await port.read(budget: 3, timezone: 'Europe/Berlin');
      } on Object catch (error) {
        return error;
      }
    }

    test('a deadline is optional and a zero deadline means none', () async {
      final parsed = await read(
        _plan(
          selected: [
            _item(deadline: '2026-06-01T10:00:00Z'),
            _item(id: 2, deadline: null),
            _item(id: 3, deadline: '0001-01-01T00:00:00Z'),
          ],
        ),
      );
      final plan = parsed! as TaskPlan;
      expect(plan.selected[0].deadline, DateTime.utc(2026, 6, 1, 10));
      expect(plan.selected[1].deadline, isNull);
      expect(plan.selected[2].deadline, isNull);
    });

    test('an empty plan is a plan only when every field is there', () async {
      final plan =
          (await read(_plan(selected: [], used: 0, doneToday: 4)))! as TaskPlan;
      expect(plan.selected, isEmpty);
      expect(plan.doneToday, 4);
    });

    test(
      'anything else is an UnexpectedResponse, never an empty plan',
      () async {
        final bodies = <Object?>[
          null,
          <Object?>[],
          <String, Object?>{},
          {..._plan()}..remove('conflicts'),
          {..._plan(), 'unfit': null},
          {..._plan(), 'selected': <String, Object?>{}},
          _plan(used: '2'),
          _plan(used: 2.5),
          _plan(doneToday: null),
          _plan(selected: [null]),
          _plan(selected: [_item()..remove('title')]),
          _plan(
            selected: [
              _item(extra: {'effort': 1.5}),
            ],
          ),
          _plan(
            selected: [
              _item(extra: {'claimable': 'yes'}),
            ],
          ),
          _plan(
            selected: [
              _item(extra: {'shared_today': null}),
            ],
          ),
          _plan(
            selected: [
              _item(extra: {'recommended_at': '2026-05-01'}),
            ],
          ),
          _plan(
            selected: [
              _item(extra: {'skip_until': 'tomorrow'}),
            ],
          ),
          _plan(
            selected: [
              _item(extra: {'recommended_at': null}),
            ],
          ),
          _plan(selected: [_item(deadline: '2026-06-01 10:00:00')]),
          _plan(selected: [_item(deadline: 5)]),
          _plan(
            selected: [
              _item(extra: {'id': '7'}),
            ],
          ),
        ];
        for (final body in bodies) {
          expect(await read(body), isA<UnexpectedResponse>(), reason: '$body');
        }
      },
    );

    test('server failures are not turned into a plan', () async {
      final port = _port({_url: status(503)});
      await expectLater(
        port.read(budget: 3, timezone: 'Europe/Berlin'),
        throwsA(isA<VikunjaFailure>()),
      );
    });
  });
}
