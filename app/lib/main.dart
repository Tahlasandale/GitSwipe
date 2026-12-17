import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/app.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';
import 'package:gitswipe/core/storage/secret_store.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final docsDir = await getApplicationDocumentsDirectory();
  final jsonStore = AtomicFileJsonStore(docsDir);
  final secretStore = SecureSecretStore();

  runApp(
    ProviderScope(
      overrides: [
        jsonStoreProvider.overrideWithValue(jsonStore),
        secretStoreProvider.overrideWithValue(secretStore),
      ],
      child: const GitSwipeApp(),
    ),
  );
}
