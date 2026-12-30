import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

void main() {
  // Byte-identical to ADHdo frontend/src/components/home/taskPlanPresentation.v1.json.
  final vectors = jsonDecode(
    File('test/fixtures/taskPlanPresentation.v1.json').readAsStringSync(),
  ) as List<dynamic>;
  for (final raw in vectors) {
    final vector = raw as Map<String, dynamic>;
    test(
      'web parity ${vector['day']} ${vector['presentation']} '
      'budget ${vector['budget']} done ${vector['done_today']}',
      () {
        final day = DateTime.parse(vector['day'] as String);
        final settings = vector['settings'] as Map<String, dynamic>;
        final budget = effortBudgetFor(
          day,
          budgets: effortBudgetsFromWire(settings['effort_budgets']),
          today: EffortBudgetToday.fromWire(settings['effort_budget_today']),
        );
        expect(budget, vector['budget']);
        final plan = TaskPlan(
          selected: [
            for (final id in vector['selected'] as List<dynamic>)
              TaskPlanItem(
                id: id as int,
                projectId: 1,
                title: 'Task',
                effort: 1,
                recommendedAt: day,
                skipUntil: day,
                claimable: false,
                sharedToday: false,
              ),
          ],
          conflicts: const [],
          unfit: const [],
          used: 0,
          doneToday: vector['done_today'] as int,
        );
        final profile = TaskSupportProfile(
          presentation: vector['presentation'] == 'checklist'
              ? TaskSupportPresentation.checklist
              : TaskSupportPresentation.next,
        );
        expect(plan.isDayComplete(budget), vector['day_complete']);
        expect(
          plan.presented(profile, budget).map((item) => item.id).toList(),
          vector['visible'],
        );
      },
    );
  }
}
