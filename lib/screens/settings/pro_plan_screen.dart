import 'package:flutter/material.dart';
import '../../widgets/atryum_controls.dart';

import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';

class ProPlanScreen extends StatefulWidget {
  final String token;
  final SubscriptionPlan subscriptionPlan;

  const ProPlanScreen({
    super.key,
    required this.token,
    required this.subscriptionPlan,
  });

  @override
  State<ProPlanScreen> createState() => _ProPlanScreenState();
}

class _ProPlanScreenState extends State<ProPlanScreen> {
  bool _isUpgrading = false;

  static const _features = [
    (Icons.event_outlined, 'Publicar eventos'),
    (Icons.book_online_outlined, 'Gestionar reservas'),
    (Icons.checklist_outlined, 'Control asistencia'),
    (Icons.build_outlined, 'Herramientas profesionales'),
  ];

  bool get _isPro => widget.subscriptionPlan == SubscriptionPlan.pro;

  Future<void> _changePlan() async {
    if (_isPro) {
      await _downgrade();
    } else {
      await _upgrade();
    }
  }

  Future<void> _downgrade() async {
    setState(() => _isUpgrading = true);
    try {
      final updatedUser = await UserService.downgradeToFree(
        token: widget.token,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updatedUser);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isUpgrading = false);
    }
  }

  // Free during ATRYUM's launch promo - no billing details to collect.
  Future<void> _upgrade() async {
    setState(() => _isUpgrading = true);
    try {
      final updatedUser = await UserService.upgradeToPro(token: widget.token);
      if (!mounted) return;
      Navigator.of(context).pop(updatedUser);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isUpgrading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AtryumScaffold(
      appBar: AppBar(title: const Text('Plan Pro')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              Icons.workspace_premium,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Desbloquea todo con Pro',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (!_isPro) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.celebration_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Durante el lanzamiento de ATRYUM, Pro es gratis: sin datos bancarios ni de facturación.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 32),
            ...(_features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Icon(f.$1, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        f.$2,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
            )),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _isUpgrading ? null : _changePlan,
              child: _isUpgrading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _isPro ? 'Volver al plan gratuito' : 'Activar Pro gratis',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
