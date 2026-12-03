// lib/data/models/user_profile.dart

class UserProfile {
  final String id;
  final String? username;
  final String? displayName;
  final String level;
  final int dailyGoal;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    this.username,
    this.displayName,
    required this.level,
    required this.dailyGoal,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      username: json['username'] as String?,
      displayName: json['display_name'] as String?,
      level: json['level'] as String,
      dailyGoal: json['daily_goal'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (displayName != null) 'display_name': displayName,
        'level': level,
        'daily_goal': dailyGoal,
      };

  String get firstName => displayName?.split(' ').first ?? 'Kullanıcı';

  UserProfile copyWith({
    String? displayName,
    String? level,
    int? dailyGoal,
  }) {
    return UserProfile(
      id: id,
      username: username,
      displayName: displayName ?? this.displayName,
      level: level ?? this.level,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is UserProfile && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
