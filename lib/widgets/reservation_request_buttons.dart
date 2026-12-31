import 'package:flutter/material.dart';

class ReservationRequestButtons extends StatelessWidget {
  const ReservationRequestButtons({
    super.key,
    required this.onAccept,
    required this.onReject,
  });

  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = theme.brightness == Brightness.dark
        ? Colors.green.shade300
        : Colors.green.shade800;
    return Wrap(
      spacing: 4,
      children: [
        TextButton(
          onPressed: onAccept,
          style: TextButton.styleFrom(foregroundColor: green),
          child: const Text('Aceptar'),
        ),
        TextButton(
          onPressed: onReject,
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          child: const Text('Rechazar'),
        ),
      ],
    );
  }
}
