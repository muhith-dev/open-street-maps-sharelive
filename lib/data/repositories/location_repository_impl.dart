import 'package:geolocator/geolocator.dart';
import '../../core/utils/location_helper.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/location_repository.dart';
import '../datasources/websocket_datasource.dart';

class LocationRepositoryImpl implements LocationRepository {
  final WebSocketDataSource webSocketDataSource;

  LocationRepositoryImpl(this.webSocketDataSource);

  @override
  Stream<Position> getLocationStream() {
    return LocationHelper.getPositionStream();
  }

  @override
  Future<void> connectWebSocket(String employeeId) {
    return webSocketDataSource.connect(employeeId);
  }

  @override
  Future<void> disconnectWebSocket() {
    return webSocketDataSource.disconnect();
  }

  @override
  Stream<List<Employee>> getEmployeesLocationStream() {
    return webSocketDataSource.employeesStream;
  }

  @override
  Future<void> updateLocation(String employeeId, double lat, double lng) {
    return webSocketDataSource.updateLocation(employeeId, lat, lng);
  }
}