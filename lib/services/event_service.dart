import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import '../models/explore_sections.dart';
import 'auth_service.dart';

class EventService {
  static Future<Event> createEvent({
    required String token,
    required String title,
    required String description,
    required List<String> style,
    required String city,
    required String country,
    File? coverImageFile,
    File? coverVideoFile,
    File? termsPdfFile,
    bool reservationEnabled = false,
    bool requiresPhoneNumber = false,
    EventStatus status = EventStatus.published,
    EventType? eventType,
    String? customEventType,
  }) async {
    http.Response response;
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/events'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['title'] = title;
      request.fields['description'] = description;
      request.fields['style'] = jsonEncode(style);
      request.fields['city'] = city;
      request.fields['country'] = country;
      request.fields['reservationEnabled'] = reservationEnabled.toString();
      request.fields['requiresPhoneNumber'] = requiresPhoneNumber.toString();
      request.fields['status'] = status.value;
      if (eventType != null) request.fields['eventType'] = eventType.value;
      if (customEventType != null) {
        request.fields['customEventType'] = customEventType;
      }

      if (coverImageFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'coverImage',
            coverImageFile.path,
            contentType: _mediaTypeFromPath(coverImageFile.path),
          ),
        );
      }
      if (coverVideoFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'coverVideo',
            coverVideoFile.path,
            contentType: _mediaTypeFromPath(coverVideoFile.path),
          ),
        );
      }
      if (termsPdfFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'termsPdf',
            termsPdfFile.path,
            contentType: MediaType('application', 'pdf'),
          ),
        );
      }

      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );
      response = await http.Response.fromStream(streamed);
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return Event.fromJson(data['event'] as Map<String, dynamic>);
  }

  static Future<Event> updateEvent({
    required String token,
    required String eventId,
    String? title,
    String? description,
    List<String>? style,
    String? city,
    String? country,
    File? coverImageFile,
    File? coverVideoFile,
    File? termsPdfFile,
    bool removeCoverImage = false,
    bool removeCoverVideo = false,
    bool removeTermsPdf = false,
    bool? reservationEnabled,
    bool? requiresPhoneNumber,
    EventType? eventType,
    String? customEventType,
    LocationType? locationType,
    EventVisibility? visibility,
    EventStatus? status,
  }) async {
    http.Response response;
    try {
      final request = http.MultipartRequest(
        'PUT',
        Uri.parse('${ApiConfig.baseUrl}/events/$eventId'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      if (title != null) request.fields['title'] = title;
      if (description != null) request.fields['description'] = description;
      if (style != null) request.fields['style'] = jsonEncode(style);
      if (city != null) request.fields['city'] = city;
      if (country != null) request.fields['country'] = country;
      if (reservationEnabled != null) {
        request.fields['reservationEnabled'] = reservationEnabled.toString();
      }
      if (requiresPhoneNumber != null) {
        request.fields['requiresPhoneNumber'] = requiresPhoneNumber.toString();
      }
      if (eventType != null) request.fields['eventType'] = eventType.value;
      if (customEventType != null) {
        request.fields['customEventType'] = customEventType;
      }
      if (locationType != null) {
        request.fields['locationType'] = locationType.value;
      }
      if (visibility != null) request.fields['visibility'] = visibility.value;
      if (status != null) request.fields['status'] = status.value;
      if (removeCoverImage) request.fields['removeCoverImage'] = 'true';
      if (removeCoverVideo) request.fields['removeCoverVideo'] = 'true';
      if (removeTermsPdf) request.fields['removeTermsPdf'] = 'true';

      if (coverImageFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'coverImage',
            coverImageFile.path,
            contentType: _mediaTypeFromPath(coverImageFile.path),
          ),
        );
      }
      if (coverVideoFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'coverVideo',
            coverVideoFile.path,
            contentType: _mediaTypeFromPath(coverVideoFile.path),
          ),
        );
      }
      if (termsPdfFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'termsPdf',
            termsPdfFile.path,
            contentType: MediaType('application', 'pdf'),
          ),
        );
      }

      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );
      response = await http.Response.fromStream(streamed);
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return Event.fromJson(data['event'] as Map<String, dynamic>);
  }

  static Future<void> deleteEvent({
    required String token,
    required String eventId,
  }) async {
    http.Response response;
    try {
      response = await http
          .delete(
            Uri.parse('${ApiConfig.baseUrl}/events/$eventId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    if (response.statusCode >= 400) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
  }

  static Future<bool> saveEvent({
    required String token,
    required String eventId,
  }) => _saveRequest(token: token, eventId: eventId, unsave: false);

  static Future<bool> unsaveEvent({
    required String token,
    required String eventId,
  }) => _saveRequest(token: token, eventId: eventId, unsave: true);

  static Future<bool> _saveRequest({
    required String token,
    required String eventId,
    required bool unsave,
  }) async {
    http.Response response;
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/events/$eventId/save');
      final headers = {'Authorization': 'Bearer $token'};
      response = unsave
          ? await http
                .delete(uri, headers: headers)
                .timeout(const Duration(seconds: 10))
          : await http
                .post(uri, headers: headers)
                .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return data['isSaved'] as bool;
  }

  static Future<List<Event>> getMyEvents({required String token}) async {
    http.Response response;
    try {
      response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/events/my'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return (data['events'] as List<dynamic>)
        .map((e) => Event.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<Event> getEvent({
    required String token,
    required String eventId,
  }) async {
    http.Response response;
    try {
      response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/events/$eventId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return Event.fromJson(data['event'] as Map<String, dynamic>);
  }

  static Future<List<Event>> getPublicEvents({
    required String token,
    String? title,
    List<String>? cities,
    String? style,
    String? username,
    String? userId,
    DateTime? dateFrom,
    DateTime? dateTo,
    double? maxPrice,
    List<EventType>? eventTypes,
    bool savedOnly = false,
  }) async {
    final queryParams = <String, String>{
      if (title != null && title.isNotEmpty) 'title': title,
      if (cities != null && cities.isNotEmpty) 'city': cities.join(','),
      if (style != null && style.isNotEmpty) 'style': style,
      if (username != null && username.isNotEmpty) 'username': username,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (dateFrom != null) 'dateFrom': dateFrom.toUtc().toIso8601String(),
      if (dateTo != null) 'dateTo': dateTo.toUtc().toIso8601String(),
      if (maxPrice != null) 'maxPrice': maxPrice.toString(),
      if (eventTypes != null && eventTypes.isNotEmpty)
        'eventType': eventTypes.map((t) => t.value).join(','),
      if (savedOnly) 'savedOnly': 'true',
    };

    http.Response response;
    try {
      response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/events').replace(
              queryParameters: queryParams.isEmpty ? null : queryParams,
            ),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    return (data['events'] as List<dynamic>)
        .map((e) => Event.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<ExploreSections> getExploreSections({
    required String token,
  }) async {
    http.Response response;
    try {
      response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/events/explore-sections'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } on SocketException {
      throw AuthException('No se pudo conectar con el servidor');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AuthException(data['message'] as String? ?? 'Ocurrió un error');
    }
    if (data['newest'] != null) return ExploreSections.fromJson(data);

    // The newer Explore response omits this section. Keep the existing
    // storefront by sourcing recent entries from the public event list.
    final List<Event> newest;
    try {
      newest = (await getPublicEvents(token: token))
        ..sort((first, second) => second.createdAt.compareTo(first.createdAt));
    } on Exception {
      return ExploreSections.fromJson(data);
    }
    return ExploreSections.fromJson(data, fallbackNewest: newest);
  }

  static MediaType _mediaTypeFromPath(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'png' => MediaType('image', 'png'),
      'webp' => MediaType('image', 'webp'),
      'mp4' => MediaType('video', 'mp4'),
      'mov' => MediaType('video', 'quicktime'),
      'avi' => MediaType('video', 'x-msvideo'),
      _ => MediaType('image', 'jpeg'),
    };
  }
}
