import 'package:flutter/material.dart';

import 'atryum_glass.dart';

class SignupActionButton extends StatelessWidget {
  final bool isFull;
  final bool isSignedUp;
  final bool isWaitlisted;
  final bool isPending;
  final bool isAwaitingPayment;
  final bool isPast;
  final bool isLoading;
  final bool isExpandable;
  final bool isExpanded;
  final String defaultLabel;
  final IconData? payIcon;
  final String? payTooltip;
  final VoidCallback? onPay;
  final VoidCallback onToggleSignUp;
  final VoidCallback onToggleWaitlist;

  const SignupActionButton({
    super.key,
    required this.isFull,
    required this.isSignedUp,
    required this.isWaitlisted,
    this.isPending = false,
    this.isAwaitingPayment = false,
    this.isPast = false,
    required this.isLoading,
    this.isExpandable = false,
    this.isExpanded = false,
    this.defaultLabel = 'Reservar',
    this.payIcon,
    this.payTooltip,
    this.onPay,
    required this.onToggleSignUp,
    required this.onToggleWaitlist,
  });

  Widget _button(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
    String? tooltip,
    bool filled = false,
  }) {
    final button = filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: AtryumGlass(context).primaryAction(
              FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor:
                    ThemeData.estimateBrightnessForColor(color) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
              ),
            ),
          )
        : FilledButton.tonalIcon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: FilledButton.styleFrom(
              foregroundColor: color,
              backgroundColor: color.withValues(alpha: 0.12),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
          );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.all(10),
        child: SizedBox(
          height: 18,
          width: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    final outline = Theme.of(context).colorScheme.outline;
    // Once it's past, no action applies any more - not just reserving, but
    // also cancelling, paying, or leaving a waitlist for it.
    if (isPast) {
      return Tooltip(
        message: 'Este evento ya ha finalizado',
        child: FilledButton.tonalIcon(
          onPressed: null,
          icon: const Icon(Icons.event_busy_outlined, size: 18),
          label: const Text('Finalizado'),
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
        ),
      );
    }
    if (isPending) {
      return _button(
        context,
        icon: Icons.hourglass_top,
        label: 'Pendiente',
        color: primary,
        tooltip: 'Solicitud pendiente de aprobación · toca para cancelar',
        onPressed: onToggleSignUp,
      );
    }
    if (isAwaitingPayment) {
      if (onPay != null) {
        return _button(
          context,
          icon: payIcon ?? Icons.payment,
          label: 'Pagar',
          color: Colors.amber.shade800,
          tooltip: payTooltip,
          onPressed: onPay!,
        );
      }
      return _button(
        context,
        icon: Icons.hourglass_bottom,
        label: 'Pago pendiente',
        color: Colors.amber.shade800,
        tooltip: 'Esperando tu pago · toca para cancelar',
        onPressed: onToggleSignUp,
      );
    }
    if (isFull && !isSignedUp) {
      return _button(
        context,
        icon: isWaitlisted
            ? Icons.notifications_active
            : Icons.notifications_none,
        label: isWaitlisted ? 'Cancelar' : 'Avisarme',
        color: isWaitlisted ? primary : outline,
        tooltip: isWaitlisted
            ? 'Cancelar aviso de disponibilidad'
            : 'Avisarme si hay un cupo disponible',
        onPressed: onToggleWaitlist,
      );
    }
    if (isExpandable && !isSignedUp) {
      return _button(
        context,
        icon: isExpanded ? Icons.expand_less : Icons.checklist,
        label: isExpanded ? 'Ocultar' : 'Elegir sesiones',
        color: isExpanded ? primary : outline,
        onPressed: onToggleSignUp,
      );
    }
    if (isSignedUp) {
      final error = Theme.of(context).colorScheme.error;
      return OutlinedButton(
        onPressed: onToggleSignUp,
        style: OutlinedButton.styleFrom(
          foregroundColor: error,
          backgroundColor: Colors.transparent,
          side: BorderSide(color: error),
          shape: const StadiumBorder(),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        ),
        child: const Text('Cancelar reserva'),
      );
    }
    return _button(
      context,
      icon: Icons.check_circle_outline,
      label: defaultLabel,
      color: primary,
      filled: true,
      onPressed: onToggleSignUp,
    );
  }
}
