import 'package:flutter/foundation.dart';

@immutable
class AppSettings {
  static const int currentSchemaVersion = 1;
  static const String defaultGeminiModel = 'gemini-2.5-flash';

  const AppSettings({
    this.schemaVersion = currentSchemaVersion,
    this.geminiModel = defaultGeminiModel,
    this.animateBackground = true,
    this.hapticsEnabled = true,
  });

  final int schemaVersion;
  final String geminiModel;
  final bool animateBackground;
  final bool hapticsEnabled;

  AppSettings copyWith({
    int? schemaVersion,
    String? geminiModel,
    bool? animateBackground,
    bool? hapticsEnabled,
  }) {
    return AppSettings(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      geminiModel: geminiModel ?? this.geminiModel,
      animateBackground: animateBackground ?? this.animateBackground,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final model = json['geminiModel'] as String?;
    return AppSettings(
      schemaVersion:
          (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion,
      geminiModel:
          (model != null && model.trim().isNotEmpty) ? model.trim() : defaultGeminiModel,
      animateBackground: json['animateBackground'] is bool
          ? json['animateBackground'] as bool
          : true,
      hapticsEnabled: json['hapticsEnabled'] is bool
          ? json['hapticsEnabled'] as bool
          : true,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'geminiModel': geminiModel,
        'animateBackground': animateBackground,
        'hapticsEnabled': hapticsEnabled,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.schemaVersion == schemaVersion &&
        other.geminiModel == geminiModel &&
        other.animateBackground == animateBackground &&
        other.hapticsEnabled == hapticsEnabled;
  }

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        geminiModel,
        animateBackground,
        hapticsEnabled,
      );
}
