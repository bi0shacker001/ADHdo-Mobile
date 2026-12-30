import 'package:meta/meta.dart';

/// The largest integer a JavaScript client stores exactly (2^53 - 1); the
/// web writes the effort budgets, so no larger value is one of its own.
const maxSafeEffortInteger = 9007199254740991;

/// What the planner is asked for when a day has no budget of its own.
const defaultEffortBudget = 3;

/// `frontend_settings.effort_budget_today`: a budget for one local calendar
/// day, which replaces the weekday's. Read only here.
@immutable
final class EffortBudgetToday {
  const new({required this.date, required this.budget, this.low = false});

  /// `yyyy-MM-dd`, the local day the override is for.
  final String date;
  final int budget;

  /// The optional `low` flag, kept as stored.
  final bool low;

  static final _dateLayout = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// The override in [value], or null for anything not exactly
  /// `{date: yyyy-MM-dd, budget: nonnegative safe integer, low?: bool}`.
  static EffortBudgetToday? fromWire(Object? value) {
    if (value is! Map<String, Object?>) return null;
    final date = value['date'];
    final budget = value['budget'];
    final low = value['low'];
    if (date is! String || !_dateLayout.hasMatch(date)) return null;
    if (!isEffortBudget(budget)) return null;
    return EffortBudgetToday(
      date: date,
      budget: (budget! as num).toInt(),
      low: low == true,
    );
  }

  Map<String, Object?> toWire() => {
    'date': date,
    'budget': budget,
    if (low) 'low': true,
  };

  @override
  bool operator ==(Object other) =>
      other is EffortBudgetToday &&
      other.date == date &&
      other.budget == budget &&
      other.low == low;

  @override
  int get hashCode => Object.hash(date, budget, low);

  @override
  String toString() => 'EffortBudgetToday';
}

/// Whether [value] is a nonnegative JavaScript-safe integer.
bool isEffortBudget(Object? value) =>
    value is num &&
    value.isFinite &&
    value >= 0 &&
    value <= maxSafeEffortInteger &&
    value == value.roundToDouble();

/// `frontend_settings.effort_budgets`, keyed by weekday with Sunday 0, read
/// as the typed map of the entries that are valid; others are dropped.
Map<int, int> effortBudgetsFromWire(Object? value) {
  if (value is! Map<String, Object?>) return const {};
  return Map.unmodifiable({
    for (final MapEntry(:key, value: budget) in value.entries)
      if (int.tryParse(key) case final day?
          when day >= 0 && day <= 6 && '$day' == key && isEffortBudget(budget))
        day: (budget! as num).toInt(),
  });
}

/// The `yyyy-MM-dd` of [day]'s own calendar date (its fields, no zone
/// conversion).
String effortDateKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// The budget for the local calendar day [day] (its fields are the local
/// date): today's exact-date override, else the weekday's, else 3. Sunday is
/// 0, so Dart's Monday-1…Sunday-7 weekday goes through `% 7`.
int effortBudgetFor(
  DateTime day, {
  required Map<int, int> budgets,
  required EffortBudgetToday? today,
}) {
  if (today != null && today.date == effortDateKey(day)) return today.budget;
  return budgets[day.weekday % 7] ?? defaultEffortBudget;
}
