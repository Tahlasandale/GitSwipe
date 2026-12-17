import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/storage/secret_store.dart';

void main() {
  test('InMemorySecretStore reads, writes, deletes and clears secrets',
      () async {
    final store = InMemorySecretStore();
    expect(await store.read(SecretKeys.githubToken), isNull);

    await store.write(SecretKeys.githubToken, 'ghp_secret123');
    await store.write(SecretKeys.geminiApiKey, 'AIzaSyTest');
    expect(await store.read(SecretKeys.githubToken), 'ghp_secret123');
    expect(await store.read(SecretKeys.geminiApiKey), 'AIzaSyTest');

    await store.delete(SecretKeys.githubToken);
    expect(await store.read(SecretKeys.githubToken), isNull);
    expect(await store.read(SecretKeys.geminiApiKey), 'AIzaSyTest');

    await store.deleteAll();
    expect(await store.read(SecretKeys.geminiApiKey), isNull);
  });
}
