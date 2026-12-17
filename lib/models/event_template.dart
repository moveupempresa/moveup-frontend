import 'event.dart';
import 'pack.dart';

class SessionTemplate {
  final String? id;
  final String name;
  final bool isUnlimitedCapacity;
  final int? capacity;
  // Set only when this session came from "Horario recurrente" (day of week
  // + time-of-day in minutes since midnight) - lets re-using the template
  // pre-fill that weekly rule instead of re-dating each session by hand.
  final int? weekday;
  final int? startTimeMinutes;
  final int? endTimeMinutes;

  const SessionTemplate({
    this.id,
    required this.name,
    required this.isUnlimitedCapacity,
    this.capacity,
    this.weekday,
    this.startTimeMinutes,
    this.endTimeMinutes,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'isUnlimitedCapacity': isUnlimitedCapacity,
    'capacity': capacity,
    'weekday': weekday,
    'startTimeMinutes': startTimeMinutes,
    'endTimeMinutes': endTimeMinutes,
  };

  factory SessionTemplate.fromJson(Map<String, dynamic> json) =>
      SessionTemplate(
        id: json['id'] as String?,
        name: json['name'] as String,
        isUnlimitedCapacity: json['isUnlimitedCapacity'] as bool,
        capacity: json['capacity'] as int?,
        weekday: json['weekday'] as int?,
        startTimeMinutes: json['startTimeMinutes'] as int?,
        endTimeMinutes: json['endTimeMinutes'] as int?,
      );
}

class PackTemplate {
  final String? id;
  final String name;
  final double price;
  final String currency;
  final PaymentType paymentType;
  final String? paymentDetails;
  final String? bizumConcept;
  final PackType packType;
  final ApprovalMode approvalMode;
  final int? maxSelectableSessions;
  final List<int> sessionIndexes;

  const PackTemplate({
    this.id,
    required this.name,
    required this.price,
    this.currency = 'EUR',
    required this.paymentType,
    this.paymentDetails,
    this.bizumConcept,
    required this.packType,
    required this.approvalMode,
    this.maxSelectableSessions,
    required this.sessionIndexes,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
    'currency': currency,
    'paymentType': paymentType.value,
    'paymentDetails': paymentDetails,
    'bizumConcept': bizumConcept,
    'packType': packType.value,
    'approvalMode': approvalMode.value,
    'maxSelectableSessions': maxSelectableSessions,
    'sessionIndexes': sessionIndexes,
  };

  factory PackTemplate.fromJson(Map<String, dynamic> json) => PackTemplate(
    id: json['id'] as String?,
    name: json['name'] as String,
    price: (json['price'] as num).toDouble(),
    currency: json['currency'] as String? ?? 'EUR',
    paymentType: PaymentType.fromValue(json['paymentType'] as String),
    paymentDetails: json['paymentDetails'] as String?,
    bizumConcept: json['bizumConcept'] as String?,
    packType: PackType.fromValue(json['packType'] as String),
    approvalMode: ApprovalMode.fromValue(json['approvalMode'] as String),
    maxSelectableSessions: json['maxSelectableSessions'] as int?,
    sessionIndexes: json['sessionIndexes'] != null
        ? (json['sessionIndexes'] as List<dynamic>).cast<int>()
        : const [],
  );
}

class EventTemplate {
  final String id;
  final String name;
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
  final bool requiresTerms;
  final List<SessionTemplate> sessionTemplates;
  final List<PackTemplate> packTemplates;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventTemplate({
    required this.id,
    required this.name,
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
    required this.requiresPhoneNumber,
    required this.requiresTerms,
    required this.sessionTemplates,
    required this.packTemplates,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toCreateJson() => {
    'name': name,
    'title': title,
    'description': description,
    'style': style,
    'eventType': eventType.value,
    'customEventType': customEventType,
    'city': city,
    'country': country,
    'locationType': locationType.value,
    'visibility': visibility.value,
    'reservationEnabled': reservationEnabled,
    'requiresPhoneNumber': requiresPhoneNumber,
    'requiresTerms': requiresTerms,
    'sessionTemplates': sessionTemplates.map((s) => s.toJson()).toList(),
    'packTemplates': packTemplates.map((p) => p.toJson()).toList(),
  };

  factory EventTemplate.fromJson(Map<String, dynamic> json) => EventTemplate(
    id: json['id'] as String,
    name: json['name'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    style: (json['style'] as List<dynamic>).cast<String>(),
    eventType: EventType.fromValue(json['eventType'] as String),
    customEventType: json['customEventType'] as String?,
    city: json['city'] as String? ?? '',
    country: json['country'] as String? ?? '',
    locationType: LocationType.fromValue(json['locationType'] as String),
    visibility: EventVisibility.fromValue(json['visibility'] as String),
    reservationEnabled: json['reservationEnabled'] as bool,
    requiresPhoneNumber: json['requiresPhoneNumber'] as bool? ?? false,
    requiresTerms: json['requiresTerms'] as bool? ?? false,
    sessionTemplates: (json['sessionTemplates'] as List<dynamic>)
        .map((s) => SessionTemplate.fromJson(s as Map<String, dynamic>))
        .toList(),
    packTemplates: (json['packTemplates'] as List<dynamic>)
        .map((p) => PackTemplate.fromJson(p as Map<String, dynamic>))
        .toList(),
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}
