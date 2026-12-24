import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'atryum_glass.dart';
import 'day_circle.dart';

enum _SessionsViewMode { list, calendar }

/// List/calendar toggle for any dated, session-like item - generic so it
/// also works for not-yet-saved session drafts (e.g. a recurring-schedule
/// preview), not just the real [Session] model.
class SessionsSection<T> extends StatefulWidget {
  final List<T> items;
  final DateTime Function(T item) startOf;
  final Widget Function(T item) cardBuilder;
  final String title;

  const SessionsSection({
    super.key,
    required this.items,
    required this.startOf,
    required this.cardBuilder,
    this.title = 'Sesiones',
  });

  @override
  State<SessionsSection<T>> createState() => SessionsSectionState<T>();
}

class SessionsSectionState<T> extends State<SessionsSection<T>> {
  _SessionsViewMode _viewMode = _SessionsViewMode.list;
  late DateTime _focusedDay = _initialFocusedDay;
  DateTime? _selectedDay;

  DateTime get _initialFocusedDay {
    if (widget.items.isEmpty) return DateTime.now();
    final sorted = [...widget.items]
      ..sort((a, b) => widget.startOf(a).compareTo(widget.startOf(b)));
    return _dayKey(widget.startOf(sorted.first));
  }

  // table_calendar requires firstDay <= focusedDay <= lastDay, so the range
  // must stretch to cover every item's date, not just a fixed window around
  // today.
  DateTime get _calendarFirstDay {
    final base = DateTime.now().subtract(const Duration(days: 365));
    if (widget.items.isEmpty) return base;
    final earliest = widget.items
        .map((i) => _dayKey(widget.startOf(i)))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return earliest.isBefore(base) ? earliest : base;
  }

  DateTime get _calendarLastDay {
    final base = DateTime.now().add(const Duration(days: 365 * 2));
    if (widget.items.isEmpty) return base;
    final latest = widget.items
        .map((i) => _dayKey(widget.startOf(i)))
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return latest.isAfter(base) ? latest : base;
  }

  // Real timestamps carry a timezone offset, so convert to local time before
  // taking the calendar day.
  DateTime _dayKey(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  // table_calendar hands back day-only values normalized to UTC; converting
  // those with .toLocal() can shift them onto the wrong calendar day, so just
  // read the y/m/d fields directly instead.
  DateTime _calendarDayKey(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Map<DateTime, List<T>> _groupByDay(List<T> items) {
    final map = <DateTime, List<T>>{};
    for (final item in items) {
      map.putIfAbsent(_dayKey(widget.startOf(item)), () => []).add(item);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              items.isEmpty
                  ? widget.title
                  : '${widget.title} (${items.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const Spacer(),
            if (items.isNotEmpty)
              AtryumGlass(context).segments(
                ToggleButtons(
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 28,
                  ),
                  isSelected: [
                    _viewMode == _SessionsViewMode.list,
                    _viewMode == _SessionsViewMode.calendar,
                  ],
                  onPressed: (index) => setState(() {
                    _viewMode = index == 0
                        ? _SessionsViewMode.list
                        : _SessionsViewMode.calendar;
                  }),
                  children: const [
                    Icon(Icons.view_list_outlined, size: 16),
                    Icon(Icons.calendar_month_outlined, size: 16),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text(
            'Sin sesiones',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
              fontStyle: FontStyle.italic,
            ),
          )
        else if (_viewMode == _SessionsViewMode.list)
          _buildList(items)
        else
          _buildCalendar(context, items),
      ],
    );
  }

  Widget _buildList(List<T> items) {
    if (items.length > 3) {
      return Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('Ver sesiones'),
          children: items.map(widget.cardBuilder).toList(),
        ),
      );
    }
    return Column(children: items.map(widget.cardBuilder).toList());
  }

  Widget _buildCalendar(BuildContext context, List<T> items) {
    final itemsByDay = _groupByDay(items);
    final selectedDay = _selectedDay ?? _calendarDayKey(_focusedDay);
    final selectedItems = itemsByDay[selectedDay] ?? const [];

    return Column(
      children: [
        TableCalendar<T>(
          firstDay: _calendarFirstDay,
          lastDay: _calendarLastDay,
          focusedDay: _focusedDay,
          locale: 'es_ES',
          startingDayOfWeek: StartingDayOfWeek.monday,
          selectedDayPredicate: (day) =>
              isSameDay(_selectedDay ?? _focusedDay, day),
          eventLoader: (day) => itemsByDay[_calendarDayKey(day)] ?? const [],
          onDaySelected: (selected, focused) {
            setState(() {
              _selectedDay = _calendarDayKey(selected);
              _focusedDay = focused;
            });
          },
          onPageChanged: (focused) => _focusedDay = focused,
          calendarStyle: CalendarStyle(
            // A defaultBuilder below already circles the number for days
            // with sessions - markersMaxCount: 0 stops the package from
            // also drawing its own default dot underneath it.
            markersMaxCount: 0,
            selectedDecoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
            todayDecoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
          ),
          calendarBuilders: CalendarBuilders<T>(
            defaultBuilder: (context, day, focusedDay) {
              final dayItems = itemsByDay[_calendarDayKey(day)] ?? const [];
              if (dayItems.isEmpty) return null;
              return Center(
                child: DayCircle(
                  day: day.day,
                  colors: [Theme.of(context).colorScheme.primary],
                ),
              );
            },
          ),
          headerStyle: const HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
          ),
        ),
        const SizedBox(height: 12),
        if (selectedItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Sin sesiones este día',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          )
        else
          Column(children: selectedItems.map(widget.cardBuilder).toList()),
      ],
    );
  }
}
