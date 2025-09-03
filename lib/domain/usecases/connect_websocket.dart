import '../repositories/location_repository.dart';

class ConnectWebSocket {
  final LocationRepository repository;

  ConnectWebSocket(this.repository);

  Future<void> call(String employeeId) {
    return repository.connectWebSocket(employeeId);
  }
}