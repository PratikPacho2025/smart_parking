import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/models/parking_slot.dart';
import '../../core/services/user_profile_service.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/smart_parking_logo.dart';
import '../auth/auth_screen.dart';
import '../prediction/prediction_screen.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({super.key});

  static const String route = '/dashboard';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedBuilder(
        animation: appController.state,
        builder: (context, _) {
          final state = appController.state;
          final occupancyRatio = state.totalSlots == 0
              ? 0.0
              : state.occupiedSlots / state.totalSlots;

          return SafeArea(
            child: Column(
              children: [
                const _PageLoadReveal(
                  delayMs: 20,
                  beginOffset: Offset(0, -0.03),
                  child: _TopNavBar(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PageLoadReveal(
                          delayMs: 90,
                          child: _DashboardTitle(bestTime: state.bestTimeToPark),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PageLoadReveal(
                          delayMs: 170,
                          child: _StatsRow(
                            total: state.totalSlots,
                            available: state.availableSlots,
                            occupied: state.occupiedSlots,
                            reserved: state.reservedSlots,
                            occupancyRatio: occupancyRatio,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PageLoadReveal(
                          delayMs: 250,
                          child: _MainPanels(slots: state.slots),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TopNavBar extends StatelessWidget {
  const _TopNavBar();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appController.themeMode,
      builder: (context, mode, _) {
        final isDark = mode == ThemeMode.dark;
        return LayoutBuilder(builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 760;
          return Container(
            height: isNarrow ? 60 : 76,
            padding: EdgeInsets.symmetric(horizontal: isNarrow ? AppSpacing.md : AppSpacing.lg),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                bottom: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB)),
              ),
            ),
            child: Row(
              children: [
                _BrandHeader(isCompact: isNarrow),
                const Spacer(),
                if (!isNarrow) ...[
                  _TopTab(
                    label: 'Dashboard',
                    selected: true,
                    onTap: () {},
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _TopTab(
                    label: 'AI Predictions',
                    selected: false,
                    onTap: () => Navigator.pushNamed(context, PredictionScreen.route),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _ThemeToggleChip(isDark: isDark),
                  const SizedBox(width: AppSpacing.sm),
                  _UserProfileChip(isDark: isDark),
                ] else ...[
                  PopupMenuButton<int>(
                    tooltip: 'Menu',
                    icon: const Icon(Icons.menu),
                    onSelected: (value) {
                      if (value == 1) return; // Dashboard
                      if (value == 2) Navigator.pushNamed(context, PredictionScreen.route);
                      if (value == 3) appController.toggleTheme();
                      if (value == 4) showDialog<void>(context: context, builder: (_) => const _UserProfileDialog());
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem<int>(value: 1, child: Text('Dashboard')),
                      PopupMenuItem<int>(value: 2, child: Text('AI Predictions')),
                      PopupMenuItem<int>(value: 3, child: Text('Toggle theme')),
                      PopupMenuItem<int>(value: 4, child: Text('Profile')),
                    ],
                  ),
                ],
              ],
            ),
          );
        });
      },
    );
  }
}

class _UserProfileChip extends StatelessWidget {
  const _UserProfileChip({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return const SizedBox.shrink();
    }

    final profileService = UserProfileService();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        if (user == null) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: profileService.watchCurrentUserProfile(),
          builder: (context, profileSnapshot) {
            final profile = _asStringKeyMap(profileSnapshot.data?.data());
            final fallbackName = (user.email ?? 'User').split('@').first;
            final displayName = (profile['displayName'] is String)
                ? profile['displayName'] as String
                : fallbackName;

            return PopupMenuButton<int>(
              tooltip: 'Profile actions',
              onSelected: (value) async {
                if (value == 1) {
                  showDialog<void>(
                    context: context,
                    builder: (_) => const _UserProfileDialog(),
                  );
                  return;
                }
                if (value == 2) {
                  await FirebaseAuth.instance.signOut();
                  if (!context.mounted) {
                    return;
                  }
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    AuthScreen.route,
                    (route) => false,
                  );
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<int>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(user.email ?? '-', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<int>(
                  value: 1,
                  child: Row(
                    children: [
                      Icon(Icons.person_outline),
                      SizedBox(width: 8),
                      Text('Profile details'),
                    ],
                  ),
                ),
                const PopupMenuItem<int>(
                  value: 2,
                  child: Row(
                    children: [
                      Icon(Icons.logout, color: Color(0xFFDC2626)),
                      SizedBox(width: 8),
                      Text('Logout', style: TextStyle(color: Color(0xFFDC2626))),
                    ],
                  ),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 18,
                      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF4B5563),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      displayName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1F2937),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _UserProfileDialog extends StatelessWidget {
  const _UserProfileDialog();

  @override
  Widget build(BuildContext context) {
    final profileService = UserProfileService();
    final profileStream = profileService.watchCurrentUserProfile();
    final activityStream = profileService.watchRecentActivity(limit: 8);
    final currentUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

    return Dialog(
      child: LayoutBuilder(builder: (context, constraints) {
        final double maxWidth = math.min(520, MediaQuery.of(context).size.width - 48).toDouble();
        return Container(
          width: maxWidth,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('User Profile', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Recent profile and activity history for multi-user tracking',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (profileStream == null || currentUser == null)
              const Text('Firebase user not signed in.')
            else
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: profileStream,
                builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('Profile load failed. Check Firestore rules and Firebase project setup.');
                    }
                  final profile = _asStringKeyMap(snapshot.data?.data());
                  final email = (profile['email'] is String)
                      ? profile['email'] as String
                      : (currentUser.email ?? '-');
                  final displayName = (profile['displayName'] is String)
                      ? profile['displayName'] as String
                      : email.split('@').first;
                  final version = (profile['profileVersion'] != null)
                      ? profile['profileVersion'].toString()
                      : '1';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Name: $displayName'),
                      const SizedBox(height: 4),
                      Text('Email: $email'),
                      const SizedBox(height: 4),
                      Text('Profile Version: $version'),
                    ],
                  );
                },
              ),
            const SizedBox(height: AppSpacing.md),
            Text('Recent Changes', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            if (activityStream == null)
              const Text('No activity stream available.')
            else
              SizedBox(
                height: 220,
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: activityStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('Activity load failed. Check Firestore permissions.'),
                      );
                    }
                    final docs = snapshot.data?.docs ?? const [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('No changes logged yet.'));
                    }

                    return ListView.separated(
                      itemCount: docs.length,
                      separatorBuilder: (_, dividerIndex) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _asStringKeyMap(docs[index].data());
                        final action = item['action']?.toString() ?? 'unknown';
                        final at = item['createdAt']?.toString() ?? '';
                        return ListTile(
                          dense: true,
                          title: Text(action),
                          subtitle: Text(at),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

Map<String, dynamic> _asStringKeyMap(Object? raw) {
  if (raw is Map<String, dynamic>) {
    return raw;
  }
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return <String, dynamic>{};
}

class _ThemeToggleChip extends StatelessWidget {
  const _ThemeToggleChip({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: appController.toggleTheme,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          child: Row(
            children: [
              Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                size: 16,
                color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF334155),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                isDark ? 'Light mode' : 'Dark mode',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF334155),
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.isCompact});

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SmartParkingLogo(size: 36, borderRadius: 10),
        const SizedBox(width: AppSpacing.sm),
        Text(
          'Smart Parking',
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? AppColors.textPrimaryDark : null,
              ),
        ),
        if (!isCompact) ...[
          const SizedBox(width: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, size: 8, color: Color(0xFF22C55E)),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'System online',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'AI Optimized',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF334155),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: selected
                        ? (isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1F2937))
                        : const Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 2,
              width: 52,
              color: selected ? const Color(0xFF334155) : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardTitle extends StatelessWidget {
  const _DashboardTitle({required this.bestTime});

  final String bestTime;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isNarrow = constraints.maxWidth < 860;
        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Parking dashboard',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Real-time monitoring and slot management',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
            ),
          ],
        );

        final bestTimeCard = _SimplePanel(
          width: isNarrow ? double.infinity : 280,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome, color: Color(0xFF475569)),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NEXT BEST TIME',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$bestTime am',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                          ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: isDark ? const Color(0xFF475569) : const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  '39% full',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        );

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleBlock, const SizedBox(height: AppSpacing.md), bestTimeCard],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: titleBlock), const SizedBox(width: AppSpacing.lg), bestTimeCard],
        );
      },
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.total,
    required this.available,
    required this.occupied,
    required this.reserved,
    required this.occupancyRatio,
  });

  final int total;
  final int available;
  final int occupied;
  final int reserved;
  final double occupancyRatio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 1200
            ? 4
            : constraints.maxWidth > 760
                ? 2
                : 1;
        final width = (constraints.maxWidth - ((columns - 1) * AppSpacing.md)) / columns;

        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            _MetricCard(
              width: width,
              bg: const Color(0xFFE2E8F0),
              title: 'TOTAL SLOTS',
              value: '$total',
              caption: null,
              icon: Icons.directions_car_outlined,
              iconColor: const Color(0xFF9CA3AF),
            ),
            _MetricCard(
              width: width,
              bg: const Color(0xFF16A34A),
              title: 'AVAILABLE',
              value: '$available',
              caption: '${(available / math.max(total, 1) * 100).toStringAsFixed(1)}% of total',
              icon: Icons.show_chart,
              iconColor: Colors.white.withValues(alpha: 0.35),
              foreground: Colors.white,
            ),
            _MetricCard(
              width: width,
              bg: const Color(0xFFDC2626),
              title: 'OCCUPIED',
              value: '$occupied',
              caption: '${(occupancyRatio * 100).toStringAsFixed(1)}% of total',
              icon: Icons.error_outline,
              iconColor: Colors.white.withValues(alpha: 0.35),
              foreground: Colors.white,
            ),
            _MetricCard(
              width: width,
              bg: const Color(0xFFF59E0B),
              title: 'RESERVED',
              value: '$reserved',
              caption: '${(reserved / math.max(total, 1) * 100).toStringAsFixed(1)}% of total',
              icon: Icons.access_time,
              iconColor: Colors.white.withValues(alpha: 0.35),
              foreground: Colors.white,
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.bg,
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.iconColor,
    this.foreground = const Color(0xFF0F172A),
  });

  final double width;
  final Color bg;
  final String title;
  final String value;
  final String? caption;
  final IconData icon;
  final Color iconColor;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width < 220 ? 220 : width,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    caption!,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: foreground.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
          ),
          Icon(icon, size: 64, color: iconColor),
        ],
      ),
    );
  }
}

class _MainPanels extends StatelessWidget {
  const _MainPanels({required this.slots});

  final List<ParkingSlot> slots;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth > 1120;

        if (!sideBySide) {
          return Column(
            children: [
              _ParkingSlotsPanel(slots: slots),
              const SizedBox(height: AppSpacing.md),
              const _AiInsightsPanel(),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: _ParkingSlotsPanel(slots: slots)),
            const SizedBox(width: AppSpacing.md),
            const Expanded(flex: 4, child: _AiInsightsPanel()),
          ],
        );
      },
    );
  }
}

class _ParkingSlotsPanel extends StatelessWidget {
  const _ParkingSlotsPanel({required this.slots});

  final List<ParkingSlot> slots;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return _SimplePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Parking slots',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Click on an available slot to reserve',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardMinWidth = constraints.maxWidth > 980
                  ? 230.0
                  : constraints.maxWidth > 700
                      ? 205.0
                      : 170.0;
              final crossAxisCount = (constraints.maxWidth / cardMinWidth).floor().clamp(1, 4);
              const spacing = AppSpacing.sm;
              final itemWidth = (constraints.maxWidth - (crossAxisCount - 1) * spacing) / crossAxisCount;
              final childAspectRatio = itemWidth / 170;

              return GridView.builder(
                itemCount: slots.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: spacing,
                  crossAxisSpacing: spacing,
                  childAspectRatio: childAspectRatio,
                ),
                itemBuilder: (context, index) {
                  final slot = slots[index];
                  return _SlotInfoCard(
                    slot: slot,
                    index: index,
                    reservedBy: appController.state.reservedByFor(slot.id),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SlotInfoCard extends StatelessWidget {
  const _SlotInfoCard({
    required this.slot,
    required this.index,
    this.reservedBy,
  });

  final ParkingSlot slot;
  final int index;
  final String? reservedBy;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final statusColor = switch (slot.status) {
      SlotStatus.available => AppColors.available,
      SlotStatus.occupied => AppColors.occupied,
      SlotStatus.reserved => AppColors.reserved,
    };
    final distance = 5 + ((index * 17) % 172);
    final updated = DateTime.now().subtract(Duration(minutes: ((index * 2) % 41) + 1));

    return InkWell(
      onTap: () {
        appController.state.selectSlot(slot);
        if (slot.status == SlotStatus.occupied) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This slot is occupied right now.')),
          );
          return;
        }
        showDialog<void>(
          context: context,
          barrierColor: Colors.black.withValues(alpha: 0.55),
          builder: (_) => _ReserveSlotDialog(slot: slot),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1F2E45) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isDark ? const Color(0xFF3A4C67) : const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.07),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.directions_car_outlined, size: 18, color: isDark ? const Color(0xFFB6C2D6) : const Color(0xFF94A3B8)),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    slot.id,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                        ),
                  ),
                ),
                _StatusPill(
                  label: _slotStatusLabel(slot.status),
                  color: statusColor,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.straighten, size: 16, color: isDark ? const Color(0xFFB6C2D6) : const Color(0xFF94A3B8)),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '$distance cm',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: isDark ? const Color(0xFFA8B6CC) : const Color(0xFF64748B),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.access_time, size: 16, color: isDark ? const Color(0xFFB6C2D6) : const Color(0xFF94A3B8)),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Updated ${_formatClock(updated)}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: isDark ? const Color(0xFFA8B6CC) : const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            if (slot.status == SlotStatus.reserved && reservedBy != null && reservedBy!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Divider(height: 12, color: isDark ? const Color(0xFF3A4C67) : const Color(0xFFE2E8F0)),
              Text(
                'Reserved by\n$reservedBy',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isDark ? const Color(0xFFA8B6CC) : const Color(0xFF64748B),
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _slotStatusLabel(SlotStatus status) {
    return switch (status) {
      SlotStatus.available => 'Available',
      SlotStatus.occupied => 'Occupied',
      SlotStatus.reserved => 'Reserved',
    };
  }

  String _formatClock(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $suffix';
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ReserveSlotDialog extends StatelessWidget {
  const _ReserveSlotDialog({required this.slot});

  final ParkingSlot slot;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: LayoutBuilder(
        builder: (context, c) {
          final isNarrow = c.maxWidth < 420;
          final double maxWidth = math.min(560, MediaQuery.of(context).size.width - 32).toDouble();
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: const Color(0xFFDCFCE7),
                        ),
                        child: const Icon(Icons.check, size: 18, color: Color(0xFF16A34A)),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Reserve parking slot',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF111827),
                              ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Color(0xFF4B5563)),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Confirm your parking reservation',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (isNarrow)
                    Column(
                      children: [
                        _DialogInfoField(
                          label: 'Slot ID',
                          value: slot.id,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const _DialogInfoField(
                          label: 'Status',
                          value: 'Available',
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _DialogInfoField(
                            label: 'Slot ID',
                            value: slot.id,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        const Expanded(
                          child: _DialogInfoField(
                            label: 'Status',
                            value: 'Available',
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        _DialogMetricRow(
                          title: 'Reservation duration',
                          value: '15 minutes',
                          isNarrow: isNarrow,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _DialogMetricRow(
                          title: 'Auto-expiry',
                          value: 'Enabled',
                          isNarrow: isNarrow,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (isNarrow)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ElevatedButton(
                          onPressed: () {
                            appController.state.selectSlot(slot);
                            appController.state.reserveSelectedSlot(
                              duration: const Duration(minutes: 15),
                            );
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Slot ${slot.id} reserved successfully.')),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            backgroundColor: const Color(0xFF334155),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Confirm reservation'),
                        ),
                      ],
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(98, 44),
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ElevatedButton(
                          onPressed: () {
                            appController.state.selectSlot(slot);
                            appController.state.reserveSelectedSlot(
                              duration: const Duration(minutes: 15),
                            );
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Slot ${slot.id} reserved successfully.')),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(180, 44),
                            backgroundColor: const Color(0xFF334155),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Confirm reservation'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DialogInfoField extends StatelessWidget {
  const _DialogInfoField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(0xFF64748B),
              ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: const Color(0xFF111827),
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _DialogMetricRow extends StatelessWidget {
  const _DialogMetricRow({required this.title, required this.value, this.isNarrow = false});

  final String title;
  final String value;
  final bool isNarrow;

  @override
  Widget build(BuildContext context) {
    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFF111827),
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
        ),
        const Spacer(),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: const Color(0xFF111827),
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _AiInsightsPanel extends StatelessWidget {
  const _AiInsightsPanel();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final points = appController.state.slots.isEmpty
        ? <double>[]
        : appController.state.slots
            .asMap()
            .entries
            .take(6)
            .map((entry) => 0.34 + (entry.key * 0.08) - (entry.key == 4 ? 0.1 : 0))
            .toList();

    return _SimplePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF475569)),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'AI Insights',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Predicted occupancy for next 6 hours',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 190,
            child: CustomPaint(
              painter: _LineForecastPainter(
                points: points,
                lineColor: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              _TimeLabel(label: '11:00 am'),
              _TimeLabel(label: '12:00 pm'),
              _TimeLabel(label: '01:00 pm'),
              _TimeLabel(label: '02:00 pm'),
              _TimeLabel(label: '03:00 pm'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.pushNamed(context, PredictionScreen.route),
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('View Full Forecast'),
              style: FilledButton.styleFrom(
                backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                foregroundColor: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

class _LineForecastPainter extends CustomPainter {
  const _LineForecastPainter({required this.points, required this.lineColor});

  final List<double> points;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final framePaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;

    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), framePaint);

    if (points.length < 2) {
      return;
    }

    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final x = i * (size.width / (points.length - 1));
      final normalized = points[i].clamp(0.1, 0.95);
      final y = size.height * (1 - normalized);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = (i - 1) * (size.width / (points.length - 1));
        final prevNorm = points[i - 1].clamp(0.1, 0.95);
        final prevY = size.height * (1 - prevNorm);
        final controlX = (prevX + x) / 2;
        path.cubicTo(controlX, prevY, controlX, y, x, y);
      }
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 4
      ..color = lineColor;

    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _LineForecastPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.lineColor != lineColor;
  }
}

class _SimplePanel extends StatelessWidget {
  const _SimplePanel({required this.child, this.width});

  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B263B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PageLoadReveal extends StatefulWidget {
  const _PageLoadReveal({
    required this.child,
    required this.delayMs,
    this.beginOffset = const Offset(0, 0.02),
  });

  final Widget child;
  final int delayMs;
  final Offset beginOffset;

  @override
  State<_PageLoadReveal> createState() => _PageLoadRevealState();
}

class _PageLoadRevealState extends State<_PageLoadReveal> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: widget.delayMs), () {
      if (mounted) {
        setState(() {
          _visible = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
      opacity: _visible ? 1 : 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        offset: _visible ? Offset.zero : widget.beginOffset,
        child: widget.child,
      ),
    );
  }
}
