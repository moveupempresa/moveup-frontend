import 'package:flutter/services.dart';

import '../models/session.dart';

class CalendarAccessDeniedException implements Exception {}

const _calendarChannel = MethodChannel('atryum/calendar');

/// Silently inserts one calendar event per session into the device's
/// default calendar. Used both right after a reservation is confirmed and
/// later from the pack's own detail screen.
///
/// Done via native calendar APIs (MainActivity.kt / AppDelegate.swift)
/// rather than add_2_calendar's interactive add-event screen, because that
/// screen's result resolves as soon as it opens, not when the user saves
/// it - looping it per session just replaced the on-screen draft instead
/// of adding every session.
///
/// Field mapping follows the spec exactly: title is always event + session
/// name, location falls back to the event's general location when the
/// session has none, notes carry the organizer and pack name, and the link
/// points back to the event on ATRYUM when one is available.
Future<void> addSessionsToDeviceCalendar({
  required String eventTitle,
  required String eventLocation,
  required String organizerName,
  required String packName,
  required List<Session> sessions,
  String? eventUrl,
}) async {
  if (sessions.isEmpty) return;

  final events = sessions
      .map(
        (session) => {
          'title': '$eventTitle · ${session.name}',
          'description': 'Organiza $organizerName · Pack: $packName',
          'location': (session.address?.trim().isNotEmpty ?? false)
              ? session.address
              : eventLocation,
          'startMillis': session.startDatetime.millisecondsSinceEpoch,
          'endMillis': session.endDatetime.millisecondsSinceEpoch,
          'url': eventUrl,
        },
      )
      .toList();

  int addedCount;
  try {
    addedCount =
        await _calendarChannel.invokeMethod<int>('addEvents', {
          'events': events,
        }) ??
        0;
  } on PlatformException catch (e) {
    if (e.code == 'PERMISSION_DENIED') throw CalendarAccessDeniedException();
    rethrow;
  }

  if (addedCount == 0) {
    throw Exception('No se pudo añadir ningún evento al calendario');
  }
}
