import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;
import 'package:timezone/timezone.dart' as tz;
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/auth/auth_providers.dart';
import 'package:vikunja_mobile/core/platform/device_time_zone.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/core/time/clock_tick_provider.dart';

/// The authorized, typed read port of `accountId`'s task plan. It is rebuilt
/// only where the connection's root or plan support changes.
final ProviderFamily<TaskPlanPort, String> taskPlanPortProvider = Provider
    .autoDispose
    .family<TaskPlanPort, String>((ref, accountId) {
      ref.watch(
        accountsProvider.select(
          (accounts) => switch (accounts.value?.find(accountId)) {
            final entry? => (
              entry.connection.rootUri,
              entry.connection.supportsTaskPlan,
              entry.account.isLinkShare,
              entry.account.needsReauth,
            ),
            null => null,
          },
        ),
      );
      final entry = ref.read(accountsProvider).value?.find(accountId);
      if (entry == null ||
          entry.account.isLinkShare ||
          entry.account.needsReauth) {
        throw const NotFound();
      }
      return createTaskPlanPort(
        dio: ref.watch(accountDioProvider(accountId)),
        connection: entry.connection,
      );
    });

/// What the focused plan entry shows for one account.
sealed class TaskPlanView {
  const new(this.accountId);

  /// The account the view was read for; a view of another account than the
  /// active one is never shown.
  final String accountId;
}

/// The server's plan for [budget] on the device's calendar day.
final class TaskPlanReady extends TaskPlanView {
  const new(
    super.accountId, {
    required this.plan,
    required this.budget,
    required this.profile,
  });

  final TaskPlan plan;
  final int budget;
  final TaskSupportProfile profile;

  bool get dayComplete => plan.isDayComplete(budget);
}

/// The device does not tell its exact time zone, so no plan is asked for.
final class TaskPlanTimeZoneUnavailable extends TaskPlanView {
  const new(super.accountId);
}

/// Whether the plan entry applies, without asking the server: a signed-in
/// user, an exact supported connection (`/api/v2` and `task_plan_version`
/// 1) and an explicitly configured [TaskSupportProfile]. False leaves the
/// regular Overview alone.
final Provider<bool> taskPlanGateProvider = Provider.autoDispose<bool>((ref) {
  final accountId = ref.watch(activeAccountIdProvider);
  if (accountId == null || ref.watch(activeAccountIsGuestProvider)) {
    return false;
  }
  final supported = ref.watch(
    accountsProvider.select(
      (accounts) => switch (accounts.unwrapPrevious().value?.find(accountId)) {
        final entry? =>
          entry.connection.supportsTaskPlan && !entry.account.needsReauth,
        null => false,
      },
    ),
  );
  return supported &&
      ref.watch(
        userSettingsProvider.select(
          (settings) => settings.unwrapPrevious().value?.taskSupport != null,
        ),
      );
});

/// Whether the Overview offers the optional task support settings, as the
/// web's Home does before a profile exists: a signed-in user on an exact
/// connection that can show the plan and save the profile, whose loaded
/// settings hold no profile. Nothing is read from the server for it.
final Provider<bool> taskSupportOfferProvider = Provider.autoDispose<bool>((
  ref,
) {
  final accountId = ref.watch(activeAccountIdProvider);
  if (accountId == null || ref.watch(activeAccountIsGuestProvider)) {
    return false;
  }
  final supported = ref.watch(
    accountsProvider.select(
      (accounts) => switch (accounts.unwrapPrevious().value?.find(accountId)) {
        final entry? =>
          entry.connection.supportsTaskPlan &&
              entry.connection.supportsTaskSupportProfile &&
              !entry.account.needsReauth,
        null => false,
      },
    ),
  );
  if (!supported) return false;
  // Not while the settings are still read: the offer must not flash for an
  // account that has a profile.
  return ref.watch(
    userSettingsProvider.select(
      (settings) => switch (settings.unwrapPrevious().value) {
        final loaded? => loaded.taskSupport == null,
        null => false,
      },
    ),
  );
});

/// Null when [taskPlanGateProvider] is false. Otherwise the plan, read
/// fresh whenever the account, the settings or the local day change; a
/// failure stays an error, never an empty plan.
final FutureProvider<TaskPlanView?> taskPlanProvider =
    FutureProvider.autoDispose<TaskPlanView?>(
      (ref) async {
        final accountId = ref.watch(activeAccountIdProvider);
        if (accountId == null || !ref.watch(taskPlanGateProvider)) return null;
        // The existing foreground minute clock also refreshes a plan after a
        // task completes or time/timezone changes, like the web Home.
        final now = ref.watch(clockTickProvider);
        final port = ref.watch(taskPlanPortProvider(accountId));
        final settingsFuture = ref.watch(userSettingsProvider.future);
        final readZone = ref.watch(deviceTimeZoneReaderProvider);
        final settings = await settingsFuture;
        if (!ref.mounted) return null;
        final profile = settings.taskSupport;
        if (profile == null) return null;

        final location = await readZone();
        if (!ref.mounted) return null;
        if (location == null) return TaskPlanTimeZoneUnavailable(accountId);

        // The budget's day is the planner's day: the calendar date in the zone
        // that is sent, so the two never disagree.
        final day = tz.TZDateTime.from(now, location);
        final budget = effortBudgetFor(
          day,
          budgets: settings.effortBudgets,
          today: settings.effortBudgetToday,
        );
        final plan = await port.read(budget: budget, timezone: location.name);
        if (!ref.mounted) return null;
        return TaskPlanReady(
          accountId,
          plan: plan,
          budget: budget,
          profile: profile,
        );
      },
      // The card offers Retry and the existing foreground clock refreshes it.
      // Show the first failure, rather than hiding it behind backoff.
      retry: (_, _) => null,
    );
