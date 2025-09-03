import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  const Failure();
}

class ServerFailure extends Failure {
  final String message;
  
  const ServerFailure(this.message);
  
  @override
  List<Object> get props => [message];
}

class LocationFailure extends Failure {
  final String message;
  
  const LocationFailure(this.message);
  
  @override
  List<Object> get props => [message];
}

class WebSocketFailure extends Failure {
  final String message;
  
  const WebSocketFailure(this.message);
  
  @override
  List<Object> get props => [message];
}