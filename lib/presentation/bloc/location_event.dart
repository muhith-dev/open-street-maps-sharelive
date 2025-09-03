import 'package:equatable/equatable.dart';

abstract class LocationEvent extends Equatable {
  const LocationEvent();

  @override
  List<Object> get props => [];
}

class StartLocationTracking extends LocationEvent {
  final String employeeId;
  
  const StartLocationTracking(this.employeeId);
  
  @override
  List<Object> get props => [employeeId];
}

class StopLocationTracking extends LocationEvent {}

class LocationUpdated extends LocationEvent {
  final double latitude;
  final double longitude;
  
  const LocationUpdated(this.latitude, this.longitude);
  
  @override
  List<Object> get props => [latitude, longitude];
}