import 'package:flutter/material.dart';
import '../../widgets/atryum_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/user.dart';
import '../../services/app_location_service.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage_service.dart';
import '../../services/push_notification_service.dart';
import '../../services/user_service.dart';
import '../favorite_styles_screen.dart';
import '../login_screen.dart';
import 'change_email_screen.dart';

const _pushNotificationsPrefKey = 'push_notifications_enabled';

class AccountScreen extends StatefulWidget {
  final String token;
  final User user;

  const AccountScreen({super.key, required this.token, required this.user});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _pushNotifications = true;
  bool _isChangingUsername = false;
  bool _isChangingPhone = false;
  late User _user;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadPushPreference();
  }

  Future<void> _loadPushPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_pushNotificationsPrefKey) ?? true;
    if (mounted) setState(() => _pushNotifications = enabled);
  }

  Future<void> _togglePushNotifications(bool enabled) async {
    setState(() => _pushNotifications = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pushNotificationsPrefKey, enabled);
    if (enabled) {
      await PushNotificationService.registerDevice(widget.token);
    } else {
      await PushNotificationService.unregisterDevice(widget.token);
    }
  }

  Future<void> _toggleAutomaticReminders(bool enabled) async {
    final previous = _user.remindersEnabled;
    setState(() => _user = _user.copyWith(remindersEnabled: enabled));
    try {
      await UserService.changeNotificationPreferences(
        token: widget.token,
        remindersEnabled: enabled,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _user = _user.copyWith(remindersEnabled: previous));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar la preferencia')),
        );
      }
    }
  }

  Future<void> _logout() async {
    await PushNotificationService.unregisterDevice(widget.token);
    await AuthStorageService.clearToken();
    await AppLocationService.saveTab(0);
    await AppLocationService.saveOpenEvent(null);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _changeUsername() async {
    final controller = TextEditingController(text: _user.username);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cambiar nombre de usuario'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre de usuario'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final newUsername = controller.text.trim();
    if (newUsername == _user.username) return;

    setState(() => _isChangingUsername = true);
    try {
      final updatedUser = await UserService.changeUsername(
        token: widget.token,
        username: newUsername,
      );
      if (!mounted) return;
      setState(() => _user = updatedUser);
      Navigator.of(context).pop(_user);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isChangingUsername = false);
    }
  }

  Future<void> _changePhone() async {
    final controller = TextEditingController(text: _user.phone ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Número de teléfono'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Teléfono',
            hintText: '+34 600 000 000',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final newPhone = controller.text.trim();
    if (newPhone.isEmpty || newPhone == _user.phone) return;

    setState(() => _isChangingPhone = true);
    try {
      final updatedUser = await UserService.changePhone(
        token: widget.token,
        phone: newPhone,
      );
      if (!mounted) return;
      setState(() => _user = updatedUser);
      Navigator.of(context).pop(_user);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isChangingPhone = false);
    }
  }

  Future<void> _editFavoriteStyles() async {
    final updatedUser = await Navigator.of(context).push<User>(
      MaterialPageRoute(
        builder: (_) => FavoriteStylesScreen(token: widget.token, user: _user),
      ),
    );
    if (updatedUser != null && mounted) {
      setState(() => _user = updatedUser);
      Navigator.of(context).pop(_user);
    }
  }

  Future<void> _changeEmail() async {
    final updatedUser = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChangeEmailScreen(token: widget.token)),
    );
    if (updatedUser != null && mounted) {
      setState(() => _user = updatedUser);
      Navigator.of(context).pop(_user);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar cuenta'),
        content: const Text(
          '¿Estás seguro? Esta acción es irreversible y eliminará todos tus datos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await UserService.deleteAccount(token: widget.token);
      await AuthStorageService.clearToken();
      await AppLocationService.saveTab(0);
      await AppLocationService.saveOpenEvent(null);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AtryumScaffold(
      appBar: AppBar(title: const Text('Cuenta')),
      body: ListView(
        children: [
          _sectionHeader('Información de cuenta'),
          AtryumGroup(
            children: [
              ListTile(
                leading: _isChangingUsername
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_outline),
                title: const Text('Cambiar nombre de usuario'),
                subtitle: Text(_user.username),
                trailing: const Icon(Icons.chevron_right),
                onTap: _isChangingUsername ? null : _changeUsername,
              ),
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Cambiar correo electrónico'),
                subtitle: Text(_user.email),
                trailing: const Icon(Icons.chevron_right),
                onTap: _changeEmail,
              ),
              ListTile(
                leading: _isChangingPhone
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.phone_outlined),
                title: const Text('Teléfono'),
                subtitle: Text(_user.phone ?? 'Añadir número'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _isChangingPhone ? null : _changePhone,
              ),
              ListTile(
                leading: const Icon(Icons.nightlife_outlined),
                title: const Text('Estilos favoritos'),
                subtitle: Text(
                  _user.favoriteStyles.isEmpty
                      ? 'Elige tus estilos de baile'
                      : _user.favoriteStyles.join(', '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _editFavoriteStyles,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _sectionHeader('Notificaciones'),
          AtryumGroup(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Notificaciones push'),
                subtitle: const Text('Recibe alertas en tu dispositivo'),
                value: _pushNotifications,
                onChanged: _togglePushNotifications,
              ),
              SwitchListTile(
                secondary: const Icon(Icons.alarm_outlined),
                title: const Text('Recordatorios automáticos'),
                subtitle: const Text('Aviso antes de tus clases y eventos'),
                value: _user.remindersEnabled,
                onChanged: _toggleAutomaticReminders,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton(
              onPressed: _logout,
              child: const Text('Cerrar sesión'),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(color: Theme.of(context).colorScheme.error),
              ),
              onPressed: _deleteAccount,
              child: const Text('Eliminar cuenta'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
