import 'package:get_it/get_it.dart';
import '../../data/datasources/websocket_datasource.dart';
import '../../data/repositories/location_repository_impl.dart';
import '../../domain/repositories/location_repository.dart';
import '../../domain/usecases/connect_websocket.dart';
import '../../domain/usecases/get_location_stream.dart';
import '../../presentation/bloc/location_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Bloc
  sl.registerFactory(
    () => LocationBloc(
      getLocationStream: sl(),
      connectWebSocket: sl(),
      repository: sl(),
    ),
  );

  // Use cases
  sl.registerLazySingleton(() => GetLocationStream(sl()));
  sl.registerLazySingleton(() => ConnectWebSocket(sl()));

  // Repository
  sl.registerLazySingleton<LocationRepository>(
    () => LocationRepositoryImpl(sl()),
  );

  // Data sources
  sl.registerLazySingleton(() => WebSocketDataSource());
}