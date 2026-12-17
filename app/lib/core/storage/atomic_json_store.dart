import 'dart:async';
import 'dart:convert';
import 'dart:io';

abstract class JsonStore {
  Future<Map<String, dynamic>?> readMap(String key);

  /// Returns `false` if blocked by the Anti-Wipe Shield.
  Future<bool> writeMap(
    String key,
    Map<String, dynamic> data, {
    bool allowEmptyOverwrite = false,
    String? nonEmptyListField,
  });

  Future<void> delete(String key);
}

class AtomicFileJsonStore implements JsonStore {
  AtomicFileJsonStore(this._baseDir);

  final Directory _baseDir;
  final Map<String, Future<void>> _queues = {};

  File _mainFile(String key) => File('${_baseDir.path}/$key.json');
  File _prevFile(String key) => File('${_baseDir.path}/$key.prev.json');
  File _tmpFile(String key) => File('${_baseDir.path}/$key.tmp');

  Future<T> _enqueue<T>(String key, Future<T> Function() action) {
    final previous = _queues[key] ?? Future<void>.value();
    final completer = Completer<T>();
    _queues[key] = previous.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<Map<String, dynamic>?> _tryParseFile(File file) async {
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> readMap(String key) {
    return _enqueue(key, () async {
      final main = await _tryParseFile(_mainFile(key));
      if (main != null) return main;
      return _tryParseFile(_prevFile(key));
    });
  }

  @override
  Future<bool> writeMap(
    String key,
    Map<String, dynamic> data, {
    bool allowEmptyOverwrite = false,
    String? nonEmptyListField,
  }) {
    return _enqueue(key, () async {
      if (!await _baseDir.exists()) {
        await _baseDir.create(recursive: true);
      }

      final mainFile = _mainFile(key);

      // Anti-Wipe Shield
      if (nonEmptyListField != null && !allowEmptyOverwrite) {
        final incomingList = data[nonEmptyListField];
        if (incomingList is List && incomingList.isEmpty) {
          final existing = await _tryParseFile(mainFile);
          final existingList = existing?[nonEmptyListField];
          if (existingList is List && existingList.isNotEmpty) {
            return false;
          }
        }
      }

      // Backup current valid file to .prev.json
      final existingValid = await _tryParseFile(mainFile);
      if (existingValid != null && await mainFile.exists()) {
        await mainFile.copy(_prevFile(key).path);
      }

      // Atomic write via .tmp + flush + rename
      final tmpFile = _tmpFile(key);
      final encoded = const JsonEncoder.withIndent('  ').convert(data);
      await tmpFile.writeAsString(encoded, flush: true);
      await tmpFile.rename(mainFile.path);
      return true;
    });
  }

  @override
  Future<void> delete(String key) {
    return _enqueue(key, () async {
      for (final file in [_mainFile(key), _prevFile(key), _tmpFile(key)]) {
        if (await file.exists()) {
          await file.delete();
        }
      }
    });
  }
}

class InMemoryJsonStore implements JsonStore {
  final Map<String, Map<String, dynamic>> _data = {};

  @override
  Future<Map<String, dynamic>?> readMap(String key) async {
    final existing = _data[key];
    if (existing == null) return null;
    return jsonDecode(jsonEncode(existing)) as Map<String, dynamic>;
  }

  @override
  Future<bool> writeMap(
    String key,
    Map<String, dynamic> data, {
    bool allowEmptyOverwrite = false,
    String? nonEmptyListField,
  }) async {
    if (nonEmptyListField != null && !allowEmptyOverwrite) {
      final incomingList = data[nonEmptyListField];
      if (incomingList is List && incomingList.isEmpty) {
        final existingList = _data[key]?[nonEmptyListField];
        if (existingList is List && existingList.isNotEmpty) {
          return false;
        }
      }
    }
    _data[key] = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
    return true;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
