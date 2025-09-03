import 'package:equatable/equatable.dart';
import '../../../domain/entities/employee.dart';

abstract class LocationState extends Equatable {
  const LocationState();

  @override
  List<Object> get props => [];
}

class LocationInitial extends LocationState {}

class LocationLoading extends LocationState {}

class LocationTrackingActive extends LocationState {
  final List<Employee> employees;
  final double? currentLatitude;
  final double? currentLongitude;

  const LocationTrackingActive({
    required this.employees,
    this.currentLatitude,
    this.currentLongitude,
  });

  @override
  List<Object> get props => [employees, currentLatitude ?? 0, currentLongitude ?? 0];
}

class LocationError extends LocationState {
  final String message;

  const LocationError(this.message);

  @override
  List<Object> get props => [message];
}