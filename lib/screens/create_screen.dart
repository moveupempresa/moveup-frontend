import '../constants/atryum_typography.dart';
import 'package:flutter/material.dart';
import '../widgets/atryum_card.dart';
import '../widgets/atryum_controls.dart';
import '../constants/atryum_style.dart';

import '../models/event_template.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/event_template_service.dart';
import 'event_form_screen.dart';
import 'settings/pro_plan_screen.dart';

class CreateScreen extends StatefulWidget {
  final User user;
  final String token;

  final ValueChanged<User>? onPlanChanged;
  const CreateScreen({
    super.key,
    required this.user,
    required this.token,
    this.onPlanChanged,
  });

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  late User _user;
  List<EventTemplate>? _templates;
  bool _loadingTemplates = false;
  String? _templatesError;

  static const _months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    if (_isPro) _loadTemplates();
  }

  @override
  void didUpdateWidget(CreateScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user.subscriptionPlan != oldWidget.user.subscriptionPlan &&
        widget.user.subscriptionPlan != _user.subscriptionPlan) {
      _user = widget.user;
      if (_isPro) _loadTemplates();
    }
  }

  bool get _isPro => _user.subscriptionPlan == SubscriptionPlan.pro;

  Future<void> _loadTemplates() async {
    setState(() {
      _loadingTemplates = true;
      _templatesError = null;
    });
    try {
      final templates = await EventTemplateService.getMyTemplates(
        token: widget.token,
      );
      if (mounted) setState(() => _templates = templates);
    } on AuthException catch (e) {
      if (mounted) setState(() => _templatesError = e.message);
    } finally {
      if (mounted) setState(() => _loadingTemplates = false);
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day} ${_months[local.month - 1]}. ${local.year}';
  }

  Future<void> _openTemplate(EventTemplate template) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            EventFormScreen(token: widget.token, template: template),
      ),
    );
  }

  Future<void> _deleteTemplate(EventTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar plantilla?'),
        content: Text(
          'Se eliminará la plantilla "${template.name}". Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await EventTemplateService.deleteTemplate(
        token: widget.token,
        templateId: template.id,
      );
      _loadTemplates();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _goToPro() async {
    final updated = await Navigator.of(context).push<User>(
      MaterialPageRoute(
        builder: (_) => ProPlanScreen(
          token: widget.token,
          subscriptionPlan: _user.subscriptionPlan,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => _user = updated);
    widget.onPlanChanged?.call(updated);
    if (_isPro) _loadTemplates();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const AtryumTitle('Crear')),
      body: _isPro ? _buildProContent() : _buildFreeContent(),
    );
  }

  Widget _buildProContent() {
    final lightCover = !AtryumStyle(context).dark;
    final ink = lightCover ? AtryumStyle.black : AtryumStyle.white;
    final supportingInk = lightCover
        ? AtryumStyle.graphite
        : AtryumStyle.platinum;
    return RefreshIndicator(
      onRefresh: _loadTemplates,
      child: ListView(
        padding: const EdgeInsets.all(AtryumStyle.inset),
        children: [
          AtryumCard(
            photo: true,
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            child: Stack(
              children: [
                const Positioned.fill(child: AtryumCover(creating: true)),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => EventFormScreen(token: widget.token),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AtryumActionIcon(
                            Icons.add_rounded,
                            liquidGlass: true,
                          ),
                          const SizedBox(height: 40),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Evento',
                                  style: AtryumTypography.heading(
                                    30,
                                    heavy: true,
                                  ).copyWith(color: ink),
                                ),
                              ),
                              Icon(Icons.arrow_forward_rounded, color: ink),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Clase, workshop, battle, fiesta y más',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: supportingInk),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ..._buildTemplatesSection(),
        ],
      ),
    );
  }

  List<Widget> _buildTemplatesSection() {
    if (_loadingTemplates && _templates == null) {
      return const [
        SizedBox(height: 32),
        Center(child: CircularProgressIndicator()),
      ];
    }
    if (_templatesError != null && _templates == null) {
      return [
        const SizedBox(height: 24),
        Text('No se pudieron cargar las plantillas'),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: _loadTemplates,
            child: const Text('Reintentar'),
          ),
        ),
      ];
    }
    final templates = _templates ?? [];
    if (templates.isEmpty) return const [];

    return [
      const SizedBox(height: 24),
      Text('Plantillas', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      ...templates.map(
        (template) => AtryumCard(
          child: ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(
              template.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('Creada el ${_formatDate(template.createdAt)}'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Eliminar plantilla',
              onPressed: () => _deleteTemplate(template),
            ),
            onTap: () => _openTemplate(template),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildFreeContent() {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.workspace_premium, size: 64, color: colorScheme.primary),
            const SizedBox(height: 24),
            Text(
              'Solo para usuarios Pro',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Crea y publica eventos, gestiona reservas y mucho más con el plan Pro.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _goToPro,
              icon: const Icon(Icons.workspace_premium_outlined),
              label: const Text('Actualizar a Pro'),
              style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
            ),
          ],
        ),
      ),
    );
  }
}
