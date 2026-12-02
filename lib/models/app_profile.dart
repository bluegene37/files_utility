// class AppProfile {
//   final String id;
//   final String name;
//   final String description;
//
//   AppProfile({required this.id, required this.name, this.description = ''});
//
//   Map<String, dynamic> toJson() {
//     return {'id': id, 'name': name, 'description': description};
//   }
//
//   factory AppProfile.fromJson(Map<String, dynamic> json) {
//     return AppProfile(
//       id: json['id'] as String? ?? 'default',
//       name: json['name'] as String? ?? 'Default Profile',
//       description: json['description'] as String? ?? '',
//     );
//   }
// }

// Gene - Dec, 3, 2026: Add pin state and timestamps to AppProfile for sorting and tracking last use
class AppProfile {
  final String id;
  final String name;
  final String description;
  final bool isPinned;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AppProfile({
    required this.id,
    required this.name,
    this.description = '',
    this.isPinned = false,
    this.lastUsedAt,
    this.createdAt,
    this.updatedAt,
  });

  AppProfile copyWith({
    String? id,
    String? name,
    String? description,
    bool? isPinned,
    DateTime? lastUsedAt,
    bool clearLastUsedAt = false,
    DateTime? createdAt,
    bool clearCreatedAt = false,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return AppProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      isPinned: isPinned ?? this.isPinned,
      lastUsedAt: clearLastUsedAt ? null : (lastUsedAt ?? this.lastUsedAt),
      createdAt: clearCreatedAt ? null : (createdAt ?? this.createdAt),
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'isPinned': isPinned,
      if (lastUsedAt != null)
        'lastUsedAt': lastUsedAt!.toUtc().toIso8601String(),
      if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  static bool _parseBool(dynamic raw) {
    if (raw is bool) return raw;
    if (raw is int) return raw != 0;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  factory AppProfile.fromJson(Map<String, dynamic> json) {
    return AppProfile(
      id: json['id'] as String? ?? 'default',
      name: json['name'] as String? ?? 'Default Profile',
      description: json['description'] as String? ?? '',
      isPinned: _parseBool(json['isPinned'] ?? json['is_pinned']),
      lastUsedAt: _parseDate(json['lastUsedAt'] ?? json['last_used_at']),
      createdAt: _parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: _parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }
}
