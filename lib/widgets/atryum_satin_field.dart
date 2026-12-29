import 'package:flutter/material.dart';

class AtryumSatinField extends StatefulWidget {
  const AtryumSatinField({super.key, required this.child});
  final Widget child;
  @override
  State<AtryumSatinField> createState() => _AtryumSatinFieldState();
}

class _AtryumSatinFieldState extends State<AtryumSatinField> {
  bool _focused = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary;
    final top = dark ? const Color(0xb0373a40) : const Color(0xebffffff);
    final bottom = dark ? const Color(0xca202226) : const Color(0xbce8edf2);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              if (dark) Color.alphaBlend(const Color(0x0affffff), top),
              Color.lerp(top, tint, _focused ? .12 : 0)!,
              bottom,
            ],
            stops: dark ? const [0, .22, 1] : null,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .36 : .084),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            if (_focused)
              BoxShadow(color: tint.withValues(alpha: .18), blurRadius: 14),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
