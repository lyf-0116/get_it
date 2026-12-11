// ignore_for_file: unnecessary_type_check

import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

class DisposableService implements Disposable {
  final String tag;
  static int disposeCount = 0;

  DisposableService(this.tag);

  @override
  FutureOr onDispose() {
    disposeCount++;
  }

  @override
  String toString() => 'DisposableService($tag)';
}

class PlainService {
  final String tag;
  PlainService(this.tag);
  @override
  String toString() => 'PlainService($tag)';
}

void main() {
  final getIt = GetIt.instance;

  setUp(() async {
    await getIt.reset();
    getIt.allowReassignment = true;
    DisposableService.disposeCount = 0;
  });

  tearDown(() {
    getIt.allowReassignment = false;
  });

  test('reassigning a singleton disposes the replaced instance', () {
    final first = DisposableService('first');
    getIt.registerSingleton<DisposableService>(first);

    final second = DisposableService('second');
    getIt.registerSingleton<DisposableService>(second);

    expect(DisposableService.disposeCount, 1);
    expect(identical(getIt<DisposableService>(), second), isTrue);
  });

  test('replacement fully detaches the old registration entry', () {
    getIt.registerSingleton<PlainService>(PlainService('first'),
        instanceName: 'k');
    getIt.registerSingleton<PlainService>(PlainService('second'),
        instanceName: 'k');

    // Exactly one resolution, and the registration metadata reflects only
    // the replacement (no stale duplicate entries).
    final registration =
        getIt.findFirstObjectRegistration<PlainService>(instanceName: 'k');
    expect(registration, isNotNull);
    expect(registration!.instance.toString(), 'PlainService(second)');
    expect(getIt.getAll<PlainService>().length, 1);
  });

  test('multiple-instances mode keeps appending instead of replacing', () {
    getIt.allowRegisterMultipleImplementationsOfoneType = true;
    addTearDown(() {
      getIt.allowRegisterMultipleImplementationsOfoneType = false;
    });

    getIt.registerSingleton<PlainService>(PlainService('a'));
    getIt.registerSingleton<PlainService>(PlainService('b'));

    expect(getIt.getAll<PlainService>().length, 2);
    expect(DisposableService.disposeCount, 0);
  });

  test('reassigning a named singleton only affects that name', () {
    final unnamed = DisposableService('unnamed');
    final namedFirst = DisposableService('named-first');
    getIt.registerSingleton<DisposableService>(unnamed);
    getIt.registerSingleton<DisposableService>(namedFirst, instanceName: 'n');

    getIt.registerSingleton<DisposableService>(
      DisposableService('named-second'),
      instanceName: 'n',
    );

    expect(DisposableService.disposeCount, 1);
    expect(identical(getIt<DisposableService>(), unnamed), isTrue);
    expect(
      getIt<DisposableService>(instanceName: 'n').tag,
      'named-second',
    );
  });

  test('reassigning an instantiated lazy singleton disposes the old one', () {
    getIt.registerLazySingleton<DisposableService>(
      () => DisposableService('lazy-first'),
    );
    // force the first creation
    final first = getIt<DisposableService>();
    expect(first.tag, 'lazy-first');

    getIt.registerLazySingleton<DisposableService>(
      () => DisposableService('lazy-second'),
    );

    expect(DisposableService.disposeCount, 1);
    expect(getIt<DisposableService>().tag, 'lazy-second');
  });

  test('reassigning a never-created lazy singleton needs no disposal', () {
    getIt.registerLazySingleton<PlainService>(() => PlainService('a'));
    getIt.registerLazySingleton<PlainService>(() => PlainService('b'));

    expect(getIt<PlainService>().tag, 'b');
  });

  test('reassigning an async singleton disposes the previous instance',
      () async {
    getIt.registerSingletonAsync<DisposableService>(
      () async => DisposableService('async-first'),
    );
    await getIt.allReady();

    getIt.registerSingletonAsync<DisposableService>(
      () async => DisposableService('async-second'),
    );
    await getIt.allReady();

    expect(DisposableService.disposeCount, 1);
    expect(getIt<DisposableService>().tag, 'async-second');
  });

  test('default flags still reject double registration deterministically',
      () async {
    await getIt.reset();
    getIt.allowReassignment = false;
    getIt.registerSingleton<PlainService>(PlainService('a'));

    expect(
      () => getIt.registerSingleton<PlainService>(PlainService('b')),
      throwsArgumentError,
    );
    expect(getIt<PlainService>().tag, 'a');
  });
}
