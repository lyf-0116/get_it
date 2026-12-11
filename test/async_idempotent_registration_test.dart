import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

class IdempotentAsyncService {
  static int factoryCalls = 0;
  final int id;
  IdempotentAsyncService() : id = factoryCalls;
}

class NamedAsyncService {
  final String tag;
  static int factoryCalls = 0;

  NamedAsyncService() : tag = 'named-$factoryCalls';
}

void main() {
  final getIt = GetIt.instance;

  setUp(() async {
    await getIt.reset();
    IdempotentAsyncService.factoryCalls = 0;
    NamedAsyncService.factoryCalls = 0;
  });

  test('re-entrant async registration keeps the single original instance',
      () async {
    Future<IdempotentAsyncService> factory() async {
      IdempotentAsyncService.factoryCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return IdempotentAsyncService();
    }

    // Simulate setup code running twice (as happens on a hot reload).
    final firstFuture =
        getIt.registerSingletonAsyncIfAbsent<IdempotentAsyncService>(factory);
    final secondFuture =
        getIt.registerSingletonAsyncIfAbsent<IdempotentAsyncService>(factory);

    final first = await firstFuture;
    final second = await secondFuture;

    expect(IdempotentAsyncService.factoryCalls, 1);
    expect(identical(first, second), isTrue);
    expect(getIt.isReadySync<IdempotentAsyncService>(), isTrue);
  });

  test('re-entrant call after completion returns the ready instance', () async {
    Future<IdempotentAsyncService> factory() async {
      IdempotentAsyncService.factoryCalls++;
      return IdempotentAsyncService();
    }

    final first =
        await getIt.registerSingletonAsyncIfAbsent<IdempotentAsyncService>(
      factory,
    );
    final second =
        await getIt.registerSingletonAsyncIfAbsent<IdempotentAsyncService>(
      factory,
    );

    expect(IdempotentAsyncService.factoryCalls, 1);
    expect(identical(first, second), isTrue);
  });

  test('idempotent registration works per instanceName', () async {
    Future<NamedAsyncService> factory() async {
      NamedAsyncService.factoryCalls++;
      return NamedAsyncService();
    }

    await getIt.registerSingletonAsyncIfAbsent<NamedAsyncService>(
      factory,
      instanceName: 'a',
    );
    await getIt.registerSingletonAsyncIfAbsent<NamedAsyncService>(
      factory,
      instanceName: 'a',
    );
    await getIt.registerSingletonAsyncIfAbsent<NamedAsyncService>(
      factory,
      instanceName: 'b',
    );

    expect(NamedAsyncService.factoryCalls, 2);
    expect(
      identical(
        getIt<NamedAsyncService>(instanceName: 'a'),
        getIt<NamedAsyncService>(instanceName: 'a'),
      ),
      isTrue,
    );
    expect(
      identical(
        getIt<NamedAsyncService>(instanceName: 'a'),
        getIt<NamedAsyncService>(instanceName: 'b'),
      ),
      isFalse,
    );
  });

  test('returned future resolves only after initialization is finished',
      () async {
    var initialized = false;
    final resolved =
        await getIt.registerSingletonAsyncIfAbsent<IdempotentAsyncService>(
      () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        initialized = true;
        return IdempotentAsyncService();
      },
    );

    expect(initialized, isTrue);
    expect(resolved, isA<IdempotentAsyncService>());
  });
}
