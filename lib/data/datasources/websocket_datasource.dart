import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:logger/logger.dart';
import '../../core/constants/api_constants.dart';
import '../models/employee_model.dart';

class WebSocketDataSource {
  WebSocketChannel? _channel;
  final StreamController<List<EmployeeModel>> _employeesController =
      StreamController<List<EmployeeModel>>.broadcast();
  final Logger _logger = Logger();

  Stream<List<EmployeeModel>> get employeesStream =>
      _employeesController.stream;

  Future<void> connect(String employeeId) async {
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.wsEndpoint}',
      );
      _channel = WebSocketChannel.connect(uri);

      // Send join message
      _channel!.sink.add(
        jsonEncode({
          'type': ApiConstants.userJoin,
          'employee_id': employeeId,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        }),
      );

      // Listen to messages
      _channel!.stream.listen(
        (message) {
          _handleMessage(message);
        },
        onError: (error) {
          _logger.e('WebSocket error: $error');
        },
        onDone: () {
          _logger.i('WebSocket connection closed');
        },
      );
    } catch (e) {
      _logger.e('Failed to connect WebSocket: $e');
      rethrow;
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final data = jsonDecode(message);

      if (data['type'] == 'employees_update') {
        final List<dynamic> employeesJson = data['employees'];
        final employees = employeesJson
            .map((json) => EmployeeModel.fromJson(json))
            .toList();
        _employeesController.add(employees);
      }
    } catch (e) {
      _logger.e('Failed to handle message: $e');
    }
  }

  Future<void> updateLocation(String employeeId, double lat, double lng) async {
    if (_channel == null) return;

    _channel!.sink.add(
      jsonEncode({
        'type': ApiConstants.locationUpdate,
        'employee_id': employeeId,
        'latitude': lat,
        'longitude': lng,
        'timestamp': DateTime.now().toIso8601String(),
      }),
    );
  }

  Future<void> disconnect() async {
    await _channel?.sink.close();
    _channel = null;
    await _employeesController.close();
  }
}
