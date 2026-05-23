import 'package:flutter/material.dart';

import '../models/parking_slot.dart';
import '../theme/app_colors.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final SlotStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      SlotStatus.available => ('Available', AppColors.available),
      SlotStatus.occupied => ('Occupied', AppColors.occupied),
      SlotStatus.reserved => ('Reserved', AppColors.reserved),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.9)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : color.withValues(alpha: 0.95),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}