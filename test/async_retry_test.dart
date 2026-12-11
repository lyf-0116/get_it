import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

class RetryableAsyncService {
  final int id;
  static int attempts = 0;

  RetryableAsyncService() : id = attempts;
}

void main() {
  final getIt = GetIt.instance;

  setUp(() async {
    await getIt.reset();
    RetryableAsyncService.attempts = 0;
  });

  test('a failed lazy async singleton can be retried on the next getAsync',
      () async {
    var shouldFail = true;
    getIt.registerLazySingletonAsync<RetryableAsyncService>(() async {
      RetryableAsyncService.attempts++;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (shouldFail) {
        throw StateError('transient init failure');
      }
      return RetryableAsyncService();
    });

    expect(
      () => getIt.getAsync<RetryableAsyncService>(),
      throwsA(isA<StateError>()),
    );
    // Let the failed future settle.
    await Future<void>.delayed(const Duration(milliseconds: 10));

    shouldFail = false;
    final retried = await getIt.getAsync<RetryableAsyncService>();
    expect(retried, isA<RetryableAsyncService>());
    expect(RetryableAsyncService.attempts, 2);

    // Once healthy, subsequent calls return the same created instance and do
    // not invoke the factory again.
    final again = await getIt.getAsync<RetryableAsyncService>();
    expect(identical(retried, again), isTrue);
    expect(RetryableAsyncService.attempts, 2);
  });

  test('a synchronous get still rejects a not-ready async singleton', () async {
    getIt.registerLazySingletonAsync<RetryableAsyncService>(
      () async => RetryableAsyncService(),
    );

    expect(getIt.get<RetryableAsyncService>, throwsStateError);

    final ready = await getIt.getAsync<RetryableAsyncService>();
    expect(ready, isA<RetryableAsyncService>());
    expect(getIt<RetryableAsyncService>(), isA<RetryableAsyncService>());
  });
}
