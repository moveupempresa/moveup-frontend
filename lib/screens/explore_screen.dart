import 'dart:async';

import 'package:flutter/material.dart';

import '../models/event.dart';
import '../models/explore_sections.dart';
import '../models/popular_profile.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/user_service.dart';
import '../widgets/event_card.dart';
import '../widgets/event_mini_card.dart';
import '../widgets/following_profile_card.dart';
import '../widgets/notification_bell_button.dart';
import '../widgets/profile_mini_card.dart';
import '../widgets/style_category_picker.dart';
import 'event_detail_screen.dart';
import 'public_profile_screen.dart';

const _carouselKeys = ['city', 'style', 'price', 'date', 'eventType'];

enum _DatePickMode { single, range }

enum _ExploreMode { events, users }

class ExploreScreen extends StatefulWidget {
  final String token;
  final String currentUserId;
  final bool hasUnreadNotifications;
  final VoidCallback onNotificationsTap;

  const ExploreScreen({
    super.key,
    required this.token,
    required this.currentUserId,
    required this.hasUnreadNotifications,
    required this.onNotificationsTap,
  });

  @override
  ExploreScreenState createState() => ExploreScreenState();
}

class ExploreScreenState extends State<ExploreScreen> {
  _ExploreMode _mode = _ExploreMode.events;

  final _searchController = TextEditingController();

  List<Event>? _events;
  bool _loading = false;
  String? _error;

  ExploreSections? _sections;
  bool _loadingSections = false;
  String? _sectionsError;

  // Which filter's inline picker/input is expanded below the carousel
  // ('eventType', 'city', 'style', 'price') - date opens the native date
  // picker instead. None of them touch the search field, which is always a
  // plain title search.
  String? _expandedPicker;
  final _filterInputController = TextEditingController();
  // Selection state for the 'style' picker only - unlike price, it's
  // chips (the same catalog event_form_screen uses), not free text.
  final _selectedStyles = <String>{};

  String? _searchTitle;
  // Cities already applied to the search, plus the working set shown (and
  // still editable - add/remove) in the picker before "Aplicar" commits it -
  // same two-set pattern as style/eventType, so adding Madrid never silently
  // drops Barcelona.
  final _filterCities = <String>{};
  final _selectedCities = <String>{};
  String? _filterStyle;
  DateTime? _filterDateFrom;
  DateTime? _filterDateTo;
  double? _filterMaxPrice;
  final _filterEventTypes = <EventType>{};
  // Event-type chips only apply the Set above (and reload) once this is
  // pressed - matches the style picker's "pick several, then Aplicar" flow.
  final _selectedEventTypes = <EventType>{};

  bool get _hasFilterValues =>
      _filterCities.isNotEmpty ||
      _filterStyle != null ||
      _filterDateFrom != null ||
      _filterMaxPrice != null ||
      _filterEventTypes.isNotEmpty;

  bool get _isSearching => _hasFilterValues || _searchTitle != null;

  final _userSearchController = TextEditingController();
  List<PopularProfile>? _userSearchResults;
  bool _loadingUserSearch = false;
  String? _userSearchError;
  Timer? _userSearchDebounce;

  @override
  void initState() {
    super.initState();
    _loadSections();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterInputController.dispose();
    _userSearchController.dispose();
    _userSearchDebounce?.cancel();
    super.dispose();
  }

  void _onUserSearchChanged(String query) {
    _userSearchDebounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _userSearchResults = null;
        _loadingUserSearch = false;
        _userSearchError = null;
      });
      return;
    }
    _userSearchDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _searchUsers(trimmed),
    );
  }

  Future<void> _searchUsers(String query) async {
    setState(() {
      _loadingUserSearch = true;
      _userSearchError = null;
    });
    try {
      final results = await UserService.searchProfiles(
        token: widget.token,
        query: query,
      );
      if (mounted) setState(() => _userSearchResults = results);
    } catch (e) {
      if (mounted) setState(() => _userSearchError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingUserSearch = false);
    }
  }

  Future<void> _toggleFavorite(PopularProfile profile) async {
    try {
      final isFavorite = profile.isFavorite
          ? await UserService.removeFavorite(
              token: widget.token,
              userId: profile.userId,
            )
          : await UserService.addFavorite(
              token: widget.token,
              userId: profile.userId,
            );
      if (!mounted) return;
      setState(() {
        _userSearchResults = _userSearchResults
            ?.map(
              (p) => p.userId == profile.userId
                  ? p.copyWith(isFavorite: isFavorite)
                  : p,
            )
            .toList();
      });
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _loadEvents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await EventService.getPublicEvents(
        token: widget.token,
        title: _searchTitle,
        cities: _filterCities.isEmpty ? null : _filterCities.toList(),
        style: _filterStyle,
        dateFrom: _filterDateFrom,
        // Include the whole last day of the range, not just its midnight.
        dateTo: _filterDateTo?.add(
          const Duration(hours: 23, minutes: 59, seconds: 59),
        ),
        maxPrice: _filterMaxPrice,
        eventTypes: _filterEventTypes.isEmpty ? null : _filterEventTypes.toList(),
      );
      if (mounted) setState(() => _events = events);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void refreshEvents() {
    _loadSections();
    if (_events != null) _loadEvents();
  }

  Future<void> _loadSections() async {
    setState(() {
      _loadingSections = true;
      _sectionsError = null;
    });
    try {
      final sections = await EventService.getExploreSections(
        token: widget.token,
      );
      if (mounted) setState(() => _sections = sections);
    } catch (e) {
      if (mounted) setState(() => _sectionsError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingSections = false);
    }
  }

  String _filterLabel(String key) => switch (key) {
    'city' => 'Ciudad',
    'style' => 'Estilo',
    'price' => 'Precio',
    'date' => 'Fecha',
    'eventType' => 'Tipo de evento',
    _ => key,
  };

  // Formatted for the carousel "has value" indicator and the chips summary.
  String? _filterValue(String key) => switch (key) {
    'city' => _filterCities.isEmpty ? null : _filterCities.join(', '),
    'style' => _filterStyle,
    'price' =>
      _filterMaxPrice != null
          ? '${_filterMaxPrice!.toStringAsFixed(0)} €'
          : null,
    'date' => _dateFilterLabel(),
    'eventType' => _filterEventTypes.isEmpty
        ? null
        : _filterEventTypes.map((t) => t.label).join(', '),
    _ => null,
  };

  String _formatDay(DateTime d) => '${d.day}/${d.month}/${d.year}';

  String? _dateFilterLabel() {
    if (_filterDateFrom == null) return null;
    if (_filterDateTo == null) return 'Desde ${_formatDay(_filterDateFrom!)}';
    return '${_formatDay(_filterDateFrom!)} - ${_formatDay(_filterDateTo!)}';
  }

  // Raw current value for a text filter, used to prefill its inline input.
  String? _rawValueFor(String key) => switch (key) {
    'price' => _filterMaxPrice?.toStringAsFixed(0),
    _ => null,
  };

  String _hintFor(String key) => switch (key) {
    'price' => 'Precio máximo (ej: 30)',
    _ => '',
  };

  // Mirrors the backend's own tokenizing of the style filter (eventController
  // splits on the same separators) so reopening the picker after applying a
  // filter re-selects the right chips.
  Set<String> _styleTokens(String? value) => value == null || value.isEmpty
      ? {}
      : value
            .split(RegExp(r'[,#\s]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet();

  void _submitSearch(String value) {
    setState(() => _searchTitle = value.trim().isEmpty ? null : value.trim());
    _loadEvents();
  }

  void _clearTitleSearch() {
    setState(() {
      _searchController.clear();
      _searchTitle = null;
    });
    _loadEvents();
  }

  // City/style/price each expand an inline input below the carousel,
  // instead of repurposing the search field - typing the search first and
  // applying filters after is the whole point of keeping them separate.
  void _toggleTextFilterPicker(String key) {
    setState(() {
      if (_expandedPicker == key) {
        _expandedPicker = null;
        return;
      }
      _expandedPicker = key;
      if (key == 'style') {
        _selectedStyles
          ..clear()
          ..addAll(_styleTokens(_filterStyle));
        return;
      }
      if (key == 'city') {
        _selectedCities
          ..clear()
          ..addAll(_filterCities);
        _filterInputController.clear();
        return;
      }
      _filterInputController.text = _rawValueFor(key) ?? '';
      _filterInputController.selection = TextSelection.collapsed(
        offset: _filterInputController.text.length,
      );
    });
  }

  void _applyTextFilter(String key) {
    final value = _filterInputController.text.trim();
    setState(() {
      switch (key) {
        case 'price':
          _filterMaxPrice = value.isEmpty
              ? null
              : double.tryParse(value.replaceAll(',', '.'));
      }
      _expandedPicker = null;
    });
    _loadEvents();
  }

  void _addCityChip() {
    final value = _filterInputController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _selectedCities.add(value);
      _filterInputController.clear();
    });
  }

  void _removeCityChip(String city) {
    setState(() => _selectedCities.remove(city));
  }

  void _applyCityFilter() {
    setState(() {
      _filterCities
        ..clear()
        ..addAll(_selectedCities);
      _expandedPicker = null;
    });
    _loadEvents();
  }

  void _toggleStyleChip(String style) {
    setState(() {
      if (!_selectedStyles.remove(style)) _selectedStyles.add(style);
    });
  }

  void _applyStyleFilter() {
    setState(() {
      _filterStyle = _selectedStyles.isEmpty ? null : _selectedStyles.join(', ');
      _expandedPicker = null;
    });
    _loadEvents();
  }

  Future<void> _pickDateFilter() async {
    setState(() => _expandedPicker = null);
    final mode = await showDialog<_DatePickMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Filtrar por fecha'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_DatePickMode.single),
            child: const Text('Un día concreto'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_DatePickMode.range),
            child: const Text('Rango de fechas'),
          ),
        ],
      ),
    );
    if (mode == _DatePickMode.single) {
      await _pickSingleDate();
    } else if (mode == _DatePickMode.range) {
      await _pickDateRange();
    }
  }

  Future<void> _pickSingleDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDateFrom ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _filterDateFrom = picked;
        _filterDateTo = null;
      });
      _loadEvents();
    }
  }

  Future<void> _pickDateRange() async {
    final initialRange = _filterDateFrom != null && _filterDateTo != null
        ? DateTimeRange(start: _filterDateFrom!, end: _filterDateTo!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: initialRange,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _filterDateFrom = picked.start;
        _filterDateTo = picked.end;
      });
      _loadEvents();
    }
  }

  void _toggleEventTypePicker() {
    setState(() {
      if (_expandedPicker == 'eventType') {
        _expandedPicker = null;
        return;
      }
      _expandedPicker = 'eventType';
      _selectedEventTypes
        ..clear()
        ..addAll(_filterEventTypes);
    });
  }

  void _toggleEventTypeChip(EventType type) {
    setState(() {
      if (!_selectedEventTypes.remove(type)) _selectedEventTypes.add(type);
    });
  }

  void _applyEventTypeFilter() {
    setState(() {
      _filterEventTypes
        ..clear()
        ..addAll(_selectedEventTypes);
      _expandedPicker = null;
    });
    _loadEvents();
  }

  void _onFilterChipTapped(String key) {
    switch (key) {
      case 'date':
        _pickDateFilter();
      case 'eventType':
        _toggleEventTypePicker();
      default:
        _toggleTextFilterPicker(key);
    }
  }

  void _clearFilter(String key) {
    setState(() {
      switch (key) {
        case 'city':
          _filterCities.clear();
          _selectedCities.clear();
        case 'style':
          _filterStyle = null;
          _selectedStyles.clear();
        case 'date':
          _filterDateFrom = null;
          _filterDateTo = null;
        case 'price':
          _filterMaxPrice = null;
        case 'eventType':
          _filterEventTypes.clear();
          _selectedEventTypes.clear();
      }
    });
    _loadEvents();
  }

  void _clearAllFilters() {
    setState(() {
      _filterCities.clear();
      _selectedCities.clear();
      _filterStyle = null;
      _selectedStyles.clear();
      _filterDateFrom = null;
      _filterDateTo = null;
      _filterMaxPrice = null;
      _filterEventTypes.clear();
      _selectedEventTypes.clear();
      _expandedPicker = null;
    });
    _loadEvents();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Explorar'),
        actions: [
          NotificationBellButton(
            hasUnread: widget.hasUnreadNotifications,
            onTap: widget.onNotificationsTap,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<_ExploreMode>(
              segments: const [
                ButtonSegment(
                  value: _ExploreMode.events,
                  label: Text('Eventos'),
                  icon: Icon(Icons.event_outlined),
                ),
                ButtonSegment(
                  value: _ExploreMode.users,
                  label: Text('Usuarios'),
                  icon: Icon(Icons.people_outline),
                ),
              ],
              selected: {_mode},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  setState(() => _mode = selection.first),
            ),
          ),
          Expanded(
            child: _mode == _ExploreMode.events
                ? _buildEventsMode(context)
                : _buildUsersMode(context),
          ),
        ],
      ),
    );
  }

  Widget _buildEventsMode(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Buscar eventos por nombre',
              prefixIcon: IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Buscar',
                onPressed: () => _submitSearch(_searchController.text),
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _clearTitleSearch,
                    )
                  : null,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: _submitSearch,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _buildFilterCarousel(context),
        ),
        if (_expandedPicker == 'eventType') _buildEventTypeChips(context),
        if (_expandedPicker == 'city' ||
            _expandedPicker == 'style' ||
            _expandedPicker == 'price')
          _buildTextFilterInput(context, _expandedPicker!),
        if (_hasFilterValues) _buildActiveFilterChips(context),
        const SizedBox(height: 12),
        Expanded(
          child: _isSearching
              ? RefreshIndicator(
                  onRefresh: _loadEvents,
                  child: _buildBody(context),
                )
              : RefreshIndicator(
                  onRefresh: _loadSections,
                  child: _buildSections(context),
                ),
        ),
      ],
    );
  }

  Widget _buildUsersMode(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _userSearchController,
            decoration: InputDecoration(
              hintText: 'Buscar usuarios',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _userSearchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _userSearchController.clear();
                        _onUserSearchChanged('');
                      },
                    )
                  : null,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (value) {
              setState(() {});
              _onUserSearchChanged(value);
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: _buildUserSearchBody(context)),
      ],
    );
  }

  Widget _buildUserSearchBody(BuildContext context) {
    final query = _userSearchController.text.trim();
    if (query.length < 2) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.people_outline,
            size: 40,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            'Busca perfiles por nombre de usuario',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      );
    }

    if (_loadingUserSearch && _userSearchResults == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_userSearchError != null && _userSearchResults == null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.error_outline,
            size: 40,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          const Text(
            'No se pudieron cargar los resultados',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () => _searchUsers(query),
              child: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }

    final results = _userSearchResults ?? [];
    if (results.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.person_search_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            'Ningún perfil coincide con "$query"',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => _searchUsers(query),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: results.length,
        itemBuilder: (context, index) {
          final profile = results[index];
          return FollowingProfileCard(
            profile: profile,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PublicProfileScreen(
                  token: widget.token,
                  userId: profile.userId,
                  currentUserId: widget.currentUserId,
                ),
              ),
            ),
            onToggleFavorite: () => _toggleFavorite(profile),
          );
        },
      ),
    );
  }

  Widget _buildFilterCarousel(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _carouselKeys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final key = _carouselKeys[index];
          final hasValue = _filterValue(key) != null;
          final selected = _expandedPicker == key || hasValue;
          return ChoiceChip(
            label: Text(_filterLabel(key)),
            selected: selected,
            showCheckmark: false,
            avatar: hasValue ? const Icon(Icons.check, size: 16) : null,
            onSelected: (_) => _onFilterChipTapped(key),
          );
        },
      ),
    );
  }

  Widget _buildEventTypeChips(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: EventType.values
                .map(
                  (t) => FilterChip(
                    label: Text(t.label),
                    selected: _selectedEventTypes.contains(t),
                    onSelected: (_) => _toggleEventTypeChip(t),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _applyEventTypeFilter,
              child: const Text('Aplicar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextFilterInput(BuildContext context, String key) {
    if (key == 'style') return _buildStyleFilterPicker(context);
    if (key == 'city') return _buildCityFilterPicker(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _filterInputController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: _hintFor(key),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              textCapitalization: key == 'price'
                  ? TextCapitalization.none
                  : TextCapitalization.words,
              keyboardType: key == 'price'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _applyTextFilter(key),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => _applyTextFilter(key),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }

  Widget _buildStyleFilterPicker(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: SingleChildScrollView(
              child: StyleCategoryPicker(
                selected: _selectedStyles,
                onToggle: _toggleStyleChip,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _applyStyleFilter,
              child: const Text('Aplicar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCityFilterPicker(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _filterInputController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Añadir ciudad',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addCityChip(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _filterInputController.text.trim().isEmpty
                    ? null
                    : _addCityChip,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_selectedCities.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _selectedCities
                  .map(
                    (city) => InputChip(
                      label: Text(city),
                      onDeleted: () => _removeCityChip(city),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _applyCityFilter,
              child: const Text('Aplicar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilterChips(BuildContext context) {
    final chips = <Widget>[];
    if (_filterCities.isNotEmpty) {
      chips.add(
        _summaryChip(
          'Ciudad: ${_filterCities.join(', ')}',
          () => _clearFilter('city'),
        ),
      );
    }
    if (_filterStyle != null) {
      chips.add(
        _summaryChip('Estilo: $_filterStyle', () => _clearFilter('style')),
      );
    }
    if (_filterDateFrom != null) {
      chips.add(_summaryChip(_dateFilterLabel()!, () => _clearFilter('date')));
    }
    if (_filterMaxPrice != null) {
      chips.add(
        _summaryChip(
          'Hasta ${_filterMaxPrice!.toStringAsFixed(0)} €',
          () => _clearFilter('price'),
        ),
      );
    }
    if (_filterEventTypes.isNotEmpty) {
      chips.add(
        _summaryChip(
          'Tipo: ${_filterEventTypes.map((t) => t.label).join(', ')}',
          () => _clearFilter('eventType'),
        ),
      );
    }
    chips.add(
      ActionChip(
        label: const Text('Limpiar filtros'),
        avatar: const Icon(Icons.clear_all, size: 16),
        onPressed: _clearAllFilters,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(spacing: 8, runSpacing: 4, children: chips),
    );
  }

  Widget _summaryChip(String label, VoidCallback onDeleted) =>
      InputChip(label: Text(label), onDeleted: onDeleted);

  Widget _buildSections(BuildContext context) {
    if (_loadingSections && _sections == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_sectionsError != null && _sections == null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.error_outline,
            size: 40,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          const Text(
            'No se pudieron cargar los eventos',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _loadSections,
              child: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }

    final sections = _sections;
    if (sections == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        _buildEventSection(
          'Para ti',
          sections.forYou,
          emptyMessage:
              'Guarda o resérvate a eventos para recibir recomendaciones',
        ),
        _buildEventSection(
          'Cerca de ti',
          sections.nearYou,
          emptyMessage: sections.viewerHasLocation
              ? 'Todavía no hay eventos cerca de ti'
              : 'Configura tu ciudad en tu perfil para ver eventos cerca de ti',
        ),
        _buildEventSection(
          'Lo más nuevo',
          sections.newest,
          emptyMessage: 'Nada nuevo por ahora',
        ),
        _buildEventSection(
          'Eventos populares',
          sections.popular,
          emptyMessage: 'Todavía no hay eventos populares',
        ),
        _buildEventSection(
          'Castings y audiciones',
          sections.castings,
          emptyMessage: 'Todavía no hay castings ni audiciones publicados',
        ),
        _buildProfileSection(
          'Perfiles populares',
          sections.popularProfiles,
          emptyMessage: 'Todavía no hay perfiles populares',
        ),
      ],
    );
  }

  Widget _buildSectionEmptyMessage(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }

  Widget _buildEventSection(
    String title,
    List<Event> events, {
    required String emptyMessage,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          if (events.isEmpty)
            _buildSectionEmptyMessage(emptyMessage)
          else
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: events.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final event = events[index];
                  return EventMiniCard(
                    event: event,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EventDetailScreen(
                          token: widget.token,
                          event: event,
                          currentUserId: widget.currentUserId,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProfileSection(
    String title,
    List<PopularProfile> profiles, {
    required String emptyMessage,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          if (profiles.isEmpty)
            _buildSectionEmptyMessage(emptyMessage)
          else
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: profiles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 4),
                itemBuilder: (context, index) {
                  final profile = profiles[index];
                  return ProfileMiniCard(
                    profile: profile,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PublicProfileScreen(
                          token: widget.token,
                          userId: profile.userId,
                          currentUserId: widget.currentUserId,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _events == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.error_outline,
            size: 40,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          const Text(
            'No se pudieron cargar los eventos',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _loadEvents,
              child: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }
    if (_events == null || _events!.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.explore_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            _hasFilterValues || _searchTitle != null
                ? 'Ningún evento coincide con estos filtros'
                : 'Todavía no hay eventos publicados',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _events!.length,
      itemBuilder: (context, index) {
        final event = _events![index];
        return EventCard(
          event: event,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => EventDetailScreen(
                token: widget.token,
                event: event,
                currentUserId: widget.currentUserId,
              ),
            ),
          ),
          onOwnerTap: event.ownerUserId == widget.currentUserId
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PublicProfileScreen(
                      token: widget.token,
                      userId: event.ownerUserId,
                      currentUserId: widget.currentUserId,
                    ),
                  ),
                ),
        );
      },
    );
  }
}
