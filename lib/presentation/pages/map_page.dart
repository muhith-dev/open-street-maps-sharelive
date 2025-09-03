import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/di/injection_container.dart';
import '../bloc/location_bloc.dart';
import '../bloc/location_event.dart';
import '../bloc/location_state.dart';
import '../widgets/employee_marker.dart';

class MapPage extends StatefulWidget {
  final String employeeId;
  final String employeeName;

  const MapPage({
    super.key,
    required this.employeeId,
    required this.employeeName,
  });

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  bool _isTracking = false;
  bool _isMapReady = false;
  bool _shouldMoveCamera = true;
  bool _isMovingMap = false; // Prevent excessive map movements
  LocationBloc? _locationBloc;
  DateTime? _lastCameraMove;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeMap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationBloc?.add(StopLocationTracking());
    super.dispose();
  }

  void _initializeMap() {
    // Delay map initialization to prevent main thread blocking
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _isMapReady = true;
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _isTracking) {
      // App is going to background, stop tracking to save battery
      _stopTracking();
    }
  }

  Future<bool> _requestLocationPermission() async {
    try {
      var status = await Permission.locationWhenInUse.request();

      if (status.isGranted) {
        return true;
      } else if (status.isPermanentlyDenied) {
        _showPermissionDialog();
        return false;
      } else {
        _showSnackBar(
          "Location permission is required for tracking",
          isError: true,
        );
        return false;
      }
    } catch (e) {
      _showSnackBar("Error requesting permission: $e", isError: true);
      return false;
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Location Permission Required'),
          content: const Text(
            'This app needs location permission to track your position. '
            'Please enable location permission in settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red : null,
          duration: Duration(seconds: isError ? 4 : 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Tracking - ${widget.employeeName}',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(_isTracking ? Icons.stop_circle : Icons.play_circle),
            onPressed: _toggleTracking,
            tooltip: _isTracking ? 'Stop Tracking' : 'Start Tracking',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'center') {
                _centerToCurrentLocation();
              } else if (value == 'toggle_camera') {
                setState(() {
                  _shouldMoveCamera = !_shouldMoveCamera;
                });
                _showSnackBar(
                  'Camera auto-follow: ${_shouldMoveCamera ? 'ON' : 'OFF'}',
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem<String>(
                value: 'center',
                child: Row(
                  children: [
                    Icon(Icons.my_location),
                    SizedBox(width: 8),
                    Text('Center to Location'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'toggle_camera',
                child: Row(
                  children: [
                    Icon(
                      _shouldMoveCamera ? Icons.videocam : Icons.videocam_off,
                    ),
                    const SizedBox(width: 8),
                    Text('Auto-follow: ${_shouldMoveCamera ? 'ON' : 'OFF'}'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: !_isMapReady
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Initializing map...'),
                ],
              ),
            )
          : BlocProvider(
              create: (context) {
                _locationBloc = sl<LocationBloc>();
                return _locationBloc!;
              },
              child: BlocConsumer<LocationBloc, LocationState>(
                listener: _handleStateChange,
                builder: (context, state) {
                  return Stack(
                    children: [
                      _buildMap(state),
                      _buildStatusCard(state),
                      if (state is LocationLoading) _buildLoadingOverlay(),
                    ],
                  );
                },
              ),
            ),
      floatingActionButton: _isTracking
          ? FloatingActionButton(
              onPressed: _centerToCurrentLocation,
              tooltip: 'Center to my location',
              child: const Icon(Icons.my_location),
            )
          : null,
    );
  }

  Widget _buildMap(LocationState state) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        // Compatible with Flutter Map v4/v5
        center: LatLng(-6.2088, 106.8456), // Jakarta
        zoom: 13.0,
        minZoom: 5.0,
        maxZoom: 18.0,
        onMapReady: () {
          debugPrint('Map is ready');
        },
      ),
      children: [
        TileLayer(
          urlTemplate:
              "https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png",
          subdomains: const ['a', 'b', 'c', 'd'],
          userAgentPackageName: 'com.example.employee_tracking_app',
          maxZoom: 18,
        ),
        if (state is LocationTrackingActive) _buildMarkerLayer(state),
      ],
    );
  }

  Widget _buildMarkerLayer(LocationTrackingActive state) {
    List<Marker> markers = [];

    try {
      // Current user marker - Compatible with Flutter Map v4/v5
      if (state.currentLatitude != null && state.currentLongitude != null) {
        markers.add(
          Marker(
            point: LatLng(state.currentLatitude!, state.currentLongitude!),
            width: 80.0,
            height: 80.0,
            builder: (ctx) =>
                const EmployeeMarker(name: 'You', isCurrentUser: true),
          ),
        );
      }

      // Other employees markers
      markers.addAll(
        state.employees
            .where(
              (employee) =>
                  employee.id != widget.employeeId &&
                  employee.latitude != null &&
                  employee.longitude != null &&
                  employee.isOnline,
            )
            .map(
              (employee) => Marker(
                point: LatLng(employee.latitude!, employee.longitude!),
                width: 80.0,
                height: 80.0,
                builder: (ctx) =>
                    EmployeeMarker(name: employee.name, isCurrentUser: false),
              ),
            ),
      );
    } catch (e) {
      debugPrint('Error building markers: $e');
    }

    return MarkerLayer(markers: markers);
  }

  Widget _buildStatusCard(LocationState state) {
    return Positioned(
      top: 16,
      left: 16,
      right: 16,
      child: Card(
        elevation: 4,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    _getStatusIcon(state),
                    color: _getStatusColor(state),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _getStatusText(state),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _getStatusColor(state),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (state is LocationTrackingActive) ...[
                const SizedBox(height: 8),
                Text(
                  'Online Employees: ${state.employees.where((e) => e.isOnline).length}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (state.currentLatitude != null &&
                    state.currentLongitude != null)
                  Text(
                    'Location: ${state.currentLatitude!.toStringAsFixed(6)}, ${state.currentLongitude!.toStringAsFixed(6)}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                  ),
              ],
              if (state is LocationError)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    state.message,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black26,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text(
              'Connecting to tracking service...',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  void _handleStateChange(BuildContext context, LocationState state) {
    if (state is LocationError) {
      _showSnackBar(state.message, isError: true);
    } else if (state is LocationTrackingActive) {
      if (state.currentLatitude != null &&
          state.currentLongitude != null &&
          _shouldMoveCamera) {
        _moveToLocation(state.currentLatitude!, state.currentLongitude!);
      }
    }
  }

  void _moveToLocation(double lat, double lng) {
    final now = DateTime.now();
    if (_lastCameraMove != null &&
        now.difference(_lastCameraMove!) < const Duration(seconds: 2)) {
      return; // cegah pergerakan kamera terlalu sering
    }
    _lastCameraMove = now;

    try {
      _mapController.move(LatLng(lat, lng), 15.0);
    } catch (e) {
      debugPrint('Error moving map: $e');
    }
  }

  void _centerToCurrentLocation() {
    final state = _locationBloc?.state;
    if (state is LocationTrackingActive &&
        state.currentLatitude != null &&
        state.currentLongitude != null) {
      _mapController.move(
        LatLng(state.currentLatitude!, state.currentLongitude!),
        16.0,
      );
      _showSnackBar('Centered to your location');
    } else {
      _showSnackBar('Current location not available', isError: true);
    }
  }

  String _getStatusText(LocationState state) {
    if (state is LocationLoading) return 'Connecting...';
    if (state is LocationTrackingActive) return 'Tracking Active';
    if (state is LocationError) return 'Error';
    return 'Not Tracking';
  }

  IconData _getStatusIcon(LocationState state) {
    if (state is LocationLoading) return Icons.hourglass_empty;
    if (state is LocationTrackingActive) return Icons.location_on;
    if (state is LocationError) return Icons.error;
    return Icons.location_off;
  }

  Color _getStatusColor(LocationState state) {
    if (state is LocationLoading) return Colors.orange;
    if (state is LocationTrackingActive) return Colors.green;
    if (state is LocationError) return Colors.red;
    return Colors.grey;
  }

  void _toggleTracking() async {
    if (!_isTracking) {
      // Check GPS service first
      bool serviceEnabled =
          await Permission.locationWhenInUse.serviceStatus.isEnabled;
      if (!serviceEnabled) {
        _showSnackBar('Please enable GPS/Location services', isError: true);
        return;
      }

      final granted = await _requestLocationPermission();
      if (!granted) return;

      _showSnackBar('Starting location tracking... Please wait for GPS fix');
    }

    setState(() {
      _isTracking = !_isTracking;
    });

    final bloc = context.read<LocationBloc>();
    if (_isTracking) {
      bloc.add(StartLocationTracking(widget.employeeId));
      _showSnackBar('Location tracking started');
    } else {
      _stopTracking();
    }
  }

  void _stopTracking() {
    _locationBloc?.add(StopLocationTracking());
    setState(() {
      _isTracking = false;
    });
    _showSnackBar('Location tracking stopped');
  }
}
