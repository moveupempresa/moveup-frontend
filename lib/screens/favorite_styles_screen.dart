import 'package:flutter/material.dart';
import '../widgets/atryum_controls.dart';

import '../models/profile.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../widgets/style_category_picker.dart';
import 'home_screen.dart';

/// Carries what's needed to continue onboarding into [HomeScreen] once
/// styles are picked (or skipped) - only passed when this screen is shown
/// right after signup, not when reopened later from Ajustes to edit.
class FavoriteStylesOnboardingArgs {
  final Profile profile;
  final String token;

  const FavoriteStylesOnboardingArgs({
    required this.profile,
    required this.token,
  });
}

/// "¿Qué estilos de danza te interesan?" - shown once right after signup
/// (skippable, then reachable again from Ajustes to edit the same list).
class FavoriteStylesScreen extends StatefulWidget {
  final String token;
  final User user;
  final FavoriteStylesOnboardingArgs? onboarding;

  const FavoriteStylesScreen({
    super.key,
    required this.token,
    required this.user,
    this.onboarding,
  });

  @override
  State<FavoriteStylesScreen> createState() => _FavoriteStylesScreenState();
}

class _FavoriteStylesScreenState extends State<FavoriteStylesScreen> {
  late final Set<String> _selected = Set.of(widget.user.favoriteStyles);
  bool _isSaving = false;

  void _toggle(String style) {
    setState(() {
      if (!_selected.remove(style)) _selected.add(style);
    });
  }

  Future<User?> _save() async {
    setState(() => _isSaving = true);
    try {
      return await UserService.changeFavoriteStyles(
        token: widget.token,
        favoriteStyles: _selected.toList(),
      );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
      return null;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _goHome(User user) {
    final onboarding = widget.onboarding!;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          user: user,
          profile: onboarding.profile,
          token: onboarding.token,
        ),
      ),
    );
  }

  Future<void> _continue() async {
    final updated = await _save();
    if (updated == null || !mounted) return;
    if (widget.onboarding != null) {
      _goHome(updated);
    } else {
      Navigator.of(context).pop(updated);
    }
  }

  void _skip() => _goHome(widget.user);

  @override
  Widget build(BuildContext context) {
    final isOnboarding = widget.onboarding != null;
    return AtryumScaffold(
      appBar: AppBar(
        title: const Text('Estilos favoritos'),
        automaticallyImplyLeading: !isOnboarding,
        actions: [
          if (isOnboarding)
            TextButton(
              onPressed: _isSaving ? null : _skip,
              child: const Text('Ahora no'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¿Qué estilos de danza te interesan?',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Selecciona tus favoritos para descubrir tu mundo dentro de Atryum. Podrás cambiarlos cuando quieras.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 24),
                    StyleCategoryPicker(selected: _selected, onToggle: _toggle),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                onPressed: _isSaving ? null : _continue,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(isOnboarding ? 'Continuar' : 'Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
