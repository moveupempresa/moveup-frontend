import 'package:flutter/material.dart';

import '../constants/dance_styles.dart';

/// Flat, always-expanded rendering of [danceStyleCategories] as selectable
/// chips, plus a free-text field for styles not on the list (added to
/// [selected] the same way) and a summary of everything chosen so far -
/// used where the whole list is short enough to not need the
/// search/collapse behavior the event-creation style picker has.
class StyleCategoryPicker extends StatefulWidget {
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const StyleCategoryPicker({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  @override
  State<StyleCategoryPicker> createState() => _StyleCategoryPickerState();
}

class _StyleCategoryPickerState extends State<StyleCategoryPicker> {
  final _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _addCustom() {
    final value = _customController.text.trim();
    if (value.isEmpty || widget.selected.contains(value)) {
      _customController.clear();
      return;
    }
    widget.onToggle(value);
    setState(_customController.clear);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final category in danceStyleCategories.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              category.key,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: category.value
                .map(
                  (name) => FilterChip(
                    label: Text(name),
                    selected: widget.selected.contains(name),
                    onSelected: (_) => widget.onToggle(name),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        Text(
          '¿No está en la lista?',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customController,
                decoration: const InputDecoration(
                  hintText: 'Escribe tu propio estilo...',
                ),
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _addCustom(),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _customController.text.trim().isEmpty
                  ? null
                  : _addCustom,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Elegidos', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: widget.selected
                .map(
                  (s) => InputChip(
                    label: Text(s),
                    onDeleted: () => widget.onToggle(s),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}
