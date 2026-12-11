import 'event_settings.dart';

/// Baza karata jednog događaja.
class EventDb {
  const EventDb({
    required this.id,
    required this.orgId,
    required this.name,
    this.venue = '',
    this.description = '',
    this.eventDate = '',
    this.settings = const EventSettings(),
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;

  /// Firma kojoj baza pripada.
  final String orgId;
  final String name;
  final String venue;
  final String description;

  /// Datum događaja u obliku GGGG-MM-DD (može biti prazno).
  final String eventDate;
  final EventSettings settings;
  final DateTime createdAt;
  final DateTime updatedAt;

  EventDb copyWith({
    String? name,
    String? venue,
    String? description,
    String? eventDate,
    EventSettings? settings,
    DateTime? updatedAt,
  }) {
    return EventDb(
      id: id,
      orgId: orgId,
      name: name ?? this.name,
      venue: venue ?? this.venue,
      description: description ?? this.description,
      eventDate: eventDate ?? this.eventDate,
      settings: settings ?? this.settings,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orgId': orgId,
        'name': name,
        'venue': venue,
        'description': description,
        'eventDate': eventDate,
        'settings': settings.toJson(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory EventDb.fromJson(Map<String, dynamic> json) {
    final settings = json['settings'];
    return EventDb(
      id: json['id'] as String,
      orgId: json['orgId'] as String,
      name: json['name'] as String,
      venue: (json['venue'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      eventDate: (json['eventDate'] as String?) ?? '',
      settings: settings is Map<String, dynamic>
          ? EventSettings.fromJson(settings)
          : const EventSettings(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

/// Brojke jedne baze (računaju se iz karata i istorije).
class EventStats {
  const EventStats({
    required this.total,
    required this.used,
    required this.blocked,
    required this.invalidScans,
    required this.totalScans,
  });

  final int total;
  final int used;
  final int blocked;
  final int invalidScans;
  final int totalScans;

  int get remaining => total - used - blocked;
  double get progress => total == 0 ? 0 : used / total;
  int get percent => (progress * 100).round();
}
