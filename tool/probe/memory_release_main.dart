// ignore_for_file: avoid_print

// Verifies that after unregistering 200 named singletons (and applying GC
// pressure) no strong references remain inside GetIt, so the instances can
// be collected. Run: dart run tool/probe/memory_release_main.dart
import 'dart:async';

import 'package:get_it/get_it.dart';

class HoldMe {
  final int id;
  HoldMe(this.id);
  @override
  String toString() => 'HoldMe($id)';
}

Future<void> applyGcPressure() async {
  for (var i = 0; i < 4; i++) {
    final garbage = List.generate(120000, (i) => List.filled(4, i));
    garbage.length;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<void> main() async {
  final getIt = GetIt.instance;
  await getIt.reset();

  final weak = <WeakReference<Object>>[];
  for (var i = 0; i < 200; i++) {
    weak.add(_registerOne(getIt, i));
  }
  print('registered 200; alive before unregister: '
      '${weak.where((w) => w.target != null).length}');

  for (var i = 0; i < 200; i++) {
    await getIt.unregister<HoldMe>(instanceName: 'm$i');
  }

  // GC is not deterministic; run several pressure rounds and only judge once
  // the collector has had ample opportunity to reclaim every detached object.
  var alive = weak.length;
  for (var round = 0; round < 5 && alive > 0; round++) {
    await applyGcPressure();
    alive = weak.where((w) => w.target != null).length;
  }
  print('still-alive after unregister + GC pressure: $alive / 200');
  if (alive != 0) {
    throw StateError('GetIt kept $alive unregistered instances alive');
  }
}

WeakReference<HoldMe> _registerOne(GetIt getIt, int i) {
  final svc = HoldMe(i);
  final ref = WeakReference(svc);
  getIt.registerSingleton<HoldMe>(svc, instanceName: 'm$i');
  return ref;
}
