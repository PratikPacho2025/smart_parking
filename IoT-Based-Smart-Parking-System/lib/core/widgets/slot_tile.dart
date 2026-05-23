import 'package:flutter/material.dart';

import '../models/parking_slot.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class SlotTile extends StatelessWidget {
  const SlotTile({
    super.key,
    required this.slot,
    required this.onTap,
    this.isSelected = false,
  });

  final ParkingSlot slot;
  final VoidCallback onTap;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final color = switch (slot.status) {
      SlotStatus.available => AppColors.available,
      SlotStatus.occupied => AppColors.occupied,
      SlotStatus.reserved => AppColors.reserved,
    };

    return Semantics(
      label: 'Parking slot ${slot.id}, ${slot.status.name}',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: color.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.24 : 0.18),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: isSelected ? Theme.of(context).colorScheme.primary : color,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  slot.id,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  slot.status.name.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}