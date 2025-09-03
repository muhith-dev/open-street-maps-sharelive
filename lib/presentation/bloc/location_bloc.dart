import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import '../../../domain/usecases/connect_websocket.dart';
import '../../../domain/usecases/get_location_stream.dart';
import '../../../domain/repositories/location_repository.dart';
import 'location_event.dart';
import 'location_state.dart';

class LocationBloc extends Bloc<LocationEvent, LocationState> {
  final GetLocationStream getLocationStream;
  final ConnectWebSocket connectWebSocket;
  final LocationRepository repository;

  StreamSubscription<Position>? _locationSubscription;
  StreamSubscription? _employeesSubscription;
  String? _currentEmployeeId;

  LocationBloc({
    required this.getLocationStream,
    required this.connectWebSocket,
    required this.repository,
  }) : super(LocationInitial()) {
    on<StartLocationTracking>(_onStartLocationTracking);
    on<StopLocationTracking>(_onStopLocationTracking);
    on<LocationUpdated>(_onLocationUpdated);
  }

  Future<void> _onStartLocationTracking(
    StartLocationTracking event,
    Emitter<LocationState> emit,
  ) async {
    try {
      // Prevent multiple tracking sessions
      if (_currentEmployeeId != null && _currentEmployeeId == event.employeeId) {
        debugPrint('Location tracking already active for employee: ${event.employeeId}');
        return;
      }
      
      emit(LocationLoading());
      
      _currentEmployeeId = event.employeeId;
      debugPrint('Starting location tracking for employee: $_currentEmployeeId');
      
      // Connect to WebSocket
      await connectWebSocket(event.employeeId);
      debugPrint('WebSocket connected successfully');
      
      // Start location tracking
      _locationSubscription = getLocationStream().listen(
        (position) {
          debugPrint('Location updated: ${position.latitude}, ${position.longitude}');
          add(LocationUpdated(position.latitude, position.longitude));
          
          // Update location via WebSocket only if we have current employee ID
          if (_currentEmployeeId != null) {
            repository.updateLocation(
              _currentEmployeeId!,
              position.latitude,
              position.longitude,
            );
          }
        },
        onError: (error) {
          debugPrint('Location stream error: $error');
          add(StopLocationTracking());
          emit(LocationError('Failed to get location: $error'));
        },
      );
      
      // Listen to employees updates
      _employeesSubscription = repository.getEmployeesLocationStream().listen(
        (employees) {
          debugPrint('Employees updated: ${employees.length} employees');
          if (state is LocationTrackingActive) {
            final currentState = state as LocationTrackingActive;
            emit(LocationTrackingActive(
              employees: employees,
              currentLatitude: currentState.currentLatitude,
              currentLongitude: currentState.currentLongitude,
            ));
          } else {
            emit(LocationTrackingActive(employees: employees));
          }
        },
        onError: (error) {
          debugPrint('Employees stream error: $error');
          emit(LocationError('Failed to get employees data: $error'));
        },
      );
      
      // Initial state - coordinates will be updated when GPS gets first fix
      emit(const LocationTrackingActive(
        employees: [],
        currentLatitude: null,
        currentLongitude: null,
      ));
      
      debugPrint('Location tracking started successfully');
    } catch (e) {
      debugPrint('Error starting location tracking: $e');
      _currentEmployeeId = null; // Reset on error
      emit(LocationError('Failed to start location tracking: $e'));
    }
  }

  Future<void> _onStopLocationTracking(
    StopLocationTracking event,
    Emitter<LocationState> emit,
  ) async {
    try {
      debugPrint('Stopping location tracking for employee: $_currentEmployeeId');
      
      await _locationSubscription?.cancel();
      await _employeesSubscription?.cancel();
      await repository.disconnectWebSocket();
      
      _locationSubscription = null;
      _employeesSubscription = null;
      _currentEmployeeId = null;
      
      emit(LocationInitial());
      debugPrint('Location tracking stopped successfully');
    } catch (e) {
      debugPrint('Error stopping location tracking: $e');
      emit(LocationError('Failed to stop location tracking: $e'));
    }
  }

  void _onLocationUpdated(
    LocationUpdated event,
    Emitter<LocationState> emit,
  ) {
    if (state is LocationTrackingActive) {
      final currentState = state as LocationTrackingActive;
      emit(LocationTrackingActive(
        employees: currentState.employees,
        currentLatitude: event.latitude,
        currentLongitude: event.longitude,
      ));
      
      debugPrint('Current location updated: ${event.latitude}, ${event.longitude}');
    } else {
      debugPrint('Received location update but tracking not active');
    }
  }

  // Helper method to check if tracking is active
  bool get isTrackingActive => _currentEmployeeId != null && state is LocationTrackingActive;
  
  // Helper method to get current employee ID
  String? get currentEmployeeId => _currentEmployeeId;

  @override
  Future<void> close() {
    debugPrint('Closing LocationBloc');
    _locationSubscription?.cancel();
    _employeesSubscription?.cancel();
    _currentEmployeeId = null;
    return super.close();
  }
}