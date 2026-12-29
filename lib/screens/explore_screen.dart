import '../widgets/atryum_satin_field.dart';
import '../constants/atryum_typography.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/atryum_style.dart';
import '../models/event.dart';
import '../models/explore_sections.dart';
import '../models/popular_profile.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/user_service.dart';
import '../widgets/atryum_controls.dart';
import '../widgets/atryum_glass.dart';
import '../widgets/event_card.dart';
import '../widgets/event_mini_card.dart';
import '../widgets/following_profile_card.dart';
import '../widgets/notification_bell_button.dart';
import '../widgets/profile_mini_card.dart';
import '../widgets/style_category_picker.dart';
import 'event_detail_screen.dart';
import 'public_profile_screen.dart';

const _carouselKeys = ['city', 'style', 'date', 'eventType'];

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
  List<PopularProfile>? _favorites;
  bool _favoritesFailed = false;
  int _favoritesRequest = 0;

  Future<void> _loadFavorites() async {
    final request = ++_favoritesRequest;
    try {
      final profiles = await UserService.getMyFavorites(token: widget.token);
      if (!mounted || request != _favoritesRequest) return;
      setState(() {
        _favorites = profiles;
        _favoritesFailed = false;
      });
    } catch (_) {
      if (mounted && request == _favoritesRequest) {
        setState(() => _favoritesFailed = true);
      }
    }
  }

  bool _loadingSections = false;
  String? _sectionsError;

  // Which filter's inline picker/input is expanded below the carousel
  // ('eventType', 'city', 'style') - date opens the native date
  // picker instead. None of them touch the search field, which is always a
  // plain title search.
  String? _expandedPicker;
  final _filterInputController = TextEditingController();
  // Selection state for the 'style' picker only - these are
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
  final _filterEventTypes = <EventType>{};
  // Event-type chips only apply the Set above (and reload) once this is
  // pressed - matches the style picker's "pick several, then Aplicar" flow.
  final _selectedEventTypes = <EventType>{};

  bool get _hasFilterValues =>
      _filterCities.isNotEmpty ||
      _filterStyle != null ||
      _filterDateFrom != null ||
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
      unawaited(_loadFavorites());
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
        eventTypes: _filterEventTypes.isEmpty
            ? null
            : _filterEventTypes.toList(),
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
    unawaited(_loadFavorites());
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
    'date' => 'Fecha',
    'eventType' => 'Tipo de evento',
    _ => key,
  };

  // Formatted for the carousel "has value" indicator and the chips summary.
  String? _filterValue(String key) => switch (key) {
    'city' => _filterCities.isEmpty ? null : _filterCities.join(', '),
    'style' => _filterStyle,
    'date' => _dateFilterLabel(),
    'eventType' =>
      _filterEventTypes.isEmpty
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

  // City/style each expand an inline input below the carousel,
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
    });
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
      _filterStyle = _selectedStyles.isEmpty
          ? null
          : _selectedStyles.join(', ');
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
      _filterEventTypes.clear();
      _selectedEventTypes.clear();
      _expandedPicker = null;
    });
    _loadEvents();
  }

  @override
  Widget build(BuildContext context) =>
      AtryumEditorialTypography.scope(context, _buildEditorial);

  Widget _buildEditorial(BuildContext context) {
    final eventsMode = _mode == _ExploreMode.events;
    return SafeArea(
      bottom: false,
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 48),
                        child: AtryumExploreLogo(),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: NotificationBellButton(
                          hasUnread: widget.hasUnreadNotifications,
                          onTap: widget.onNotificationsTap,
                        ),
                      ),
                    ],
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: .81,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 350),
                    child: AtryumTabs(
                      items: const [
                        (icon: Icons.event_outlined, label: 'Eventos'),
                        (icon: Icons.people_outline, label: 'Usuarios'),
                      ],
                      selectedIndex: _mode.index,
                      onSelected: (index) =>
                          setState(() => _mode = _ExploreMode.values[index]),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AtryumStyle.inset,
                    12,
                    AtryumStyle.inset,
                    4,
                  ),
                  child: _buildSearch(eventsMode),
                ),
                if (eventsMode) ...[
                  _buildFilterCarousel(context),
                  for (final filter in [
                    if (_expandedPicker == 'eventType')
                      _buildEventTypeChips(context),
                    if (_expandedPicker == 'city')
                      _buildCityFilterPicker(context),
                    if (_expandedPicker == 'style')
                      _buildStyleFilterPicker(context),
                    if (_hasFilterValues) _buildActiveFilterChips(context),
                  ])
                    AtryumGlass(context).filters(filter),
                ],
              ],
            ),
          ),
        ],
        body: eventsMode
            ? RefreshIndicator(
                onRefresh: _isSearching ? _loadEvents : _loadSections,
                child: _isSearching
                    ? _buildBody(context)
                    : _buildSections(context),
              )
            : _buildUserSearchBody(context),
      ),
    );
  }

  Widget _buildSearch(bool eventsMode) {
    final controller = eventsMode ? _searchController : _userSearchController;
    return AtryumSatinField(
      child: TextField(
        key: ValueKey(_mode),
        controller: controller,
        decoration: InputDecoration(
          hintText: eventsMode
              ? 'Buscar eventos por nombre'
              : 'Buscar usuarios',
          hintMaxLines: 1,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          prefixIcon: eventsMode
              ? IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: 'Buscar',
                  onPressed: () => _submitSearch(controller.text),
                )
              : const Icon(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Borrar búsqueda',
                  icon: const Icon(Icons.close),
                  onPressed: eventsMode
                      ? _clearTitleSearch
                      : () {
                          controller.clear();
                          _onUserSearchChanged('');
                        },
                ),
          isDense: true,
        ),
        textCapitalization: eventsMode
            ? TextCapitalization.words
            : TextCapitalization.none,
        textInputAction: TextInputAction.search,
        onChanged: (value) {
          setState(() {});
          if (!eventsMode) _onUserSearchChanged(value);
        },
        onSubmitted: eventsMode ? _submitSearch : null,
      ),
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
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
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
    final glass = AtryumGlass(context);
    final compact = MediaQuery.sizeOf(context).width < 370;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AtryumStyle.inset),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final key in _carouselKeys) ...[
              if (key != _carouselKeys.first) SizedBox(width: compact ? 3 : 5),
              Builder(
                builder: (context) {
                  final applied = _filterValue(key) != null;
                  final selected = _expandedPicker == key || applied;
                  final color = selected ? AtryumStyle.white : glass.style.ink;
                  return Semantics(
                    selected: selected,
                    button: true,
                    child: InkWell(
                      borderRadius: AtryumStyle.capsule,
                      onTap: () => _onFilterChipTapped(key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 34),
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 4 : 6,
                            vertical: 6,
                          ),
                          decoration: glass.surface(selected: selected),
                          child: Row(
                            children: [
                              Text(
                                _filterLabel(key),
                                style: AtryumTypography.filter(
                                  compact ? 11.5 : 13,
                                ).copyWith(color: color),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                applied
                                    ? Icons.check
                                    : Icons.keyboard_arrow_down,
                                size: compact ? 13 : 15,
                                color: color,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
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
      padding: EdgeInsets.only(
        top: 12,
        bottom: MediaQuery.paddingOf(context).bottom + 16,
      ),
      children: [
        _buildEventSection(
          'Para ti',
          sections.forYou,
          emptyMessage:
              'Guarda o reserva eventos para recibir recomendaciones.',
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
          'Castings y audiciones',
          sections.castings,
          emptyMessage: 'Nuevas oportunidades próximamente',
        ),
        _buildProfileSection(
          'Perfiles populares',
          sections.popularProfiles,
          emptyMessage: 'Todavía no hay perfiles populares',
        ),
        if (_favoritesFailed)
          TextButton(
            onPressed: _loadFavorites,
            child: const Text('Volver a cargar tus favoritos'),
          )
        else if (_favorites != null)
          _buildProfileSection(
            'Tus favoritos',
            _favorites!,
            emptyMessage:
                'Aquí aparecerán los perfiles que marques como favoritos.',
          )
        else
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }

  Widget _buildSectionEmptyMessage(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AtryumStyle.inset,
        vertical: 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AtryumTypography.reading(14)
                  .forScreen(context)
                  .copyWith(color: AtryumStyle(context).secondary),
            ),
          ),
        ],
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
            padding: const EdgeInsets.symmetric(horizontal: AtryumStyle.inset),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: AtryumTypography.sectionTitle
                    .forScreen(context, weight: FontWeight.w700)
                    .copyWith(color: AtryumStyle(context).ink),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (events.isEmpty)
            _buildSectionEmptyMessage(emptyMessage)
          else
            SizedBox(
              height: EventMiniCard.height(context),
              child: ListView.separated(
                clipBehavior: Clip.none,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AtryumStyle.inset,
                ),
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
            padding: const EdgeInsets.symmetric(horizontal: AtryumStyle.inset),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: AtryumTypography.sectionTitle
                    .forScreen(context, weight: FontWeight.w700)
                    .copyWith(color: AtryumStyle(context).ink),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (profiles.isEmpty)
            _buildSectionEmptyMessage(emptyMessage)
          else
            SizedBox(
              height: 103 + MediaQuery.textScalerOf(context).scale(40),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AtryumStyle.inset,
                ),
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
      padding: EdgeInsets.fromLTRB(
        18,
        12,
        18,
        MediaQuery.paddingOf(context).bottom + 16,
      ),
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
