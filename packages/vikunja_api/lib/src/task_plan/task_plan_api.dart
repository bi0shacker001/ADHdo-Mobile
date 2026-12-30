import 'package:dio/dio.dart';
import 'package:vikunja_api/src/dto/task_plan_codec.dart';
import 'package:vikunja_api/src/task_plan/task_plan_port.dart';
import 'package:vikunja_api/src/write/write_transport.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

final class TaskPlanApi implements TaskPlanPort {
  new({required Dio dio, required ServerConnection connection})
    : _transport = WriteTransport(dio, connection),
      _available = connection.supportsTaskPlan;

  final WriteTransport _transport;
  final bool _available;

  @override
  Future<TaskPlan> read({required int budget, required String timezone}) async {
    if (!_available) throw const NotFound();
    if (!isEffortBudget(budget)) {
      throw ArgumentError.value(budget, 'budget', 'not a nonnegative safe int');
    }
    if (timezone.isEmpty || timezone.trim() != timezone) {
      throw ArgumentError.value(timezone, 'timezone', 'not a zone name');
    }
    final response = await _transport.send(
      'GET',
      '/task-plan',
      query: {'budget': '$budget', 'timezone': timezone},
    );
    return _transport.decode<TaskPlan>(response, parseTaskPlan);
  }
}
