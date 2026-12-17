import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';

void main() {
  late Directory tempDir;
  late AtomicFileJsonStore store;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('gitswipe_store_test_');
    store = AtomicFileJsonStore(tempDir);
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('writes atomically, preserves .prev.json, and recovers on corruption',
      () async {
    await store.writeMap('vault', {
      'schemaVersion': 1,
      'items': [
        {'id': 1, 'name': 'alpha'},
      ],
    });

    await store.writeMap('vault', {
      'schemaVersion': 1,
      'items': [
        {'id': 1, 'name': 'alpha'},
        {'id': 2, 'name': 'beta'},
      ],
    });

    final prevFile = File('${tempDir.path}/vault.prev.json');
    expect(prevFile.existsSync(), isTrue);

    // Corrupt main file
    final mainFile = File('${tempDir.path}/vault.json');
    mainFile.writeAsStringSync('{corrupt json');

    final recovered = await store.readMap('vault');
    expect(recovered, isNotNull);
    expect((recovered!['items'] as List).length, 1);
    expect((recovered['items'] as List).first['name'], 'alpha');
  });

  test('Anti-Wipe Shield blocks empty list overwrite unless explicitly allowed',
      () async {
    await store.writeMap(
      'vault',
      {
        'schemaVersion': 1,
        'items': [
          {'id': 1, 'name': 'keep-me'},
        ],
      },
      nonEmptyListField: 'items',
    );

    final blocked = await store.writeMap(
      'vault',
      {
        'schemaVersion': 1,
        'items': <Map<String, dynamic>>[],
      },
      nonEmptyListField: 'items',
      allowEmptyOverwrite: false,
    );
    expect(blocked, isFalse);

    final afterBlocked = await store.readMap('vault');
    expect((afterBlocked!['items'] as List).length, 1);

    final allowed = await store.writeMap(
      'vault',
      {
        'schemaVersion': 1,
        'items': <Map<String, dynamic>>[],
      },
      nonEmptyListField: 'items',
      allowEmptyOverwrite: true,
    );
    expect(allowed, isTrue);

    final afterAllowed = await store.readMap('vault');
    expect((afterAllowed!['items'] as List), isEmpty);
  });

  test('handles 25 concurrent mutations cleanly via serialized queue',
      () async {
    final futures = <Future<bool>>[];
    for (var i = 1; i <= 25; i++) {
      futures.add(
        store.writeMap('counter', {
          'schemaVersion': 1,
          'value': i,
        }),
      );
    }

    final results = await Future.wait(futures);
    expect(results.every((r) => r), isTrue);

    final finalData = await store.readMap('counter');
    expect(finalData, isNotNull);
    expect(finalData!['value'], 25);
    expect(File('${tempDir.path}/counter.tmp').existsSync(), isFalse);
  });
}
