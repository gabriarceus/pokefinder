import 'package:bloc/bloc.dart';
import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:en_logger/en_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/bootstrap.config.dart';
import 'package:pokefinder/src/4_repository/helpers/json_isolate_codec.dart';
import 'package:pokefinder/src/4_repository/interceptors/logging_interceptor.dart';

final GetIt getIt = GetIt.instance;

@InjectableInit(
  initializerName: 'init', // default
  preferRelativeImports: true, // default
  asExtension: true, // default
)
Future<void> configureDependencies(String environment) async {
  await getIt.reset();
  getIt.init(environment: environment);
  // Surface bloc/cubit errors (e.g. HydratedBloc storage failures reported
  // through `onError`) via the app logger instead of dropping them.
  Bloc.observer = _LoggingBlocObserver(getIt<EnLogger>());
}

/// Forwards unhandled bloc and cubit errors to [EnLogger].
class _LoggingBlocObserver extends BlocObserver {
  const _LoggingBlocObserver(this._logger);

  static const _prefix = 'Bloc';

  final EnLogger _logger;

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    _logger.error(
      '${bloc.runtimeType} reported an error',
      prefix: _prefix,
      error: error,
      stackTrace: stackTrace,
    );
    // The default observer is a no-op; super must still be called last.
    super.onError(bloc, error, stackTrace);
  }
}

@module
abstract class RegisterModule {
  @lazySingleton
  EnLogger get logger {
    final printer = DevLogHandler()
      ..configure({Severity.notice: const DevLogColor.green()});

    return EnLogger(
      defaultPrefixFormat: const PrefixFormat(startFormat: '[', endFormat: ']'),
    )..addHandler(printer);
  }

  @lazySingleton
  Dio dio(EnLogger logger) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    dio.transformer = BackgroundTransformer()
      ..jsonDecodeCallback = decodeJsonInBackground;
    dio.interceptors.add(
      LoggingInterceptor(logger: logger, verbose: kDebugMode),
    );
    return dio;
  }

  @lazySingleton
  Clock get clock => const Clock();
}
