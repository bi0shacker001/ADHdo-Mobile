import 'package:vikunja_api/src/dto/json_values.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// `GET /api/v2/task-plan`, strictly: the three lists and both counters must
/// be there with their types, and every item must carry all its required
/// fields. Anything else is malformed, never an empty plan. Fields the
/// client does not model are dropped here.
TaskPlan parseTaskPlan(Object? json) {
  final map = objectOf(json, 'task plan');
  return TaskPlan(
    selected: _items(map, 'selected'),
    conflicts: _items(map, 'conflicts'),
    unfit: _items(map, 'unfit'),
    used: requireInt(map, 'used', 'task plan'),
    doneToday: requireInt(map, 'done_today', 'task plan'),
  );
}

List<TaskPlanItem> _items(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! List<Object?>) {
    throw MalformedJson('task plan without $key');
  }
  return List.unmodifiable([for (final entry in value) _item(entry)]);
}

TaskPlanItem _item(Object? json) {
  final map = objectOf(json, 'task plan item');
  return TaskPlanItem(
    id: requireInt(map, 'id', 'task plan item'),
    projectId: requireInt(map, 'project_id', 'task plan item'),
    title: requireString(map, 'title', 'task plan item'),
    effort: requireInt(map, 'effort', 'task plan item'),
    recommendedAt: _requireDate(map, 'recommended_at'),
    skipUntil: _requireDate(map, 'skip_until'),
    deadline: switch (map['deadline']) {
      null => null,
      final Object value => _date(value, 'deadline', zeroIsNone: true),
    },
    claimable: _requireBool(map, 'claimable'),
    sharedToday: _requireBool(map, 'shared_today'),
  );
}

bool _requireBool(Map<String, Object?> map, String key) => switch (map[key]) {
  final bool value => value,
  _ => throw MalformedJson('task plan item without $key'),
};

DateTime _requireDate(Map<String, Object?> map, String key) =>
    _date(map[key], key, zeroIsNone: false)!;

final _rfc3339 = RegExp(
  r'^\d{4}-\d{2}-\d{2}[Tt]\d{2}:\d{2}:\d{2}(\.\d+)?([Zz]|[+-]\d{2}:\d{2})$',
);

/// RFC 3339 only: a bare date, a space or a missing offset is refused.
DateTime? _date(Object? value, String key, {required bool zeroIsNone}) {
  if (value is! String || !_rfc3339.hasMatch(value)) {
    throw MalformedJson('task plan item with an invalid $key');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw MalformedJson('task plan item with an invalid $key');
  }
  if (zeroIsNone && parsed.year <= 1) return null;
  return parsed.toUtc();
}
