import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/tasks_state.dart';

class SortFilterBar extends StatelessWidget {
  final TaskFilter selectedFilter;
  final void Function(TaskFilter) onFilterChanged;

  const SortFilterBar({
    super.key,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: TaskFilter.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = TaskFilter.values[index];
          final selected = filter == selectedFilter;
          return FilterChip(
            label: Text(
              filter.label,
              style: GoogleFonts.inter(fontSize: 12),
            ),
            selected: selected,
            onSelected: (_) => onFilterChanged(filter),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}
