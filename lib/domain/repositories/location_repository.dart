import 'package:geolocator/geolocator.dart';
import '../entities/employee.dart';

abstract class LocationRepository {
  Stream<Position> getLocationStream();
  Future<void> connectWebSocket(String employeeId);
  Future<void> disconnectWebSocket();
  Stream<List<Employee>> getEmployeesLocationStream();
  Future<void> updateLocation(String employeeId, double lat, double lng);
}