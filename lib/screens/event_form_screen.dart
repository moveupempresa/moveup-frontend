import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import '../models/event_template.dart';
import '../models/pack.dart';
import '../models/session.dart' show Session;
import '../services/address_service.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/event_template_service.dart';
import '../services/pack_service.dart';
import '../services/session_service.dart';
import '../widgets/country_city_picker.dart';
import '../widgets/sessions_section.dart';
import '../widgets/video_player_view.dart';

/// Suggested styles grouped by category, shown as selectable chips - the
/// organizer can still type anything not on this list.
const _styleCategories = <String, List<String>>{
  'Danzas urbanas y comerciales': [
    'Urbano',
    'Commercial',
    'Hip Hop',
    'Heels',
    'Dancehall',
    'Afro',
    'House',
    'Popping',
    'Locking',
    'Breaking',
    'Waacking',
    'Vogue',
    'Jazz Funk',
    'K-Pop',
    'Reggaetón',
    'Sexystyle',
    'Smooth',
    'Twerk',
    'Chair Dance',
  ],
  'Danzas clásicas y escénicas': [
    'Ballet',
    'Contemporáneo',
    'Jazz',
    'Lírico',
    'Experimental',
    'Claqué',
    'Teatro musical',
    'Neoclásico',
    'Floorwork',
    'Cabaret',
    'Burlesque',
  ],
  'Danzas españolas': [
    'Flamenco',
    'Danza española',
    'Escuela bolera',
    'Danza estilizada',
    'Folclore español',
  ],
  'Danzas latinas y sociales': [
    'Salsa',
    'Bachata',
    'Kizomba',
    'Merengue',
    'Tango',
    'Zouk',
    'Samba',
    'Cha-cha-chá',
    'Swing',
    'Bailes de salón',
  ],
  'Danzas tradicionales y folclóricas': [
    'Folclore internacional',
    'Danzas tradicionales africanas',
    'Danzas tradicionales latinoamericanas',
    'Danzas tradicionales asiáticas',
    'Danzas tradicionales europeas',
    'Danza oriental',
    'Danzas clásicas indias',
  ],
  'Danzas acrobáticas y disciplinas de movimiento': [
    'Acro Dance',
    'Pole Dance',
    'Danza aérea',
    'Chair Dance',
  ],
  'Otros estilos': ['Bollywood', 'Estilos de fusión', 'Otros estilos de baile'],
};

class _SessionDraft {
  String? id;
  String name;
  // Null until the user picks a date - a session created from a template
  // starts with no date at all, since dates are exactly what a template
  // doesn't carry over.
  DateTime? startDatetime;
  DateTime? endDatetime;
  String address;
  bool isUnlimitedCapacity;
  int? capacity;
  // Set only when this session was produced by "Horario recurrente" (see
  // _RecurringScheduleScreenState._generate) - lets a template saved from
  // such sessions pre-fill that same weekly rule when reused, instead of
  // asking the organizer to re-date every generated session by hand.
  int? recurringWeekday;
  TimeOfDay? recurringStartTime;
  TimeOfDay? recurringEndTime;

  _SessionDraft({
    this.id,
    required this.name,
    required this.startDatetime,
    required this.endDatetime,
    required this.address,
    required this.isUnlimitedCapacity,
    this.capacity,
    this.recurringWeekday,
    this.recurringStartTime,
    this.recurringEndTime,
  });

  factory _SessionDraft.fromSession(Session s) => _SessionDraft(
    id: s.id,
    name: s.name,
    startDatetime: s.startDatetime,
    endDatetime: s.endDatetime,
    address: s.address ?? '',
    isUnlimitedCapacity: s.isUnlimitedCapacity,
    capacity: s.capacity,
  );

  factory _SessionDraft.fromSessionTemplate(SessionTemplate t) => _SessionDraft(
    name: t.name,
    startDatetime: null,
    endDatetime: null,
    address: '',
    isUnlimitedCapacity: t.isUnlimitedCapacity,
    capacity: t.capacity,
    recurringWeekday: t.weekday,
    recurringStartTime: t.startTimeMinutes != null
        ? TimeOfDay(
            hour: t.startTimeMinutes! ~/ 60,
            minute: t.startTimeMinutes! % 60,
          )
        : null,
    recurringEndTime: t.endTimeMinutes != null
        ? TimeOfDay(
            hour: t.endTimeMinutes! ~/ 60,
            minute: t.endTimeMinutes! % 60,
          )
        : null,
  );
}

/// A weekly recurrence template (day of week + time range) used to generate
/// several concrete [_SessionDraft]s at once over a date range, instead of
/// adding each session one by one with a specific date.
class _WeeklySlotDraft {
  int weekday; // DateTime.monday (1) .. DateTime.sunday (7)
  String name;
  TimeOfDay startTime;
  TimeOfDay endTime;
  String address;
  bool isUnlimitedCapacity;
  int? capacity;

  _WeeklySlotDraft({
    required this.weekday,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.address,
    required this.isUnlimitedCapacity,
    this.capacity,
  });
}

const _weekdayLabels = {
  DateTime.monday: 'Lunes',
  DateTime.tuesday: 'Martes',
  DateTime.wednesday: 'Miércoles',
  DateTime.thursday: 'Jueves',
  DateTime.friday: 'Viernes',
  DateTime.saturday: 'Sábado',
  DateTime.sunday: 'Domingo',
};

class _PackDraft {
  String? id;
  String name;
  PaymentType paymentType;
  String? paymentDetails;
  String? bizumConcept;
  double price;
  String currency;
  ApprovalMode approvalMode;
  PackType packType;
  int? maxSelectableSessions;
  List<_SessionDraft> selectedSessions;

  _PackDraft({
    this.id,
    required this.name,
    required this.paymentType,
    this.paymentDetails,
    this.bizumConcept,
    required this.price,
    this.currency = 'EUR',
    required this.approvalMode,
    required this.packType,
    this.maxSelectableSessions,
    required this.selectedSessions,
  });

  factory _PackDraft.fromPack(Pack p, List<_SessionDraft> allSessions) =>
      _PackDraft(
        id: p.id,
        name: p.name,
        paymentType: p.paymentType,
        paymentDetails: p.paymentDetails,
        bizumConcept: p.bizumConcept,
        price: p.price,
        currency: p.currency,
        approvalMode: p.approvalMode,
        packType: p.packType,
        maxSelectableSessions: p.maxSelectableSessions,
        selectedSessions: allSessions
            .where((s) => p.sessionIds.contains(s.id))
            .toList(),
      );

  // sessionIndexes are positions within the template's own sessionTemplates
  // array (see EventTemplate), which createdSessions here was built from in
  // the same order - so the positions line up directly.
  factory _PackDraft.fromPackTemplate(
    PackTemplate p,
    List<_SessionDraft> createdSessions,
  ) => _PackDraft(
    name: p.name,
    paymentType: p.paymentType,
    paymentDetails: p.paymentDetails,
    bizumConcept: p.bizumConcept,
    price: p.price,
    currency: p.currency,
    approvalMode: p.approvalMode,
    packType: p.packType,
    maxSelectableSessions: p.maxSelectableSessions,
    selectedSessions: p.sessionIndexes
        .where((i) => i >= 0 && i < createdSessions.length)
        .map((i) => createdSessions[i])
        .toList(),
  );
}

class EventFormScreen extends StatefulWidget {
  final String token;
  final Event? event;
  final EventTemplate? template;

  const EventFormScreen({
    super.key,
    required this.token,
    this.event,
    this.template,
  }) : assert(event == null || template == null);

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _basicInfoFormKey = GlobalKey<FormState>();
  final _descriptionFormKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _styleInputController = TextEditingController();
  final _styleSearchController = TextEditingController();
  final _customEventTypeController = TextEditingController();

  final List<String> _styles = [];
  final Set<String> _expandedStyleCategories = {};
  final List<_SessionDraft> _sessions = [];
  final List<_PackDraft> _packs = [];
  final Set<String> _deletedSessionIds = {};
  final Set<String> _deletedPackIds = {};
  File? _coverImageFile;
  File? _coverVideoFile;
  bool _removeCoverImage = false;
  bool _removeCoverVideo = false;
  int _coverPage = 0;
  String _selectedCountry = '';
  String _selectedCity = '';
  bool? _reservationChoice;
  bool _requiresPhoneNumber = false;
  bool _includeTerms = false;
  File? _termsPdfFile;
  bool _removeTermsPdf = false;
  bool _isSubmitting = false;
  bool _isSavingTemplate = false;

  final _stepController = PageController();
  int _currentStep = 0;
  static const _stepCount = 7;

  EventType _eventType = EventType.specialEvent;
  LocationType _locationType = LocationType.presential;
  EventVisibility _visibility = EventVisibility.public;
  EventStatus _status = EventStatus.published;

  bool get _isEditing => widget.event != null;

  // While editing, the button's label follows the Estado dropdown so it's
  // obvious that switching it to Publicado is what actually publishes the
  // event - "Guardar cambios" otherwise reads the same whether Estado is
  // left on Borrador or changed, which hides how to publish.
  String get _submitLabel {
    if (!_isEditing) return 'Publicar evento';
    return _status == EventStatus.published
        ? 'Publicar evento'
        : 'Guardar cambios';
  }

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    if (event != null) {
      _titleController.text = event.title;
      _selectedCity = event.city;
      _selectedCountry = event.country;
      _descriptionController.text = event.description;
      _styles.addAll(event.style);
      _reservationChoice = event.reservationEnabled;
      _requiresPhoneNumber = event.requiresPhoneNumber;
      _includeTerms = event.termsUrl != null;
      _eventType = event.eventType;
      _customEventTypeController.text = event.customEventType ?? '';
      _locationType = event.locationType;
      _visibility = event.visibility;
      // Drafts no longer exist as a concept the user can pick - a leftover
      // legacy draft is treated as unpublished instead, since the Estado
      // dropdown below no longer offers Borrador as an option.
      _status = event.status == EventStatus.draft
          ? EventStatus.unpublished
          : event.status;

      final sessionDrafts = (event.sessions ?? [])
          .map(_SessionDraft.fromSession)
          .toList();
      _sessions.addAll(sessionDrafts);
      _packs.addAll(
        (event.packs ?? []).map((p) => _PackDraft.fromPack(p, sessionDrafts)),
      );
    }

    final template = widget.template;
    if (template != null) {
      _titleController.text = template.title;
      _selectedCity = template.city;
      _selectedCountry = template.country;
      _descriptionController.text = template.description;
      _styles.addAll(template.style);
      _reservationChoice = template.reservationEnabled;
      _requiresPhoneNumber = template.requiresPhoneNumber;
      _includeTerms = template.requiresTerms;
      _eventType = template.eventType;
      _customEventTypeController.text = template.customEventType ?? '';
      _locationType = template.locationType;
      _visibility = template.visibility;
      // A template always creates a brand new event, never a draft - the
      // user picks a fresh cover and dates before publishing.
      _status = EventStatus.published;

      final sessionDrafts = template.sessionTemplates
          .map(_SessionDraft.fromSessionTemplate)
          .toList();
      _sessions.addAll(sessionDrafts);
      _packs.addAll(
        template.packTemplates.map(
          (p) => _PackDraft.fromPackTemplate(p, sessionDrafts),
        ),
      );
    }

    for (final category in _styleCategories.entries) {
      if (category.value.any(_styles.contains)) {
        _expandedStyleCategories.add(category.key);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _styleInputController.dispose();
    _styleSearchController.dispose();
    _customEventTypeController.dispose();
    _stepController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _addStyle() {
    if (_styles.length >= 3) {
      _showError('Puedes elegir hasta 3 estilos');
      return;
    }
    final value = _styleInputController.text.trim();
    if (value.isEmpty) return;
    if (_styles.contains(value)) {
      _styleInputController.clear();
      return;
    }
    setState(() {
      _styles.add(value);
      _styleInputController.clear();
    });
  }

  void _toggleStyle(String name) {
    if (_styles.contains(name)) {
      setState(() => _styles.remove(name));
      return;
    }
    if (_styles.length >= 3) {
      _showError('Puedes elegir hasta 3 estilos');
      return;
    }
    setState(() => _styles.add(name));
  }

  Future<void> _pickCoverImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() {
      _coverImageFile = File(picked.path);
      _removeCoverImage = false;
    });
  }

  Future<void> _pickCoverVideo() async {
    final picked = await _picker.pickVideo(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      _coverVideoFile = File(picked.path);
      _removeCoverVideo = false;
    });
  }

  void _clearCoverImage() {
    setState(() {
      _coverImageFile = null;
      if (_isEditing) _removeCoverImage = true;
    });
  }

  void _clearCoverVideo() {
    setState(() {
      _coverVideoFile = null;
      if (_isEditing) _removeCoverVideo = true;
    });
  }

  bool get _hasEffectiveCoverImage =>
      _coverImageFile != null ||
      (_isEditing && !_removeCoverImage && widget.event!.coverImageUrl != null);

  bool get _hasEffectiveCoverVideo =>
      _coverVideoFile != null ||
      (_isEditing && !_removeCoverVideo && widget.event!.coverVideoUrl != null);

  bool get _hasEffectiveTerms =>
      _termsPdfFile != null ||
      (_isEditing && !_removeTermsPdf && widget.event!.termsUrl != null);

  Future<void> _pickTermsPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    final path = result?.files.single.path;
    if (path == null) return;
    setState(() {
      _termsPdfFile = File(path);
      _removeTermsPdf = false;
    });
  }

  void _clearTermsPdf() {
    setState(() {
      _termsPdfFile = null;
      if (_isEditing) _removeTermsPdf = true;
    });
  }

  void _setIncludeTerms(bool value) {
    setState(() {
      _includeTerms = value;
      if (!value) _clearTermsPdf();
    });
  }

  Widget _buildCoverSlot({
    required bool hasMedia,
    required Widget preview,
    required IconData addIcon,
    required String addLabel,
    required VoidCallback onAdd,
    required VoidCallback onChange,
    required VoidCallback onRemove,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!hasMedia) {
      return InkWell(
        onTap: onAdd,
        child: Container(
          color: colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(addIcon, size: 40, color: colorScheme.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(
                addLabel,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: Colors.black),
        preview,
        Positioned(
          top: 8,
          right: 8,
          child: GestureDetector(
            onTap: onRemove,
            child: const CircleAvatar(
              radius: 14,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          bottom: 8,
          right: 8,
          child: FilledButton.tonal(
            onPressed: onChange,
            child: const Text('Cambiar'),
          ),
        ),
      ],
    );
  }

  Future<void> _setReservationChoice(bool value) async {
    if (value == false && _packs.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Eliminar packs?'),
          content: const Text(
            'Si desactivas la gestión de reservas, se eliminarán todos los packs de este evento.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar packs'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      setState(() {
        for (final p in _packs) {
          if (p.id != null) _deletedPackIds.add(p.id!);
        }
        _packs.clear();
        _reservationChoice = false;
      });
      return;
    }
    setState(() => _reservationChoice = value);
  }

  // Dateless sessions that came from a template whose own sessions were
  // produced by this same recurring-schedule screen - reopening it should
  // pre-fill those weekly rules instead of starting from a blank sheet.
  List<_SessionDraft> get _recurringPlaceholders => _sessions
      .where((s) => s.startDatetime == null && s.recurringWeekday != null)
      .toList();

  Future<void> _openRecurringSchedule() async {
    final placeholders = _recurringPlaceholders;
    final seenRules = <String>{};
    final initialSlots = <_WeeklySlotDraft>[];
    for (final s in placeholders) {
      final ruleKey =
          '${s.recurringWeekday}|${s.name}|${s.recurringStartTime}|${s.recurringEndTime}';
      if (!seenRules.add(ruleKey)) continue;
      initialSlots.add(
        _WeeklySlotDraft(
          weekday: s.recurringWeekday!,
          name: s.name,
          startTime: s.recurringStartTime!,
          endTime: s.recurringEndTime!,
          address: s.address,
          isUnlimitedCapacity: s.isUnlimitedCapacity,
          capacity: s.capacity,
        ),
      );
    }

    final generated = await Navigator.of(context).push<List<_SessionDraft>>(
      MaterialPageRoute(
        builder: (_) => _RecurringScheduleScreen(initialSlots: initialSlots),
      ),
    );
    if (generated == null || generated.isEmpty) return;

    setState(() {
      // Each placeholder that matches a still-present weekly rule gets
      // swapped out for the freshly generated sessions sharing that rule -
      // any pack that referenced it now references all of them instead, so
      // e.g. a "Beginner" pack keeps covering every regenerated Monday
      // session, not just the first one.
      final replaced = <_SessionDraft>{};
      for (final placeholder in placeholders) {
        final matches = generated
            .where(
              (g) =>
                  g.name == placeholder.name &&
                  g.recurringWeekday == placeholder.recurringWeekday &&
                  g.recurringStartTime == placeholder.recurringStartTime &&
                  g.recurringEndTime == placeholder.recurringEndTime,
            )
            .toList();
        if (matches.isEmpty) continue;
        replaced.add(placeholder);
        for (final pack in _packs) {
          if (pack.selectedSessions.remove(placeholder)) {
            for (final m in matches) {
              if (!pack.selectedSessions.contains(m)) {
                pack.selectedSessions.add(m);
              }
            }
          }
        }
      }
      _sessions.removeWhere(replaced.contains);
      _sessions.addAll(generated);
    });
  }

  // Editing an existing session always uses the specific-date sheet,
  // regardless of how it was originally created (direct or recurring).
  Future<void> _openSessionSheet({_SessionDraft? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final capacityCtrl = TextEditingController(
      text: existing?.capacity != null ? existing!.capacity.toString() : '',
    );
    DateTime? startDt = existing?.startDatetime;
    DateTime? endDt = existing?.endDatetime;
    bool isUnlimited = existing?.isUnlimitedCapacity ?? true;
    List<AddressSuggestion> addressSuggestions = [];
    Timer? addressDebounce;

    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    DateTime firstSelectableDate(DateTime? current) {
      if (current == null) return startOfToday;
      final currentDay = DateTime(current.year, current.month, current.day);
      return currentDay.isBefore(startOfToday) ? currentDay : startOfToday;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickStart() async {
              final firstDate = firstSelectableDate(startDt);
              final date = await showDatePicker(
                context: ctx,
                initialDate: startDt ?? today,
                firstDate: firstDate,
                lastDate: firstDate.add(const Duration(days: 365 * 2)),
                locale: const Locale('es', 'ES'),
              );
              if (date == null || !ctx.mounted) return;
              final time = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay.now(),
                initialEntryMode: TimePickerEntryMode.inputOnly,
              );
              if (time == null) return;
              setSheetState(
                () => startDt = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                ),
              );
            }

            Future<void> pickEnd() async {
              final firstDate = firstSelectableDate(endDt ?? startDt);
              final date = await showDatePicker(
                context: ctx,
                initialDate: endDt ?? startDt ?? today,
                firstDate: firstDate,
                lastDate: firstDate.add(const Duration(days: 365 * 2)),
                locale: const Locale('es', 'ES'),
              );
              if (date == null || !ctx.mounted) return;
              final time = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay.now(),
                initialEntryMode: TimePickerEntryMode.inputOnly,
              );
              if (time == null) return;
              setSheetState(
                () => endDt = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                ),
              );
            }

            String fmt(DateTime? dt) {
              if (dt == null) return 'Seleccionar';
              return '${dt.day}/${dt.month}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
            }

            void onAddressChanged(String value) {
              setSheetState(() {});
              addressDebounce?.cancel();
              addressDebounce = Timer(
                const Duration(milliseconds: 400),
                () async {
                  final results = await AddressService.search(value);
                  if (ctx.mounted) {
                    setSheetState(() => addressSuggestions = results);
                  }
                },
              );
            }

            void selectAddress(AddressSuggestion suggestion) {
              addressCtrl.text = suggestion.displayName;
              setSheetState(() => addressSuggestions = []);
            }

            final capacityValid =
                isUnlimited ||
                (capacityCtrl.text.trim().isNotEmpty &&
                    int.tryParse(capacityCtrl.text.trim()) != null &&
                    int.parse(capacityCtrl.text.trim()) > 0);

            final nameEmpty = nameCtrl.text.trim().isEmpty;
            final addressEmpty = addressCtrl.text.trim().isEmpty;
            final startMissing = startDt == null;
            final endMissing = endDt == null;

            final canSave =
                !nameEmpty &&
                !addressEmpty &&
                !startMissing &&
                !endMissing &&
                capacityValid;

            BorderSide? errorSide(bool hasError) => hasError
                ? BorderSide(color: Theme.of(ctx).colorScheme.error)
                : null;
            TextStyle? errorTextStyle(bool hasError) => hasError
                ? TextStyle(color: Theme.of(ctx).colorScheme.error)
                : null;

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null ? 'Nueva sesión' : 'Editar sesión',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nombre de la sesión *',
                      errorText: nameEmpty ? 'Requerido' : null,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                      labelText: 'Dirección *',
                      errorText: addressEmpty ? 'Requerido' : null,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: onAddressChanged,
                  ),
                  if (addressSuggestions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      constraints: const BoxConstraints(maxHeight: 160),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: addressSuggestions.length,
                        itemBuilder: (_, i) {
                          final suggestion = addressSuggestions[i];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.place_outlined, size: 18),
                            title: Text(
                              suggestion.displayName,
                              style: Theme.of(ctx).textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => selectAddress(suggestion),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: pickStart,
                    icon: Icon(
                      Icons.play_arrow_outlined,
                      color: startMissing
                          ? Theme.of(ctx).colorScheme.error
                          : null,
                    ),
                    label: Text(
                      'Inicio *: ${fmt(startDt)}',
                      style: errorTextStyle(startMissing),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      side: errorSide(startMissing),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: pickEnd,
                    icon: Icon(
                      Icons.stop_outlined,
                      color: endMissing
                          ? Theme.of(ctx).colorScheme.error
                          : null,
                    ),
                    label: Text(
                      'Fin *: ${fmt(endDt)}',
                      style: errorTextStyle(endMissing),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      side: errorSide(endMissing),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Capacidad ilimitada'),
                    value: isUnlimited,
                    onChanged: (v) => setSheetState(() {
                      isUnlimited = v;
                      if (v) capacityCtrl.clear();
                    }),
                  ),
                  if (!isUnlimited) ...[
                    const SizedBox(height: 4),
                    TextField(
                      controller: capacityCtrl,
                      decoration: InputDecoration(
                        labelText: 'Capacidad (nº de personas) *',
                        errorText: !capacityValid
                            ? 'Introduce un número mayor que 0'
                            : null,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: canSave
                        ? () {
                            setState(() {
                              if (existing != null) {
                                existing.name = nameCtrl.text.trim();
                                existing.startDatetime = startDt!;
                                existing.endDatetime = endDt!;
                                existing.address = addressCtrl.text.trim();
                                existing.isUnlimitedCapacity = isUnlimited;
                                existing.capacity = isUnlimited
                                    ? null
                                    : int.parse(capacityCtrl.text.trim());
                              } else {
                                _sessions.add(
                                  _SessionDraft(
                                    name: nameCtrl.text.trim(),
                                    startDatetime: startDt!,
                                    endDatetime: endDt!,
                                    address: addressCtrl.text.trim(),
                                    isUnlimitedCapacity: isUnlimited,
                                    capacity: isUnlimited
                                        ? null
                                        : int.parse(capacityCtrl.text.trim()),
                                  ),
                                );
                              }
                            });
                            Navigator.pop(ctx);
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      existing == null ? 'Añadir sesión' : 'Guardar sesión',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    addressDebounce?.cancel();
  }

  Future<void> _removeSession(_SessionDraft session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar sesión?'),
        content: Text('¿Estás seguro/a que deseas eliminar "${session.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      if (session.id != null) _deletedSessionIds.add(session.id!);
      _sessions.remove(session);
      for (final pack in _packs) {
        pack.selectedSessions.remove(session);
      }
    });
  }

  Future<void> _openPackSheet({_PackDraft? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toString() : '',
    );
    final paymentDetailsCtrl = TextEditingController(
      text: existing?.paymentDetails ?? '',
    );
    final bizumConceptCtrl = TextEditingController(
      text: existing?.bizumConcept ?? '',
    );
    final maxSelectableSessionsCtrl = TextEditingController(
      text: existing?.maxSelectableSessions != null
          ? existing!.maxSelectableSessions.toString()
          : '',
    );
    String currency = existing?.currency ?? 'EUR';
    PaymentType paymentType = existing?.paymentType ?? PaymentType.offline;
    ApprovalMode approvalMode =
        existing?.approvalMode ?? ApprovalMode.automatic;
    PackType packType = existing?.packType ?? PackType.fixed;
    final selectedSessions = <_SessionDraft>{
      ...(existing?.selectedSessions ?? []),
    };

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final priceValid =
                priceCtrl.text.trim().isNotEmpty &&
                double.tryParse(priceCtrl.text.trim()) != null &&
                double.parse(priceCtrl.text.trim()) > 0;

            final paymentDetailsValid =
                !paymentType.needsPaymentDetails ||
                paymentDetailsCtrl.text.trim().isNotEmpty;

            final bizumConceptValid =
                paymentType != PaymentType.bizum ||
                bizumConceptCtrl.text.trim().isNotEmpty;

            final maxSelectableSessionsValid =
                packType != PackType.customizable ||
                (maxSelectableSessionsCtrl.text.trim().isNotEmpty &&
                    int.tryParse(maxSelectableSessionsCtrl.text.trim()) !=
                        null &&
                    int.parse(maxSelectableSessionsCtrl.text.trim()) > 0);

            final selectedSessionsValid =
                packType != PackType.fixed || selectedSessions.isNotEmpty;

            final customizableSessionsValid =
                packType != PackType.customizable || _sessions.isNotEmpty;

            final canSave =
                nameCtrl.text.trim().isNotEmpty &&
                priceValid &&
                paymentDetailsValid &&
                bizumConceptValid &&
                maxSelectableSessionsValid &&
                selectedSessionsValid &&
                customizableSessionsValid;

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null ? 'Nuevo pack' : 'Editar pack',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Título del pack',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<PaymentType>(
                    value: paymentType,
                    decoration: const InputDecoration(
                      labelText: 'Método de pago',
                    ),
                    items: PaymentType.values
                        .map(
                          (p) =>
                              DropdownMenuItem(value: p, child: Text(p.label)),
                        )
                        .toList(),
                    onChanged: (v) => setSheetState(() {
                      if (v != null) paymentType = v;
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Precio',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: currency,
                        items: kPackCurrencies
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (v) => setSheetState(() {
                          if (v != null) currency = v;
                        }),
                      ),
                    ],
                  ),
                  if (paymentType.needsPaymentDetails) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: paymentDetailsCtrl,
                      decoration: InputDecoration(
                        labelText: switch (paymentType) {
                          PaymentType.bizum => 'Teléfono de Bizum',
                          PaymentType.bankTransfer => 'Número de cuenta (IBAN)',
                          PaymentType.online => 'Enlace de pago',
                          PaymentType.offline => '',
                        },
                        hintText: paymentType == PaymentType.online
                            ? 'Enlace de Stripe, Monei...'
                            : null,
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ],
                  if (paymentType == PaymentType.bizum) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: bizumConceptCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Concepto para Bizum',
                        helperText:
                            'El alumno lo copiará al hacer el Bizum, para que puedas identificar el pago',
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<ApprovalMode>(
                          value: approvalMode,
                          decoration: const InputDecoration(
                            labelText: 'Confirmación de reserva',
                          ),
                          items: ApprovalMode.values
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a,
                                  child: Text(a.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setSheetState(() => approvalMode = v);
                          },
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.info_outline),
                        tooltip: '¿Cómo funciona la confirmación de reserva?',
                        onPressed: () => _showApprovalModeInfo(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<PackType>(
                          value: packType,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de pack',
                          ),
                          items: PackType.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setSheetState(() {
                            if (v != null) {
                              packType = v;
                              if (v != PackType.customizable) {
                                maxSelectableSessionsCtrl.clear();
                              }
                              if (v != PackType.fixed) {
                                selectedSessions.clear();
                              }
                            }
                          }),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.info_outline),
                        tooltip: '¿Qué tipo de pack quieres ofrecer?',
                        onPressed: () => _showPackTypeInfo(ctx),
                      ),
                    ],
                  ),
                  if (packType == PackType.customizable) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: maxSelectableSessionsCtrl,
                      decoration: const InputDecoration(
                        labelText:
                            'Nº de sesiones que puede elegir el estudiante',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _sessions.isEmpty
                          ? 'Este evento todavía no tiene sesiones. Añade sesiones antes de crear un pack de sesiones sueltas.'
                          : 'El estudiante podrá elegir entre las ${_sessions.length} sesiones del evento',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: _sessions.isEmpty
                            ? Theme.of(ctx).colorScheme.error
                            : Theme.of(ctx).colorScheme.outline,
                      ),
                    ),
                  ],
                  if (packType == PackType.fixed) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Sesiones incluidas',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    ..._sessions.map(
                      (s) => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(s.name),
                        subtitle: Text(
                          // Reaching the packs step requires every session to
                          // already have real dates (see _validateStep case 3).
                          '${_formatDatetime(s.startDatetime!)} → ${_formatDatetime(s.endDatetime!)}',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                        value: selectedSessions.contains(s),
                        onChanged: (checked) => setSheetState(() {
                          if (checked == true) {
                            selectedSessions.add(s);
                          } else {
                            selectedSessions.remove(s);
                          }
                        }),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    approvalMode == ApprovalMode.automatic
                        ? 'La reserva se confirma automáticamente después de completar el proceso de pago.'
                        : 'Recibirás cada solicitud y podrás aceptarla o rechazarla antes de que el alumno realice el pago.',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: canSave
                        ? () {
                            setState(() {
                              final price = double.parse(priceCtrl.text.trim());
                              final paymentDetails =
                                  paymentType.needsPaymentDetails
                                  ? paymentDetailsCtrl.text.trim()
                                  : null;
                              final bizumConcept =
                                  paymentType == PaymentType.bizum
                                  ? bizumConceptCtrl.text.trim()
                                  : null;
                              final maxSelectable =
                                  packType == PackType.customizable
                                  ? int.parse(
                                      maxSelectableSessionsCtrl.text.trim(),
                                    )
                                  : null;
                              final sessions = switch (packType) {
                                PackType.fixed => selectedSessions.toList(),
                                PackType.customizable => _sessions.toList(),
                              };

                              if (existing != null) {
                                existing.name = nameCtrl.text.trim();
                                existing.paymentType = paymentType;
                                existing.paymentDetails = paymentDetails;
                                existing.bizumConcept = bizumConcept;
                                existing.price = price;
                                existing.currency = currency;
                                existing.approvalMode = approvalMode;
                                existing.packType = packType;
                                existing.maxSelectableSessions = maxSelectable;
                                existing.selectedSessions = sessions;
                              } else {
                                _packs.add(
                                  _PackDraft(
                                    name: nameCtrl.text.trim(),
                                    paymentType: paymentType,
                                    paymentDetails: paymentDetails,
                                    bizumConcept: bizumConcept,
                                    price: price,
                                    currency: currency,
                                    approvalMode: approvalMode,
                                    packType: packType,
                                    maxSelectableSessions: maxSelectable,
                                    selectedSessions: sessions,
                                  ),
                                );
                              }
                            });
                            Navigator.pop(ctx);
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      existing == null ? 'Añadir pack' : 'Guardar pack',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showPackTypeInfo(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '¿Qué tipo de pack quieres ofrecer?',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _InfoSection(
                  title: 'Pack fijo',
                  body:
                      'El creador selecciona las sesiones concretas que '
                      'incluye el pack. El usuario paga un precio '
                      'determinado y tiene incluidas exactamente esas '
                      'sesiones, sin posibilidad de cambiarlas.',
                  example:
                      'Ejemplo: una mensualidad de 50 € que incluye todas '
                      'las clases del mes.',
                ),
                const Divider(height: 32),
                _InfoSection(
                  title: 'Pack personalizado',
                  body:
                      'El creador selecciona las sesiones disponibles y '
                      'establece un precio y un número de sesiones. El '
                      'usuario puede elegir libremente qué sesiones quiere '
                      'reservar dentro de las disponibles.',
                  example:
                      'Ejemplo: un pack de 3 clases por 15 €. El creador '
                      'ofrece todas las sesiones disponibles y el usuario '
                      'puede escoger las 3 que prefiera.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showApprovalModeInfo(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '¿Cómo funciona la confirmación de reserva?',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _InfoSection(
                  title: 'Confirmación automática',
                  body:
                      'Cualquier usuario puede reservar directamente la '
                      'sesión. La reserva queda confirmada en el momento, '
                      'sin que el creador tenga que revisar ni aceptar '
                      'previamente a la persona.',
                ),
                const Divider(height: 32),
                const _InfoSection(
                  title: 'Confirmación manual',
                  body:
                      'El usuario puede solicitar una reserva, pero esta no '
                      'se confirma automáticamente. El creador recibe la '
                      'solicitud y decide si quiere aceptar o rechazar a '
                      'esa persona antes de confirmar su reserva.',
                ),
                const SizedBox(height: 20),
                Text('En resumen:', style: Theme.of(ctx).textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  'Automática → cualquiera puede reservar directamente.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                Text(
                  'Manual → el creador decide quién puede reservar.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _removePack(_PackDraft pack) {
    setState(() {
      if (pack.id != null) _deletedPackIds.add(pack.id!);
      _packs.remove(pack);
    });
  }

  Future<void> _submit() async {
    final targetStatus = _isEditing ? _status : EventStatus.published;

    // By the time the user reaches this last step, the basic-info and
    // description steps' own Form widgets have scrolled far enough out of
    // the PageView's cache that Flutter may have disposed them - so their
    // GlobalKeys can't be relied on here. Re-check the same requirements
    // directly against the underlying values instead of calling
    // FormState.validate() again.
    if (_titleController.text.trim().isEmpty) {
      _showError('Añade un título');
      return;
    }
    if (_eventType == EventType.other &&
        _customEventTypeController.text.trim().isEmpty) {
      _showError('Indica de qué tipo de evento se trata');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      _showError('Añade una descripción');
      return;
    }
    if (_styles.isEmpty) {
      _showError('Añade al menos un estilo');
      return;
    }
    if (_sessions.isEmpty) {
      _showError('Añade al menos una sesión');
      return;
    }
    if (_sessions.any(
      (s) => s.startDatetime == null || s.endDatetime == null,
    )) {
      _showError('Todas las sesiones necesitan una fecha');
      return;
    }
    if (!_hasEffectiveCoverImage && !_hasEffectiveCoverVideo) {
      _showError('Selecciona una imagen o un video de portada');
      return;
    }
    if (_reservationChoice == null) {
      _showError('Indica si necesitas gestionar reservas');
      return;
    }
    if (_reservationChoice == true && _packs.isEmpty) {
      _showError('Añade al menos un pack');
      return;
    }

    await _persist(
      status: targetStatus,
      setLoading: (v) => setState(() => _isSubmitting = v),
      successMessage: _isEditing ? '¡Cambios guardados!' : '¡Evento publicado!',
    );
  }

  // Reaching the last step means every earlier step's validation already
  // passed (title, estilos, descripción, sesiones con fecha real, portada,
  // packs) - so saving as a template just clones that already-valid state,
  // stripping out dates, cover and the terms PDF (not reusable across events).
  Future<void> _saveAsTemplate() async {
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Guardar como plantilla'),
          content: TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nombre de la plantilla',
            ),
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setDialogState(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: nameCtrl.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, nameCtrl.text.trim()),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _isSavingTemplate = true);
    try {
      final sessionTemplates = _sessions
          .map(
            (s) => SessionTemplate(
              name: s.name,
              isUnlimitedCapacity: s.isUnlimitedCapacity,
              capacity: s.capacity,
              weekday: s.recurringWeekday,
              startTimeMinutes: s.recurringStartTime != null
                  ? s.recurringStartTime!.hour * 60 +
                        s.recurringStartTime!.minute
                  : null,
              endTimeMinutes: s.recurringEndTime != null
                  ? s.recurringEndTime!.hour * 60 + s.recurringEndTime!.minute
                  : null,
            ),
          )
          .toList();
      final packTemplates = _packs
          .map(
            (p) => PackTemplate(
              name: p.name,
              price: p.price,
              currency: p.currency,
              paymentType: p.paymentType,
              paymentDetails: p.paymentDetails,
              bizumConcept: p.bizumConcept,
              packType: p.packType,
              approvalMode: p.approvalMode,
              maxSelectableSessions: p.maxSelectableSessions,
              sessionIndexes: p.selectedSessions
                  .map((s) => _sessions.indexOf(s))
                  .where((i) => i != -1)
                  .toList(),
            ),
          )
          .toList();

      await EventTemplateService.createTemplate(
        token: widget.token,
        template: EventTemplate(
          id: '',
          name: name,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          style: _styles,
          eventType: _eventType,
          customEventType: _eventType == EventType.other
              ? _customEventTypeController.text.trim()
              : null,
          city: _selectedCity,
          country: _selectedCountry,
          locationType: _locationType,
          visibility: _visibility,
          reservationEnabled: _reservationChoice ?? false,
          requiresPhoneNumber: _requiresPhoneNumber,
          requiresTerms: _includeTerms,
          sessionTemplates: sessionTemplates,
          packTemplates: packTemplates,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('¡Plantilla guardada!')));
      }
    } on AuthException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isSavingTemplate = false);
    }
  }

  Future<void> _persist({
    required EventStatus status,
    required void Function(bool) setLoading,
    required String successMessage,
  }) async {
    setLoading(true);
    try {
      final String eventId;
      if (_isEditing) {
        final updated = await EventService.updateEvent(
          token: widget.token,
          eventId: widget.event!.id,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          style: _styles,
          city: _selectedCity,
          country: _selectedCountry,
          coverImageFile: _coverImageFile,
          coverVideoFile: _coverVideoFile,
          termsPdfFile: _termsPdfFile,
          removeCoverImage: _removeCoverImage,
          removeCoverVideo: _removeCoverVideo,
          removeTermsPdf: _removeTermsPdf,
          reservationEnabled: _reservationChoice ?? false,
          requiresPhoneNumber: _requiresPhoneNumber,
          eventType: _eventType,
          customEventType: _eventType == EventType.other
              ? _customEventTypeController.text.trim()
              : null,
          locationType: _locationType,
          visibility: _visibility,
          status: status,
        );
        eventId = updated.id;
      } else {
        final created = await EventService.createEvent(
          token: widget.token,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          style: _styles,
          city: _selectedCity,
          country: _selectedCountry,
          coverImageFile: _coverImageFile,
          coverVideoFile: _coverVideoFile,
          termsPdfFile: _termsPdfFile,
          reservationEnabled: _reservationChoice ?? false,
          requiresPhoneNumber: _requiresPhoneNumber,
          status: status,
          eventType: _eventType,
          customEventType: _eventType == EventType.other
              ? _customEventTypeController.text.trim()
              : null,
        );
        eventId = created.id;
      }

      for (final sessionId in _deletedSessionIds) {
        await SessionService.deleteSession(
          token: widget.token,
          eventId: eventId,
          sessionId: sessionId,
        );
      }

      for (final session in _sessions) {
        if (session.id == null) {
          final created = await SessionService.createSession(
            token: widget.token,
            eventId: eventId,
            name: session.name,
            // Submission already validated every session has real dates.
            startDatetime: session.startDatetime!,
            endDatetime: session.endDatetime!,
            address: session.address,
            isUnlimitedCapacity: session.isUnlimitedCapacity,
            capacity: session.capacity,
          );
          session.id = created.id;
        } else {
          await SessionService.updateSession(
            token: widget.token,
            eventId: eventId,
            sessionId: session.id!,
            name: session.name,
            startDatetime: session.startDatetime!,
            endDatetime: session.endDatetime!,
            address: session.address,
            isUnlimitedCapacity: session.isUnlimitedCapacity,
            capacity: session.capacity,
          );
        }
      }

      for (final packId in _deletedPackIds) {
        await PackService.deletePack(
          token: widget.token,
          eventId: eventId,
          packId: packId,
        );
      }

      for (final pack in _packs) {
        final sessionIds = pack.selectedSessions.map((s) => s.id!).toList();
        if (pack.id == null) {
          await PackService.createPack(
            token: widget.token,
            eventId: eventId,
            name: pack.name,
            price: pack.price,
            currency: pack.currency,
            paymentType: pack.paymentType,
            paymentDetails: pack.paymentDetails,
            bizumConcept: pack.bizumConcept,
            packType: pack.packType,
            approvalMode: pack.approvalMode,
            maxSelectableSessions: pack.maxSelectableSessions,
            sessionIds: sessionIds,
          );
        } else {
          await PackService.updatePack(
            token: widget.token,
            eventId: eventId,
            packId: pack.id!,
            name: pack.name,
            price: pack.price,
            currency: pack.currency,
            paymentType: pack.paymentType,
            paymentDetails: pack.paymentDetails,
            bizumConcept: pack.bizumConcept,
            packType: pack.packType,
            approvalMode: pack.approvalMode,
            maxSelectableSessions: pack.maxSelectableSessions,
            sessionIds: sessionIds,
          );
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setLoading(false);
    }
  }

  String _formatDatetime(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  bool _validateStep(int step) {
    switch (step) {
      case 0:
        return _basicInfoFormKey.currentState!.validate();
      case 1:
        if (_styles.isEmpty) {
          _showError('Añade al menos un estilo');
          return false;
        }
        return true;
      case 2:
        return _descriptionFormKey.currentState!.validate();
      case 3:
        if (_sessions.isEmpty) {
          _showError('Añade al menos una sesión');
          return false;
        }
        if (_sessions.any(
          (s) => s.startDatetime == null || s.endDatetime == null,
        )) {
          _showError('Todas las sesiones necesitan una fecha');
          return false;
        }
        return true;
      case 4:
        if (!_hasEffectiveCoverImage && !_hasEffectiveCoverVideo) {
          _showError('Selecciona una imagen o un video de portada');
          return false;
        }
        return true;
      case 5:
        if (_reservationChoice == null) {
          _showError('Indica si necesitas gestionar reservas');
          return false;
        }
        if (_reservationChoice == true && _packs.isEmpty) {
          _showError('Añade al menos un pack');
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  void _goToNextStep() {
    if (!_validateStep(_currentStep)) return;
    if (_currentStep == _stepCount - 1) {
      _submit();
      return;
    }
    _stepController.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _goToPreviousStep() {
    _stepController.previousPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar evento' : 'Crear evento'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            _buildStepDots(),
            const SizedBox(height: 8),
            Expanded(
              child: PageView(
                controller: _stepController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _currentStep = i),
                children: [
                  _buildBasicInfoStep(),
                  _buildStyleStep(),
                  _buildDescriptionStep(),
                  _buildSessionsStep(),
                  _buildCoverStep(),
                  _buildPacksStep(),
                  _buildReviewStep(),
                ],
              ),
            ),
            _buildStepNavBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepDots() {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        _stepCount,
        (i) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _currentStep == i
                ? colorScheme.primary
                : colorScheme.outlineVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildStepNavBar() {
    final isLastStep = _currentStep == _stepCount - 1;
    final busy = _isSubmitting || _isSavingTemplate;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        children: [
          Row(
            children: [
              if (_currentStep > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : _goToPreviousStep,
                    child: const Text('Atrás'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: _currentStep > 0 ? 1 : 2,
                child: FilledButton(
                  onPressed: busy ? null : _goToNextStep,
                  child: _isSubmitting && isLastStep
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isLastStep ? _submitLabel : 'Siguiente'),
                ),
              ),
            ],
          ),
          if (isLastStep) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: busy ? null : _saveAsTemplate,
                child: _isSavingTemplate
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Guardar como plantilla'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBasicInfoStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _basicInfoFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('Nombre del evento'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(hintText: 'Nombre del evento'),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Requerido' : null,
            ),
            const SizedBox(height: 24),
            CountryCityPicker(
              initialCountry: _selectedCountry,
              initialCity: _selectedCity,
              onCountryChanged: (v) => setState(() => _selectedCountry = v),
              onCityChanged: (v) => setState(() => _selectedCity = v),
            ),
            const SizedBox(height: 24),
            _label('Categoría'),
            const SizedBox(height: 8),
            DropdownButtonFormField<EventType>(
              value: _eventType,
              items: EventType.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                  .toList(),
              onChanged: (v) => setState(() {
                if (v != null) _eventType = v;
              }),
            ),
            if (_eventType == EventType.other) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _customEventTypeController,
                decoration: const InputDecoration(
                  hintText: '¿De qué tipo de evento se trata?',
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (v) =>
                    _eventType == EventType.other &&
                        (v == null || v.trim().isEmpty)
                    ? 'Requerido'
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStyleStep() {
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _label('Estilo'),
              const SizedBox(width: 8),
              Text(
                '(${_styles.length}/3)',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _styleSearchController,
            decoration: InputDecoration(
              hintText: 'Buscar estilo...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _styleSearchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(_styleSearchController.clear),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          () {
            final query = _styleSearchController.text.trim().toLowerCase();
            final isSearching = query.isNotEmpty;
            final categories = isSearching
                ? _styleCategories.entries
                      .map(
                        (e) => MapEntry(
                          e.key,
                          e.value
                              .where((n) => n.toLowerCase().contains(query))
                              .toList(),
                        ),
                      )
                      .where((e) => e.value.isNotEmpty)
                      .toList()
                : _styleCategories.entries.toList();
            if (isSearching && categories.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Sin resultados para "${_styleSearchController.text.trim()}"',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: colorScheme.outline),
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final category in categories) ...[
                  InkWell(
                    onTap: isSearching
                        ? null
                        : () => setState(() {
                            if (!_expandedStyleCategories.remove(
                              category.key,
                            )) {
                              _expandedStyleCategories.add(category.key);
                            }
                          }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              category.key,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (!isSearching)
                            Icon(
                              _expandedStyleCategories.contains(category.key)
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: colorScheme.outline,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (isSearching ||
                      _expandedStyleCategories.contains(category.key)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: category.value
                          .map(
                            (name) => FilterChip(
                              label: Text(name),
                              selected: _styles.contains(name),
                              onSelected: (_) => _toggleStyle(name),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ],
            );
          }(),
          _label('¿No está en la lista?'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _styleInputController,
                  decoration: InputDecoration(
                    hintText: _styles.length >= 3
                        ? 'Máximo de estilos alcanzado'
                        : 'Escribe tu propio estilo...',
                  ),
                  enabled: _styles.length < 3,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _addStyle(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed:
                    _styles.length < 3 &&
                        _styleInputController.text.trim().isNotEmpty
                    ? _addStyle
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_styles.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Elegidos', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _styles
                  .map(
                    (s) => InputChip(
                      label: Text(s),
                      onDeleted: () => setState(() => _styles.remove(s)),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDescriptionStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _descriptionFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('Descripción'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Describe el evento...',
                alignLabelWithHint: true,
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Requerido' : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionsStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Sesiones'),
          const SizedBox(height: 12),
          _ActionOptionCard(
            icon: Icons.event_outlined,
            title: 'Fecha específica',
            subtitle: 'Añade sesiones con fecha y hora propias, una a una',
            onTap: () => _openSessionSheet(),
          ),
          const SizedBox(height: 12),
          _ActionOptionCard(
            icon: Icons.repeat,
            title: 'Horario recurrente',
            subtitle:
                'Define un horario semanal y genera varias sesiones a la vez',
            onTap: _openRecurringSchedule,
          ),
          if (_sessions.isNotEmpty) ...[
            const SizedBox(height: 24),
            ..._sessions.asMap().entries.map((entry) {
              final i = entry.key;
              final s = entry.value;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => _openSessionSheet(existing: s),
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text(s.name),
                  subtitle: Text(
                    s.startDatetime == null || s.endDatetime == null
                        ? 'Sin fecha — pulsa para fijarla'
                        : '${_formatDatetime(s.startDatetime!)} → ${_formatDatetime(s.endDatetime!)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: s.startDatetime == null || s.endDatetime == null
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _removeSession(s),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildCoverStep() {
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Portada'),
          const SizedBox(height: 4),
          Text(
            'Añade una imagen, un video, o ambos',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
          const SizedBox(height: 8),
          Container(
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                PageView(
                  onPageChanged: (i) => setState(() => _coverPage = i),
                  children: [
                    _buildCoverSlot(
                      hasMedia: _hasEffectiveCoverImage,
                      preview: _coverImageFile != null
                          ? Image.file(_coverImageFile!, fit: BoxFit.contain)
                          : (_isEditing && widget.event!.coverImageUrl != null
                                ? Image.network(
                                    ApiConfig.mediaUrl(
                                      widget.event!.coverImageUrl!,
                                    ),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 40,
                                    ),
                                  )
                                : const SizedBox.shrink()),
                      addIcon: Icons.add_photo_alternate_outlined,
                      addLabel: 'Añadir imagen',
                      onAdd: _pickCoverImage,
                      onChange: _pickCoverImage,
                      onRemove: _clearCoverImage,
                    ),
                    _buildCoverSlot(
                      hasMedia: _hasEffectiveCoverVideo,
                      preview: _coverVideoFile != null
                          ? VideoPlayerView(filePath: _coverVideoFile!.path)
                          : (_isEditing && widget.event!.coverVideoUrl != null
                                ? VideoPlayerView(
                                    networkUrl: ApiConfig.mediaUrl(
                                      widget.event!.coverVideoUrl!,
                                    ),
                                  )
                                : const SizedBox.shrink()),
                      addIcon: Icons.videocam_outlined,
                      addLabel: 'Añadir video',
                      onAdd: _pickCoverVideo,
                      onChange: _pickCoverVideo,
                      onRemove: _clearCoverVideo,
                    ),
                  ],
                ),
                Positioned(
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      2,
                      (i) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _coverPage == i
                              ? colorScheme.primary
                              : Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPacksStep() {
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('¿Necesitas gestionar reservas?'),
          const SizedBox(height: 12),
          _ReservationCard(
            label: 'No, publicar sin reservas',
            icon: Icons.public,
            selected: _reservationChoice == false,
            onTap: () => _setReservationChoice(false),
          ),
          const SizedBox(height: 10),
          _ReservationCard(
            label: 'Sí, quiero gestionar reservas',
            icon: Icons.confirmation_number_outlined,
            selected: _reservationChoice == true,
            onTap: () => _setReservationChoice(true),
          ),
          if (_reservationChoice == true) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _label('Packs'),
                if (_packs.isNotEmpty)
                  TextButton.icon(
                    onPressed: _sessions.isEmpty
                        ? null
                        : () => _openPackSheet(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Añadir'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_sessions.isEmpty)
              Text(
                'Añade al menos una sesión antes de crear un pack',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colorScheme.error),
              )
            else if (_packs.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Un pack agrupa sesiones y su precio - el alumno lo reserva y paga a través de él',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _openPackSheet(),
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: const Text('Añadir pack'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._packs.asMap().entries.map((entry) {
                final i = entry.key;
                final p = entry.value;
                final priceLabel =
                    '${p.price.toStringAsFixed(2)} ${p.currency} · ${p.paymentType.label}';
                final packTypeLabel = p.packType == PackType.customizable
                    ? '${p.packType.label} (máx. ${p.maxSelectableSessions} sesiones)'
                    : p.packType.label;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => _openPackSheet(existing: p),
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(p.name),
                    subtitle: Text(
                      '$priceLabel · $packTypeLabel',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removePack(p),
                    ),
                  ),
                );
              }),
          ],
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: [
              _label('Configuración adicional'),
              const SizedBox(width: 8),
              Text(
                '(Opcional)',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Solicitar número de teléfono'),
            subtitle: const Text(
              'Pide el teléfono del alumno al hacer la reserva',
            ),
            value: _requiresPhoneNumber,
            onChanged: (v) => setState(() => _requiresPhoneNumber = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Términos y condiciones'),
            subtitle: const Text(
              'Sube un PDF con tus términos y condiciones para este evento',
            ),
            value: _includeTerms,
            onChanged: (v) => _setIncludeTerms(v),
          ),
          if (_includeTerms) ...[
            const SizedBox(height: 8),
            if (_hasEffectiveTerms)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(
                    _termsPdfFile != null
                        ? _termsPdfFile!.path.split(RegExp(r'[\\/]')).last
                        : 'PDF ya subido',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _clearTermsPdf,
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: _pickTermsPdf,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Subir PDF'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildReviewStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Revisar y publicar'),
          const SizedBox(height: 16),
          _reviewRow('Nombre', _titleController.text),
          _reviewRow(
            'Ubicación',
            [
              _selectedCity,
              _selectedCountry,
            ].where((s) => s.isNotEmpty).join(', '),
          ),
          _reviewRow('Categoría', _eventType.label),
          _reviewRow('Estilo', _styles.join(', ')),
          _reviewRow('Sesiones', '${_sessions.length}'),
          _reviewRow(
            'Reservas',
            _reservationChoice == true
                ? 'Sí (${_packs.length} pack${_packs.length == 1 ? '' : 's'})'
                : _reservationChoice == false
                ? 'No'
                : 'Sin elegir',
          ),
          if (_isEditing) ...[
            const SizedBox(height: 24),
            _label('Estado'),
            const SizedBox(height: 8),
            DropdownButtonFormField<EventStatus>(
              value: _status,
              items: EventStatus.values
                  .where((t) => t != EventStatus.draft)
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                  .toList(),
              onChanged: (v) => setState(() {
                if (v != null) _status = v;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reviewRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    ),
  );

  Widget _label(String text) =>
      Text(text, style: Theme.of(context).textTheme.titleSmall);
}

class _InfoSection extends StatelessWidget {
  final String title;
  final String body;
  final String? example;

  const _InfoSection({required this.title, required this.body, this.example});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(body, style: Theme.of(context).textTheme.bodyMedium),
        if (example != null) ...[
          const SizedBox(height: 8),
          Text(
            example!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      ],
    );
  }
}

/// A tappable card with an icon, a title and a short explanation - used for
/// one-off actions that need a bit more context than a plain button label
/// (e.g. choosing how to create sessions), as opposed to [_ReservationCard]
/// which represents a persistent selected/unselected choice.
class _ActionOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colorScheme.onPrimaryContainer),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onPrimaryContainer.withValues(
                        alpha: 0.75,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ReservationCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: selected ? colorScheme.primary : colorScheme.onSurface,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatFullDatetime(DateTime dt) =>
    '${dt.day}/${dt.month}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

/// Configures a weekly recurrence (day of week + time range, repeated over
/// a date range) and generates the matching list of [_SessionDraft]s, shown
/// as a preview before the caller adds them to the event's session list.
class _RecurringScheduleScreen extends StatefulWidget {
  // Pre-fills the weekly rules - e.g. when reusing a template whose sessions
  // came from this same screen, so the organizer only has to pick a new
  // date range instead of recreating every weekly slot from scratch.
  final List<_WeeklySlotDraft> initialSlots;

  const _RecurringScheduleScreen({this.initialSlots = const []});

  @override
  State<_RecurringScheduleScreen> createState() =>
      _RecurringScheduleScreenState();
}

class _RecurringScheduleScreenState extends State<_RecurringScheduleScreen> {
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  late final List<_WeeklySlotDraft> _slots = List.of(widget.initialSlots);
  List<_SessionDraft>? _preview;

  String _fmtDate(DateTime? d) =>
      d == null ? 'Seleccionar' : '${d.day}/${d.month}/${d.year}';

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  int _timeOfDayToMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickRangeStart() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _rangeStart ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      locale: const Locale('es', 'ES'),
    );
    if (date == null) return;
    setState(() {
      _rangeStart = date;
      if (_rangeEnd != null && _rangeEnd!.isBefore(date)) _rangeEnd = null;
    });
  }

  Future<void> _pickRangeEnd() async {
    final firstDate = _rangeStart ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _rangeEnd ?? firstDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 365 * 2)),
      locale: const Locale('es', 'ES'),
    );
    if (date == null) return;
    setState(() => _rangeEnd = date);
  }

  void _removeSlot(_WeeklySlotDraft slot) =>
      setState(() => _slots.remove(slot));

  Future<void> _openSlotSheet({_WeeklySlotDraft? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final capacityCtrl = TextEditingController(
      text: existing?.capacity != null ? existing!.capacity.toString() : '',
    );
    int weekday = existing?.weekday ?? DateTime.monday;
    TimeOfDay? startTime = existing?.startTime;
    TimeOfDay? endTime = existing?.endTime;
    bool isUnlimited = existing?.isUnlimitedCapacity ?? true;
    List<AddressSuggestion> addressSuggestions = [];
    Timer? addressDebounce;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickStartTime() async {
              final time = await showTimePicker(
                context: ctx,
                initialTime: startTime ?? TimeOfDay.now(),
                initialEntryMode: TimePickerEntryMode.inputOnly,
              );
              if (time == null) return;
              setSheetState(() => startTime = time);
            }

            Future<void> pickEndTime() async {
              final time = await showTimePicker(
                context: ctx,
                initialTime: endTime ?? TimeOfDay.now(),
                initialEntryMode: TimePickerEntryMode.inputOnly,
              );
              if (time == null) return;
              setSheetState(() => endTime = time);
            }

            void onAddressChanged(String value) {
              setSheetState(() {});
              addressDebounce?.cancel();
              addressDebounce = Timer(
                const Duration(milliseconds: 400),
                () async {
                  final results = await AddressService.search(value);
                  if (ctx.mounted) {
                    setSheetState(() => addressSuggestions = results);
                  }
                },
              );
            }

            void selectAddress(AddressSuggestion suggestion) {
              addressCtrl.text = suggestion.displayName;
              setSheetState(() => addressSuggestions = []);
            }

            final capacityValid =
                isUnlimited ||
                (capacityCtrl.text.trim().isNotEmpty &&
                    int.tryParse(capacityCtrl.text.trim()) != null &&
                    int.parse(capacityCtrl.text.trim()) > 0);
            final nameEmpty = nameCtrl.text.trim().isEmpty;
            final addressEmpty = addressCtrl.text.trim().isEmpty;
            final timeInvalid =
                startTime == null ||
                endTime == null ||
                _timeOfDayToMinutes(endTime!) <=
                    _timeOfDayToMinutes(startTime!);

            final canSave =
                !nameEmpty && !addressEmpty && !timeInvalid && capacityValid;

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null ? 'Nuevo horario' : 'Editar horario',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Día de la semana',
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _weekdayLabels.entries
                        .map(
                          (e) => ChoiceChip(
                            label: Text(e.value),
                            selected: weekday == e.key,
                            onSelected: (_) =>
                                setSheetState(() => weekday = e.key),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nombre de la sesión *',
                      errorText: nameEmpty ? 'Requerido' : null,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                      labelText: 'Dirección *',
                      errorText: addressEmpty ? 'Requerido' : null,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: onAddressChanged,
                  ),
                  if (addressSuggestions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      constraints: const BoxConstraints(maxHeight: 160),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: addressSuggestions.length,
                        itemBuilder: (_, i) {
                          final suggestion = addressSuggestions[i];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.place_outlined, size: 18),
                            title: Text(
                              suggestion.displayName,
                              style: Theme.of(ctx).textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => selectAddress(suggestion),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: pickStartTime,
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: Text(
                      'Hora de inicio *: ${startTime == null ? 'Seleccionar' : _fmtTime(startTime!)}',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: pickEndTime,
                    icon: const Icon(Icons.stop_outlined),
                    label: Text(
                      'Hora de fin *: ${endTime == null ? 'Seleccionar' : _fmtTime(endTime!)}',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  if (timeInvalid && startTime != null && endTime != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'La hora de fin debe ser posterior a la de inicio',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Capacidad ilimitada'),
                    value: isUnlimited,
                    onChanged: (v) => setSheetState(() {
                      isUnlimited = v;
                      if (v) capacityCtrl.clear();
                    }),
                  ),
                  if (!isUnlimited) ...[
                    const SizedBox(height: 4),
                    TextField(
                      controller: capacityCtrl,
                      decoration: InputDecoration(
                        labelText: 'Capacidad (nº de personas) *',
                        errorText: !capacityValid
                            ? 'Introduce un número mayor que 0'
                            : null,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: canSave
                        ? () {
                            setState(() {
                              if (existing != null) {
                                existing.weekday = weekday;
                                existing.name = nameCtrl.text.trim();
                                existing.startTime = startTime!;
                                existing.endTime = endTime!;
                                existing.address = addressCtrl.text.trim();
                                existing.isUnlimitedCapacity = isUnlimited;
                                existing.capacity = isUnlimited
                                    ? null
                                    : int.parse(capacityCtrl.text.trim());
                              } else {
                                _slots.add(
                                  _WeeklySlotDraft(
                                    weekday: weekday,
                                    name: nameCtrl.text.trim(),
                                    startTime: startTime!,
                                    endTime: endTime!,
                                    address: addressCtrl.text.trim(),
                                    isUnlimitedCapacity: isUnlimited,
                                    capacity: isUnlimited
                                        ? null
                                        : int.parse(capacityCtrl.text.trim()),
                                  ),
                                );
                              }
                            });
                            Navigator.pop(ctx);
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      existing == null ? 'Añadir horario' : 'Guardar horario',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<_SessionDraft> _generate() {
    final start = _rangeStart!;
    final end = DateTime(
      _rangeEnd!.year,
      _rangeEnd!.month,
      _rangeEnd!.day,
      23,
      59,
    );
    final generated = <_SessionDraft>[];
    for (final slot in _slots) {
      var cursor = DateTime(start.year, start.month, start.day);
      while (cursor.weekday != slot.weekday) {
        cursor = cursor.add(const Duration(days: 1));
      }
      while (!cursor.isAfter(end)) {
        generated.add(
          _SessionDraft(
            name: slot.name,
            startDatetime: DateTime(
              cursor.year,
              cursor.month,
              cursor.day,
              slot.startTime.hour,
              slot.startTime.minute,
            ),
            endDatetime: DateTime(
              cursor.year,
              cursor.month,
              cursor.day,
              slot.endTime.hour,
              slot.endTime.minute,
            ),
            address: slot.address,
            isUnlimitedCapacity: slot.isUnlimitedCapacity,
            capacity: slot.capacity,
            recurringWeekday: slot.weekday,
            recurringStartTime: slot.startTime,
            recurringEndTime: slot.endTime,
          ),
        );
        cursor = cursor.add(const Duration(days: 7));
      }
    }
    generated.sort((a, b) => a.startDatetime!.compareTo(b.startDatetime!));
    return generated;
  }

  void _showPreview() {
    if (_rangeStart == null || _rangeEnd == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige la fecha de inicio y de fin')),
      );
      return;
    }
    if (_rangeEnd!.isBefore(_rangeStart!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La fecha de fin no puede ser anterior a la de inicio'),
        ),
      );
      return;
    }
    if (_slots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Añade al menos un horario semanal')),
      );
      return;
    }
    setState(() => _preview = _generate());
  }

  @override
  Widget build(BuildContext context) {
    return _preview != null ? _buildPreview() : _buildConfig();
  }

  Widget _buildConfig() {
    return Scaffold(
      appBar: AppBar(title: const Text('Horario recurrente')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Rango de fechas del evento',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _pickRangeStart,
                    child: Text('Desde: ${_fmtDate(_rangeStart)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _pickRangeEnd,
                    child: Text('Hasta: ${_fmtDate(_rangeEnd)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Horarios semanales',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (_slots.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => _openSlotSheet(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Añadir'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_slots.isEmpty)
              OutlinedButton.icon(
                onPressed: () => _openSlotSheet(),
                icon: const Icon(Icons.repeat),
                label: const Text('Añadir horario'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              )
            else
              ..._slots.map(
                (slot) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => _openSlotSheet(existing: slot),
                    leading: CircleAvatar(
                      child: Text(
                        _weekdayLabels[slot.weekday]!.substring(0, 2),
                      ),
                    ),
                    title: Text(slot.name),
                    subtitle: Text(
                      '${_weekdayLabels[slot.weekday]} · ${_fmtTime(slot.startTime)} - ${_fmtTime(slot.endTime)}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removeSlot(slot),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _showPreview,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Generar vista previa'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final sessions = _preview!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vista previa'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => setState(() => _preview = null),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Se crearán ${sessions.length} sesiones',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SessionsSection<_SessionDraft>(
                  title: 'Sesiones generadas',
                  items: sessions,
                  startOf: (s) => s.startDatetime!,
                  cardBuilder: (s) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(s.name),
                      subtitle: Text(
                        '${_formatFullDatetime(s.startDatetime!)} → ${_formatFullDatetime(s.endDatetime!)}',
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(sessions),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Confirmar y crear sesiones'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
