import 'contact_info.dart';
import 'pack.dart';
import 'session.dart';

enum EventType {
  classEvent('class', 'Clase'),
  workshop('workshop', 'Workshop'),
  intensive('intensive', 'Intensivo'),
  training('training', 'Entrenamiento'),
  formation('formation', 'Formación'),
  casting('casting', 'Casting'),
  competition('competition', 'Competición'),
  battle('battle', 'Battle'),
  party('party', 'Fiesta'),
  specialEvent('special_event', 'Evento especial'),
  other('other', 'Otro');

  const EventType(this.value, this.label);
  final String value;
  final String label;

  static EventType fromValue(String value) =>
      EventType.values.firstWhere((e) => e.value == value);
}

enum LocationType {
  presential('presential', 'Presencial'),
  online('online', 'Online');

  const LocationType(this.value, this.label);
  final String value;
  final String label;

  static LocationType fromValue(String value) =>
      LocationType.values.firstWhere((e) => e.value == value);
}

enum EventVisibility {
  public('public', 'Público'),
  private('private', 'Privado');

  const EventVisibility(this.value, this.label);
  final String value;
  final String label;

  static EventVisibility fromValue(String value) =>
      EventVisibility.values.firstWhere((e) => e.value == value);
}

enum EventStatus {
  draft('draft', 'Borrador'),
  published('published', 'Publicado'),
  unpublished('unpublished', 'No publicado'),
  cancelled('cancelled', 'Cancelado'),
  archived('archived', 'Archivado');

  const EventStatus(this.value, this.label);
  final String value;
  final String label;

  static EventStatus fromValue(String value) =>
      EventStatus.values.firstWhere((e) => e.value == value);
}

class Event {
  final String id;
  final String ownerUserId;
  final String title;
  final String description;
  final List<String> style;
  final EventType eventType;
  final String? customEventType;
  final String city;
  final String country;
  final LocationType locationType;
  final EventVisibility visibility;
  final bool reservationEnabled;
  final bool requiresPhoneNumber;
  final String? coverImageUrl;
  final String? coverVideoUrl;
  final String? termsUrl;
  final EventStatus status;
  final DateTime? publishedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Session>? sessions;
  final List<Pack>? packs;
  final String ownerUsername;
  final String ownerDisplayName;
  final ContactInfo? creatorContact;
  final bool isSaved;

  const Event({
    required this.id,
    required this.ownerUserId,
    required this.title,
    required this.description,
    required this.style,
    required this.eventType,
    this.customEventType,
    required this.city,
    required this.country,
    required this.locationType,
    required this.visibility,
    required this.reservationEnabled,
    this.requiresPhoneNumber = false,
    this.coverImageUrl,
    this.coverVideoUrl,
    this.termsUrl,
    required this.status,
    this.publishedAt,
    required this.createdAt,
    required this.updatedAt,
    this.sessions,
    this.packs,
    this.ownerUsername = '',
    this.ownerDisplayName = '',
    this.creatorContact,
    this.isSaved = false,
  });

  String get organizerName =>
      ownerDisplayName.isNotEmpty ? ownerDisplayName : ownerUsername;

  /// Past once every session has already ended. An event with no sessions
  /// attached (not loaded, or genuinely none yet) is never considered past.
  bool get isPast {
    final list = sessions;
    if (list == null || list.isEmpty) return false;
    final now = DateTime.now();
    return list.every((s) => s.endDatetime.isBefore(now));
  }

  /// A single representative thumbnail URL for contexts that can't show the
  /// full image+video carousel (small cards, etc.) - prefers the image.
  String? get primaryCoverUrl => coverImageUrl ?? coverVideoUrl;

  String get eventTypeLabel =>
      eventType == EventType.other && (customEventType ?? '').isNotEmpty
      ? customEventType!
      : eventType.label;

  factory Event.fromJson(Map<String, dynamic> json) => Event(
    id: json['id'] as String,
    ownerUserId: json['ownerUserId'] as String,
    title: json['title'] as String,
    description: json['description'] as String,
    style: (json['style'] as List<dynamic>).cast<String>(),
    eventType: EventType.fromValue(json['eventType'] as String),
    customEventType: json['customEventType'] as String?,
    city: json['city'] as String,
    country: json['country'] as String,
    locationType: LocationType.fromValue(json['locationType'] as String),
    visibility: EventVisibility.fromValue(json['visibility'] as String),
    reservationEnabled: json['reservationEnabled'] as bool,
    requiresPhoneNumber: json['requiresPhoneNumber'] as bool? ?? false,
    coverImageUrl: json['coverImageUrl'] as String?,
    coverVideoUrl: json['coverVideoUrl'] as String?,
    termsUrl: json['termsUrl'] as String?,
    status: EventStatus.fromValue(json['status'] as String),
    publishedAt: json['publishedAt'] != null
        ? DateTime.parse(json['publishedAt'] as String)
        : null,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    sessions: json['sessions'] != null
        ? (json['sessions'] as List<dynamic>)
              .map((s) => Session.fromJson(s as Map<String, dynamic>))
              .toList()
        : null,
    packs: json['packs'] != null
        ? (json['packs'] as List<dynamic>)
              .map((p) => Pack.fromJson(p as Map<String, dynamic>))
              .toList()
        : null,
    ownerUsername: json['ownerUsername'] as String? ?? '',
    ownerDisplayName: json['ownerDisplayName'] as String? ?? '',
    creatorContact: json['creatorContact'] != null
        ? ContactInfo.fromJson(json['creatorContact'] as Map<String, dynamic>)
        : null,
    isSaved: json['isSaved'] as bool? ?? false,
  );
}
