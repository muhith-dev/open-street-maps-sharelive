import 'package:equatable/equatable.dart';

class Employee extends Equatable {
  final String id;
  final String name;
  final String email;
  final double? latitude;
  final double? longitude;
  final DateTime? lastUpdated;
  final bool isOnline;

  const Employee({
    required this.id,
    required this.name,
    required this.email,
    this.latitude,
    this.longitude,
    this.lastUpdated,
    this.isOnline = false,
  });

  Employee copyWith({
    String? id,
    String? name,
    String? email,
    double? latitude,
    double? longitude,
    DateTime? lastUpdated,
    bool? isOnline,
  }) {
    return Employee(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      isOnline: isOnline ?? this.isOnline,
    );
  }

  @override
  List<Object?> get props => [
    id, name, email, latitude, longitude, lastUpdated, isOnline
  ];
}