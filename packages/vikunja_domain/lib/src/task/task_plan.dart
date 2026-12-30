import 'package:meta/meta.dart';
import 'package:vikunja_domain/src/account/task_support_profile.dart';

/// One entry of the server's task plan (`GET /api/v2/task-plan`). Only what
/// the server sent: no member or other metadata.
@immutable
final class TaskPlanItem {
  const new({
    required this.id,
    required this.projectId,
    required this.title,
    required this.effort,
    required this.recommendedAt,
    required this.skipUntil,
    required this.claimable,
    required this.sharedToday,
    this.deadline,
  });

  final int id;
  final int projectId;
  final String title;
  final int effort;
  final DateTime recommendedAt;
  final DateTime skipUntil;
  final DateTime? deadline;
  final bool claimable;
  final bool sharedToday;

  @override
  bool operator ==(Object other) =>
      other is TaskPlanItem &&
      other.id == id &&
      other.projectId == projectId &&
      other.title == title &&
      other.effort == effort &&
      other.recommendedAt == recommendedAt &&
      other.skipUntil == skipUntil &&
      other.deadline == deadline &&
      other.claimable == claimable &&
      other.sharedToday == sharedToday;

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    title,
    effort,
    recommendedAt,
    skipUntil,
    deadline,
    claimable,
    sharedToday,
  );

  @override
  String toString() => 'TaskPlanItem($id)';
}

/// The server's answer for one budget and zone, in its own order. It is a
/// transient, account-bound read: never stored, never rebuilt on the device.
@immutable
final class TaskPlan {
  const new({
    required this.selected,
    required this.conflicts,
    required this.unfit,
    required this.used,
    required this.doneToday,
  });

  final List<TaskPlanItem> selected;
  final List<TaskPlanItem> conflicts;
  final List<TaskPlanItem> unfit;
  final int used;
  final int doneToday;

  /// The day is complete when something was done today and the budget is
  /// reached.
  bool isDayComplete(int budget) => doneToday > 0 && budget <= doneToday;

  /// Only presentation changes: the server's order is authoritative.
  List<TaskPlanItem> presented(TaskSupportProfile profile, int budget) =>
      isDayComplete(budget)
      ? const []
      : profile.presentation == TaskSupportPresentation.checklist
      ? selected
      : selected.take(1).toList(growable: false);

  @override
  String toString() => 'TaskPlan';
}
