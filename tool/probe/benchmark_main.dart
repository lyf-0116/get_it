// ignore_for_file: avoid_print
// Benchmark: verifies named lookup stays O(1) with ~200 registrations and
// that per-call cost is stable across batches (total time proportional to the
// number of lookups). Run: dart run tool/probe/benchmark_main.dart
import 'package:get_it/get_it.dart';

class BenchService {
  final int index;
  BenchService(this.index);
}

void main() {
  final getIt = GetIt.instance;

  for (var i = 0; i < 200; i++) {
    getIt.registerSingleton<BenchService>(
      BenchService(i),
      instanceName: 'svc_$i',
    );
  }

  const batchSize = 10000;
  final perBatchMicros = <int>[];

  // Warm up the JIT so the measured batches reflect steady-state cost.
  for (var warm = 0; warm < 8; warm++) {
    var sink = 0;
    for (var i = 0; i < batchSize; i++) {
      sink += getIt<BenchService>(instanceName: 'svc_${i % 200}').index;
    }
    if (sink < 0) throw StateError('unreachable');
  }

  for (var batch = 0; batch < 5; batch++) {
    final sw = Stopwatch()..start();
    var sink = 0;
    for (var i = 0; i < batchSize; i++) {
      sink += getIt<BenchService>(instanceName: 'svc_${i % 200}').index;
    }
    sw.stop();
    perBatchMicros.add(sw.elapsedMicroseconds);
    if (sink < 0) throw StateError('unreachable');
  }

  for (var b = 0; b < perBatchMicros.length; b++) {
    final micros = perBatchMicros[b];
    print('batch $b: $micros us total, '
        '${(micros / batchSize).toStringAsFixed(3)} us/lookup');
  }

  final avg = perBatchMicros.reduce((a, b) => a + b) /
      perBatchMicros.length /
      batchSize;
  final maxDeviation = perBatchMicros
          .map((m) => (m / batchSize - avg).abs())
          .reduce((a, b) => a > b ? a : b) /
      avg;
  print('average: ${avg.toStringAsFixed(3)} us/lookup, '
      'max relative deviation: ${(maxDeviation * 100).toStringAsFixed(1)}%');
}