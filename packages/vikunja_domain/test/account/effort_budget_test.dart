import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

void main() {
  group('effortBudgetsFromWire', () {
    test('keeps valid weekday keys with nonnegative safe integers', () {
      expect(effortBudgetsFromWire({'0': 1, '6': 0, '3': 9007199254740991}), {
        0: 1,
        6: 0,
        3: 9007199254740991,
      });
    });

    test('drops every other entry', () {
      expect(
        effortBudgetsFromWire({
          '7': 1,
          '-1': 1,
          '01': 1,
          'x': 1,
          '1': -1,
          '2': 1.5,
          '3': '4',
          '4': 9007199254740992,
          '5': null,
          '0': 2,
        }),
        {0: 2},
      );
    });

    test('not an object is nothing', () {
      for (final value in [
        null,
        3,
        'a',
        <Object?>[1, 2],
      ]) {
        expect(effortBudgetsFromWire(value), isEmpty);
      }
    });
  });

  group('EffortBudgetToday.fromWire', () {
    test('reads the exact shape with an optional low', () {
      expect(
        EffortBudgetToday.fromWire({'date': '2026-03-09', 'budget': 5}),
        const EffortBudgetToday(date: '2026-03-09', budget: 5),
      );
      expect(
        EffortBudgetToday.fromWire({
          'date': '2026-03-09',
          'budget': 0,
          'low': true,
        })!.low,
        isTrue,
      );
    });

    test('anything else is null', () {
      for (final value in <Object?>[
        null,
        'x',
        {'budget': 1},
        {'date': '2026-03-09'},
        {'date': '2026-3-9', 'budget': 1},
        {'date': 20260309, 'budget': 1},
        {'date': '2026-03-09', 'budget': -1},
        {'date': '2026-03-09', 'budget': 1.0 + 0.5},
        {'date': '2026-03-09', 'budget': '1'},
        {'date': '2026-03-09', 'budget': 9007199254740992},
      ]) {
        expect(EffortBudgetToday.fromWire(value), isNull, reason: '$value');
      }
    });
  });

  group('effortBudgetFor', () {
    // 2026-03-08 is a Sunday.
    final sunday = DateTime(2026, 3, 8);

    test('weekday keys use Sunday 0 through Saturday 6', () {
      final budgets = {for (var day = 0; day < 7; day++) day: day + 10};
      expect(effortBudgetFor(sunday, budgets: budgets, today: null), 10);
      expect(
        effortBudgetFor(DateTime(2026, 3, 9), budgets: budgets, today: null),
        11,
      );
      expect(
        effortBudgetFor(DateTime(2026, 3, 14), budgets: budgets, today: null),
        16,
      );
    });

    test('a day without a budget has the default of 3', () {
      expect(effortBudgetFor(sunday, budgets: const {}, today: null), 3);
    });

    test('an override for exactly this date replaces the weekday', () {
      const today = EffortBudgetToday(date: '2026-03-08', budget: 0);
      expect(effortBudgetFor(sunday, budgets: const {0: 8}, today: today), 0);
    });

    test('an override for another date is ignored', () {
      const today = EffortBudgetToday(date: '2026-03-07', budget: 0);
      expect(effortBudgetFor(sunday, budgets: const {0: 8}, today: today), 8);
    });
  });

  group('TaskPlan.isDayComplete', () {
    TaskPlan plan(int done) => TaskPlan(
      selected: const [],
      conflicts: const [],
      unfit: const [],
      used: 0,
      doneToday: done,
    );

    test('needs something done and the budget reached', () {
      expect(plan(0).isDayComplete(0), isFalse);
      expect(plan(1).isDayComplete(0), isTrue);
      expect(plan(3).isDayComplete(3), isTrue);
      expect(plan(2).isDayComplete(3), isFalse);
      expect(plan(4).isDayComplete(3), isTrue);
    });
  });
}
