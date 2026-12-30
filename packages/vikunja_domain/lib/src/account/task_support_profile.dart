import 'package:meta/meta.dart';

/// How an ADHdo Home question is answered: not at all, or toward easier or
/// harder. `frontend_settings.task_support`; no diagnosis, free text or
/// history is ever stored.
enum TaskSupportAnswer {
  unanswered('unanswered'),
  easier('easier'),
  harder('harder');

  new(this.wireName);

  final String wireName;

  static TaskSupportAnswer? fromWire(Object? value) =>
      values.where((answer) => answer.wireName == value).firstOrNull;
}

enum TaskSupportPresentation {
  next('next'),
  checklist('checklist');

  new(this.wireName);

  final String wireName;

  static TaskSupportPresentation? fromWire(Object? value) =>
      values.where((kind) => kind.wireName == value).firstOrNull;
}

/// The ADHdo Home presentation profile (`frontend_settings.task_support`,
/// schema version 1). It only configures how the server's ADHdo Home shows
/// things; it is not a medical record. Its values are settings an
/// administrator can see and backups keep, so [toString] names none.
@immutable
final class TaskSupportProfile {
  const new({
    this.starting = TaskSupportAnswer.unanswered,
    this.organizing = TaskSupportAnswer.unanswered,
    this.estimating = TaskSupportAnswer.unanswered,
    this.presentation = TaskSupportPresentation.next,
    this.showEffort = true,
  });

  /// The one schema version this client reads and writes.
  static const schemaVersion = 1;

  static const defaults = TaskSupportProfile();

  final TaskSupportAnswer starting;
  final TaskSupportAnswer organizing;
  final TaskSupportAnswer estimating;
  final TaskSupportPresentation presentation;
  final bool showEffort;

  /// The profile in [value], or null (unconfigured) for null, a missing
  /// key, another schema version or any field this client cannot read.
  static TaskSupportProfile? fromWire(Object? value) {
    if (value is! Map<String, Object?>) return null;
    // An integer exactly: Dart reads 1.0 as equal to 1.
    final version = value['version'];
    if (version is! int || version != schemaVersion) return null;
    // Match the existing web v1 normalization for absent/unknown fields.
    // A partial profile can result when another client cleared it before a
    // merge-patch arrived; only the exact version identifies the schema.
    return TaskSupportProfile(
      starting:
          TaskSupportAnswer.fromWire(value['starting']) ??
          TaskSupportAnswer.unanswered,
      organizing:
          TaskSupportAnswer.fromWire(value['organizing']) ??
          TaskSupportAnswer.unanswered,
      estimating:
          TaskSupportAnswer.fromWire(value['estimating']) ??
          TaskSupportAnswer.unanswered,
      presentation:
          TaskSupportPresentation.fromWire(value['presentation']) ??
          TaskSupportPresentation.next,
      showEffort: value['show_effort'] != false,
    );
  }

  /// The whole object, as the server stores it.
  Map<String, Object?> toWire() => {
    'version': schemaVersion,
    'starting': starting.wireName,
    'organizing': organizing.wireName,
    'estimating': estimating.wireName,
    'presentation': presentation.wireName,
    'show_effort': showEffort,
  };

  TaskSupportProfile copyWith({
    TaskSupportAnswer? starting,
    TaskSupportAnswer? organizing,
    TaskSupportAnswer? estimating,
    TaskSupportPresentation? presentation,
    bool? showEffort,
  }) => TaskSupportProfile(
    starting: starting ?? this.starting,
    organizing: organizing ?? this.organizing,
    estimating: estimating ?? this.estimating,
    presentation: presentation ?? this.presentation,
    showEffort: showEffort ?? this.showEffort,
  );

  @override
  bool operator ==(Object other) =>
      other is TaskSupportProfile &&
      other.starting == starting &&
      other.organizing == organizing &&
      other.estimating == estimating &&
      other.presentation == presentation &&
      other.showEffort == showEffort;

  @override
  int get hashCode =>
      Object.hash(starting, organizing, estimating, presentation, showEffort);

  @override
  String toString() => 'TaskSupportProfile';
}

/// One edit of the profile: [draft] replaces [baseline], the profile the
/// edit began from. A null [baseline] is no profile yet, a null [draft]
/// removes it.
@immutable
final class TaskSupportEdit {
  const new({this.baseline, this.draft});

  final TaskSupportProfile? baseline;
  final TaskSupportProfile? draft;

  bool get isNoop => baseline == draft;

  /// The `task_support` value of a merge-patch: null removes the profile, a
  /// new profile is sent whole, a changed one as its changed keys and the
  /// version only, so a key another device changed meanwhile, or one this
  /// client does not know, stays.
  Map<String, Object?>? toPatch() {
    final draft = this.draft;
    if (draft == null) return null;
    final baseline = this.baseline;
    final whole = draft.toWire();
    if (baseline == null) return whole;
    final before = baseline.toWire();
    return {
      for (final MapEntry(:key, :value) in whole.entries)
        if (key == 'version' || before[key] != value) key: value,
    };
  }

  /// [current] with this edit, where only the keys it changed are taken
  /// from [draft], so what changed meanwhile and is untouched here stays.
  TaskSupportProfile? applyTo(TaskSupportProfile? current) {
    final draft = this.draft;
    final baseline = this.baseline;
    if (draft == null || baseline == null) return draft;
    final base = current ?? TaskSupportProfile.defaults;
    return base.copyWith(
      starting: draft.starting != baseline.starting ? draft.starting : null,
      organizing: draft.organizing != baseline.organizing
          ? draft.organizing
          : null,
      estimating: draft.estimating != baseline.estimating
          ? draft.estimating
          : null,
      presentation: draft.presentation != baseline.presentation
          ? draft.presentation
          : null,
      showEffort: draft.showEffort != baseline.showEffort
          ? draft.showEffort
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TaskSupportEdit &&
      other.baseline == baseline &&
      other.draft == draft;

  @override
  int get hashCode => Object.hash(baseline, draft);

  @override
  String toString() => 'TaskSupportEdit';
}
