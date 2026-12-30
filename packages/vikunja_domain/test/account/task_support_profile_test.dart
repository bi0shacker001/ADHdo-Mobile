import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

const _harder = TaskSupportProfile(
  starting: TaskSupportAnswer.harder,
  organizing: TaskSupportAnswer.easier,
  presentation: TaskSupportPresentation.checklist,
  showEffort: false,
);

void main() {
  group('TaskSupportProfile', () {
    test('defaults are three unanswered, next and shown effort', () {
      expect(TaskSupportProfile.defaults.toWire(), {
        'version': 1,
        'starting': 'unanswered',
        'organizing': 'unanswered',
        'estimating': 'unanswered',
        'presentation': 'next',
        'show_effort': true,
      });
    });

    test('round-trips through the wire with value equality', () {
      final read = TaskSupportProfile.fromWire(_harder.toWire());

      expect(read, _harder);
      expect(read.hashCode, _harder.hashCode);
      expect(_harder, isNot(TaskSupportProfile.defaults));
    });

    test('null, missing or another version is unconfigured', () {
      final whole = _harder.toWire();
      for (final value in <Object?>[
        null,
        'x',
        <String, Object?>{},
        {...whole, 'version': 2},
        {...whole, 'version': 1.0},
        {...whole, 'version': '1'},
        {...whole}..remove('version'),
      ]) {
        expect(TaskSupportProfile.fromWire(value), isNull, reason: '$value');
      }
    });

    test('version one partial or invalid fields match web defaults', () {
      expect(
        TaskSupportProfile.fromWire(const {
          'version': 1,
          'starting': 'unknown',
          'organizing': 'harder',
          'presentation': 'grid',
          'show_effort': 'yes',
        }),
        const TaskSupportProfile(organizing: TaskSupportAnswer.harder),
      );
      expect(
        TaskSupportProfile.fromWire(const {'version': 1}),
        TaskSupportProfile.defaults,
      );
    });

    test('an unknown extra key is ignored on read', () {
      expect(
        TaskSupportProfile.fromWire({..._harder.toWire(), 'future': 1}),
        _harder,
      );
    });

    test('toString names no value', () {
      expect(_harder.toString(), 'TaskSupportProfile');
      expect(
        const TaskSupportEdit(draft: _harder).toString(),
        'TaskSupportEdit',
      );
    });
  });

  group('TaskSupportEdit', () {
    test('a new profile is sent whole, defaults included', () {
      expect(
        const TaskSupportEdit(draft: TaskSupportProfile.defaults).toPatch(),
        TaskSupportProfile.defaults.toWire(),
      );
    });

    test('an update sends the version and the changed keys only', () {
      const edit = TaskSupportEdit(
        baseline: TaskSupportProfile.defaults,
        draft: TaskSupportProfile(
          starting: TaskSupportAnswer.easier,
          showEffort: false,
        ),
      );

      expect(edit.toPatch(), {
        'version': 1,
        'starting': 'easier',
        'show_effort': false,
      });
    });

    test('clearing is an explicit null', () {
      const edit = TaskSupportEdit(baseline: _harder);

      expect(edit.isNoop, isFalse);
      expect(edit.toPatch(), isNull);
    });

    test('an unchanged edit and no profile at all are no-ops', () {
      expect(const TaskSupportEdit().isNoop, isTrue);
      expect(
        const TaskSupportEdit(baseline: _harder, draft: _harder).isNoop,
        isTrue,
      );
      expect(
        const UserSettingsChanges(
          taskSupport: TaskSupportEdit(baseline: _harder, draft: _harder),
        ).isEmpty,
        isTrue,
      );
      expect(
        const UserSettingsChanges(
          taskSupport: TaskSupportEdit(draft: TaskSupportProfile.defaults),
        ).isEmpty,
        isFalse,
      );
    });

    test('applyTo rebases onto the current profile: only keys this edit '
        'changed are taken', () {
      const edit = TaskSupportEdit(
        baseline: TaskSupportProfile.defaults,
        draft: TaskSupportProfile(starting: TaskSupportAnswer.easier),
      );
      // Another device changed the presentation meanwhile.
      const current = TaskSupportProfile(
        presentation: TaskSupportPresentation.checklist,
        estimating: TaskSupportAnswer.harder,
      );

      expect(
        edit.applyTo(current),
        const TaskSupportProfile(
          starting: TaskSupportAnswer.easier,
          estimating: TaskSupportAnswer.harder,
          presentation: TaskSupportPresentation.checklist,
        ),
      );
      expect(
        edit.applyTo(null),
        const TaskSupportProfile(starting: TaskSupportAnswer.easier),
      );
    });

    test('applyTo sets a new profile and removes a cleared one', () {
      expect(const TaskSupportEdit(draft: _harder).applyTo(null), _harder);
      expect(const TaskSupportEdit(baseline: _harder).applyTo(_harder), isNull);
    });

    test('UserSettingsChanges.applyTo changes only the profile and the '
        'toString names no value', () {
      const settings = UserSettings(name: 'Dora', taskSupport: _harder);
      const changes = UserSettingsChanges(
        taskSupport: TaskSupportEdit(baseline: _harder),
      );

      expect(changes.applyTo(settings).taskSupport, isNull);
      expect(changes.applyTo(settings).name, 'Dora');
      expect(changes.toString(), 'UserSettingsChanges(taskSupport)');
      expect(
        const UserSettingsChanges().applyTo(settings).taskSupport,
        _harder,
      );
    });

    test('UserSettings copyWith keeps, sets and unsets the profile', () {
      const settings = UserSettings(taskSupport: _harder);

      expect(settings.copyWith(name: 'x').taskSupport, _harder);
      expect(settings.copyWith(taskSupport: null).taskSupport, isNull);
      expect(
        const UserSettings().copyWith(taskSupport: _harder).taskSupport,
        _harder,
      );
      expect(settings, isNot(const UserSettings()));
    });
  });
}
