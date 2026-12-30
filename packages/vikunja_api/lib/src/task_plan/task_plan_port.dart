import 'package:dio/dio.dart';
import 'package:vikunja_api/src/task_plan/task_plan_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// The server-selected task plan, `GET /api/v2/task-plan`, version 1. Online
/// only and account-bound: nothing is stored or rebuilt from local tasks.
/// Without [ServerConnection.supportsTaskPlan] the call throws `NotFound`
/// before any request. A body that is not exactly the plan is an
/// `UnexpectedResponse`, never an empty plan.
abstract interface class TaskPlanPort {
  /// The plan for [budget], a nonnegative JavaScript-safe integer, on the
  /// local calendar day of the IANA zone [timezone] (e.g. `Europe/Berlin`).
  /// An `ArgumentError` for a budget outside that range or an empty or
  /// space-holding zone, before any request.
  Future<TaskPlan> read({required int budget, required String timezone});
}

/// Over [dio] and [connection] like `createTrashPort`.
TaskPlanPort createTaskPlanPort({
  required Dio dio,
  required ServerConnection connection,
}) => TaskPlanApi(dio: dio, connection: connection);
