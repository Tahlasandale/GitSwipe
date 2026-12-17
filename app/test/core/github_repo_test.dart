import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/models/app_settings.dart';
import 'package:gitswipe/core/models/github_repo.dart';

void main() {
  group('GitHubRepo', () {
    test('parses GitHub REST API payload and formats stars', () {
      final repo = GitHubRepo.fromJson({
        'id': 1440956372,
        'name': 'craft-anything',
        'full_name': 'storytold/craft-anything',
        'owner': {
          'login': 'storytold',
          'avatar_url': 'https://avatars.githubusercontent.com/u/76897702?v=4',
        },
        'html_url': 'https://github.com/storytold/craft-anything',
        'description': 'Understand how any software works.',
        'stargazers_count': 43800,
        'language': 'Rust',
        'updated_at': '2026-12-01T10:00:00Z',
        'default_branch': 'main',
      });

      expect(repo.id, 1440956372);
      expect(repo.name, 'craft-anything');
      expect(repo.ownerLogin, 'storytold');
      expect(repo.formattedStars, '43.8k');
      expect(repo.language, 'Rust');
      expect(repo.defaultBranch, 'main');

      final roundTrip = GitHubRepo.fromJson(repo.toJson());
      expect(roundTrip, repo);
    });

    test('handles missing optional fields safely with defaults', () {
      final repo = GitHubRepo.fromJson({
        'id': 42,
        'name': 'minimal',
      });

      expect(repo.id, 42);
      expect(repo.name, 'minimal');
      expect(repo.ownerLogin, 'unknown');
      expect(repo.defaultBranch, 'main');
      expect(repo.stargazersCount, 0);
      expect(repo.formattedStars, '0');
      expect(repo.description, isNull);
    });
  });

  group('AppSettings', () {
    test('fromJson is strictly additive and provides safe defaults', () {
      final settings = AppSettings.fromJson({
        'schemaVersion': 1,
        'unknownFutureKey': 'preserved-without-crash',
      });

      expect(settings.schemaVersion, AppSettings.currentSchemaVersion);
      expect(settings.geminiModel, AppSettings.defaultGeminiModel);
      expect(settings.animateBackground, isTrue);
      expect(settings.hapticsEnabled, isTrue);
    });

    test('round-trips custom values', () {
      const original = AppSettings(
        geminiModel: 'gemini-2.5-pro',
        animateBackground: false,
        hapticsEnabled: false,
      );
      final decoded = AppSettings.fromJson(original.toJson());
      expect(decoded, original);
    });
  });
}
