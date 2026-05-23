import 'dart:async';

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
import '../dashboard/home_dashboard_screen.dart';

class PredictionScreen extends StatelessWidget {
  const PredictionScreen({super.key});

  static const String route = '/prediction';

  @override
  Widget build(BuildContext context) {
    final bool isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDarkTheme ? const Color(0xFF020B1D) : const Color(0xFFF2F7FF),
      body: AnimatedBuilder(
        animation: appController.state,
        builder: (context, _) {
          final bool isDark = Theme.of(context).brightness == Brightness.dark;
          return SafeArea(
            child: Column(
              children: [
                _PageLoadReveal(
                  delayMs: 20,
                  beginOffset: const Offset(0, -0.03),
                  child: _PredictionTopNav(isDark: isDark),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PageLoadReveal(
                          delayMs: 90,
                          child: _PredictionHeader(isDark: isDark),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _PageLoadReveal(
                          delayMs: 160,
                          child: _BestTimeCards(isDark: isDark),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PageLoadReveal(
                          delayMs: 230,
                          child: _ForecastAndPeakPanels(isDark: isDark),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PageLoadReveal(
                          delayMs: 300,
                          child: _LongTermPatternPanel(isDark: isDark),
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

class _PredictionTopNav extends StatelessWidget {
  const _PredictionTopNav({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 860;

        return Container(
          height: isNarrow ? 60 : 76,
          padding: EdgeInsets.symmetric(horizontal: isNarrow ? AppSpacing.md : AppSpacing.lg),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1B263B) : const Color(0xFFFDFEFF),
            border: Border(
              bottom: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFD5E2F3)),
            ),
            boxShadow: isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            children: [
              const SmartParkingLogo(size: 32, borderRadius: 9),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Smart Parking',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.textPrimaryDark : const Color(0xFF111827),
                    ),
              ),
              const Spacer(),
              if (!isNarrow) ...[
                _InfoChip(label: 'System online', icon: Icons.circle, iconSize: 8, isDark: isDark),
                const SizedBox(width: AppSpacing.xs),
                _InfoChip(label: 'AI Optimized', icon: Icons.auto_awesome, iconSize: 14, isDark: isDark),
                const SizedBox(width: AppSpacing.md),
                _NavTab(
                  text: 'Dashboard',
                  selected: false,
                  isDark: isDark,
                  onTap: () => Navigator.pushReplacementNamed(context, HomeDashboardScreen.route),
                ),
                const SizedBox(width: AppSpacing.sm),
                _NavTab(
                  text: 'AI Predictions',
                  selected: true,
                  isDark: isDark,
                  onTap: () {},
                ),
                const SizedBox(width: AppSpacing.md),
                _PredictionUserProfileChip(isDark: isDark),
              ] else ...[
                PopupMenuButton<int>(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu),
                  onSelected: (value) async {
                    if (value == 1) {
                      Navigator.pushReplacementNamed(context, HomeDashboardScreen.route);
                      return;
                    }
                    if (value == 2) {
                      return;
                    }
                    if (value == 3) {
                      showDialog<void>(
                        context: context,
                        builder: (_) => const _PredictionProfileDialog(),
                      );
                      return;
                    }
                    if (value == 4) {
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
                  itemBuilder: (context) => const [
                    PopupMenuItem<int>(value: 1, child: Text('Dashboard')),
                    PopupMenuItem<int>(value: 2, child: Text('AI Predictions')),
                    PopupMenuItem<int>(value: 3, child: Text('Profile')),
                    PopupMenuItem<int>(value: 4, child: Text('Logout')),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PredictionProfileDialog extends StatelessWidget {
  const _PredictionProfileDialog();

  @override
  Widget build(BuildContext context) {
    final service = UserProfileService();
    final profileStream = service.watchCurrentUserProfile();
    final currentUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 32),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: currentUser == null
              ? const Text('Firebase user not signed in.')
              : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: profileStream,
                  builder: (context, snapshot) {
                    final profile = snapshot.data?.data() ?? <String, dynamic>{};
                    final email = (profile['email'] as String?) ?? currentUser.email ?? '-';
                    final displayName = (profile['displayName'] as String?) ?? email.split('@').first;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(email, style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: AppSpacing.md),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _PredictionUserProfileChip extends StatelessWidget {
  const _PredictionUserProfileChip({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return const SizedBox.shrink();
    }

    final service = UserProfileService();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        if (user == null) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: service.watchCurrentUserProfile(),
          builder: (context, snapshot) {
            final profile = snapshot.data?.data() ?? <String, dynamic>{};
            final fallbackName = (user.email ?? 'User').split('@').first;
            final displayName = (profile['displayName'] is String)
                ? profile['displayName'] as String
                : fallbackName;

            return PopupMenuButton<int>(
              tooltip: 'Profile actions',
              onSelected: (value) async {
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
                    Icon(Icons.person_outline, size: 18, color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF4B5563)),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      displayName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: isDark ? AppColors.textPrimaryDark : const Color(0xFF111827),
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

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.isDark,
  });

  final String label;
  final IconData icon;
  final double iconSize;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Icon(icon, size: iconSize, color: icon == Icons.circle ? const Color(0xFF22C55E) : const Color(0xFF64748B)),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF475569),
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.text,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              text,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: selected
                        ? (isDark ? AppColors.textPrimaryDark : const Color(0xFF111827))
                        : const Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 78,
              height: 2,
              color: selected ? const Color(0xFF334155) : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _PredictionHeader extends StatelessWidget {
  const _PredictionHeader({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.memory_outlined, size: 15, color: Color(0xFF64748B)),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'ML Engine Active',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF475569),
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Predictive Analytics',
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
              ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Plan your arrival with AI-powered forecasts based on real-time data and\nhistorical patterns.',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Icon(Icons.auto_awesome, size: 23, color: Color(0xFF475569)),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Best Times to Park Today',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BestTimeCards extends StatelessWidget {
  const _BestTimeCards({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final points = [...appController.state.predictionPoints]
      ..sort((a, b) => a.occupancy.compareTo(b.occupancy));

    final source = points.take(3).toList();
    final items = source
        .map(
          (point) => _BestTimeItem(
            time: _formatHour(point.hour),
            available: '~${(24 * (1 - (point.occupancy / 100))).round().clamp(0, 24)}',
            occupancy: point.occupancy,
            confidence: (85 - (point.occupancy / 2)).round().clamp(55, 95),
            good: point.occupancy <= 45,
          ),
        )
        .toList();

    if (items.isEmpty) {
      items.add(
        const _BestTimeItem(
          time: '06:00 am',
          available: '~12',
          occupancy: 50,
          confidence: 70,
          good: false,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 1180
            ? 3
            : constraints.maxWidth > 760
                ? 2
                : 1;
        final width = (constraints.maxWidth - (columns - 1) * AppSpacing.md) / columns;

        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final item in items)
              _BestTimeCard(
                item: item,
                width: width,
                isDark: isDark,
              ),
          ],
        );
      },
    );
  }

  String _formatHour(String hour) {
    final parsed = int.tryParse(hour);
    if (parsed == null) {
      return '$hour:00';
    }
    final hour12 = parsed % 12 == 0 ? 12 : parsed % 12;
    final suffix = parsed >= 12 ? 'pm' : 'am';
    return '${hour12.toString().padLeft(2, '0')}:00 $suffix';
  }
}

class _BestTimeItem {
  const _BestTimeItem({
    required this.time,
    required this.available,
    required this.occupancy,
    required this.confidence,
    required this.good,
  });

  final String time;
  final String available;
  final int occupancy;
  final int confidence;
  final bool good;
}

class _BestTimeCard extends StatelessWidget {
  const _BestTimeCard({
    required this.item,
    required this.width,
    required this.isDark,
  });

  final _BestTimeItem item;
  final double width;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final Color border = item.good ? const Color(0xFFB7E7C3) : const Color(0xFFEFD88B);
    final Color bg = item.good
        ? (isDark ? const Color(0xFF1F3C2A) : const Color(0xFFF2FBF5))
        : (isDark ? const Color(0xFF433A1D) : const Color(0xFFFEFBEF));
    final Color accent = item.good ? const Color(0xFF22C55E) : const Color(0xFFEAB308);

    return Container(
      width: width < 300 ? 300 : width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.good ? Icons.check_circle : Icons.warning_amber_rounded, size: 18, color: accent),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Time', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: const Color(0xFF64748B))),
                    Row(
                      children: [
                        const Icon(Icons.access_time, size: 15, color: Color(0xFF0F172A)),
                        const SizedBox(width: 4),
                        Text(
                          item.time,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Available', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: const Color(0xFF64748B))),
                  Text(
                    item.available,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _MetricLine(label: 'Predicted Occupancy', value: '${item.occupancy}%'),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(label: 'AI Confidence', value: '${item.confidence}% (Medium)', highlight: true),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: item.confidence / 100,
              color: const Color(0xFF334155),
              backgroundColor: const Color(0xFFD5DBE2),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(0xFF64748B),
              ),
        ),
        const Spacer(),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: highlight ? const Color(0xFFD97706) : const Color(0xFF0F172A),
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _ForecastAndPeakPanels extends StatelessWidget {
  const _ForecastAndPeakPanels({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth > 1040;

        if (!sideBySide) {
          return Column(
            children: [
              _ForecastPanel(isDark: isDark),
              const SizedBox(height: AppSpacing.md),
              _PeakHoursPanel(isDark: isDark),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: _ForecastPanel(isDark: isDark)),
            const SizedBox(width: AppSpacing.md),
            Expanded(flex: 3, child: _PeakHoursPanel(isDark: isDark)),
          ],
        );
      },
    );
  }
}

class _ForecastPanel extends StatefulWidget {
  const _ForecastPanel({required this.isDark});

  final bool isDark;

  @override
  State<_ForecastPanel> createState() => _ForecastPanelState();
}

class _ForecastPanelState extends State<_ForecastPanel> {
  int? _activeIndex;
  Offset? _activeLocalPosition;

  @override
  Widget build(BuildContext context) {
    final state = appController.state;
    final points = state.predictionPoints;
    final lineData = points.isNotEmpty
        ? points.map((point) => (point.occupancy / 100).clamp(0.02, 0.99)).toList()
        : <double>[0.5, 0.55, 0.53, 0.49, 0.47, 0.5];
    final showTooltip = _activeIndex != null;
    final fallbackIndex = _indexOfLowest(lineData);
    final focusIndex = ((_activeIndex ?? fallbackIndex).clamp(0, lineData.length - 1)).toInt();
    final focusPercent = (lineData[focusIndex] * 100).round();
    final rangeLow = (focusPercent - 13).clamp(0, 100);
    final rangeHigh = (focusPercent + 13).clamp(0, 100);
    final confidence = (88 - (focusPercent * 0.22)).round().clamp(65, 94);
    final focusHour = points.isNotEmpty && focusIndex < points.length
        ? _formatHourLabel(points[focusIndex].hour)
        : '01:00 am';
    final predictedLineColor = widget.isDark ? Colors.white : const Color(0xFF334155);

    return _SoftPanel(
      isDark: widget.isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '24-Hour Occupancy Forecast',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                    color: widget.isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
                decoration: BoxDecoration(
                  color: state.isRealtimeConnected
                      ? const Color(0x2200C16A)
                      : const Color(0x22EAB308),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: state.isRealtimeConnected
                        ? const Color(0x5500C16A)
                        : const Color(0x55EAB308),
                  ),
                ),
                child: Text(
                  state.isRealtimeConnected ? 'Local realtime feed' : 'Simulation fallback',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: state.isRealtimeConnected
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFEAB308),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'AI-powered predictions with confidence intervals',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 390,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const leftPad = 56.0;
                const rightPad = 16.0;
                const topPad = 12.0;
                const bottomPad = 38.0;
                final plotWidth = constraints.maxWidth - leftPad - rightPad;
                final plotHeight = 330 - topPad - bottomPad;
                final step = lineData.length <= 1 ? 0.0 : plotWidth / (lineData.length - 1);
                final focusX = leftPad + (focusIndex * step);
                final focusY = topPad + ((1 - lineData[focusIndex]) * plotHeight);

                return MouseRegion(
                  onHover: (event) {
                    final nextIndex = _resolveHoverIndex(
                      localDx: event.localPosition.dx,
                      chartWidth: constraints.maxWidth,
                      dataLength: lineData.length,
                    );
                    if (nextIndex != _activeIndex || _activeLocalPosition != event.localPosition) {
                      setState(() {
                        _activeIndex = nextIndex;
                        _activeLocalPosition = event.localPosition;
                      });
                    }
                  },
                  onExit: (_) {
                    if (_activeIndex != null || _activeLocalPosition != null) {
                      setState(() {
                        _activeIndex = null;
                        _activeLocalPosition = null;
                      });
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (event) {
                      setState(() {
                        _activeIndex = _resolveHoverIndex(
                          localDx: event.localPosition.dx,
                          chartWidth: constraints.maxWidth,
                          dataLength: lineData.length,
                        );
                        _activeLocalPosition = event.localPosition;
                      });
                    },
                    onPanUpdate: (event) {
                      final nextIndex = _resolveHoverIndex(
                        localDx: event.localPosition.dx,
                        chartWidth: constraints.maxWidth,
                        dataLength: lineData.length,
                      );
                      if (nextIndex != _activeIndex || _activeLocalPosition != event.localPosition) {
                        setState(() {
                          _activeIndex = nextIndex;
                          _activeLocalPosition = event.localPosition;
                        });
                      }
                    },
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _OccupancyForecastPainter(
                              values: lineData,
                              isDark: widget.isDark,
                              highlightedIndex: showTooltip ? focusIndex : null,
                              predictedLineColor: predictedLineColor,
                            ),
                          ),
                        ),
                        if (showTooltip)
                          Positioned(
                            left: focusX,
                            top: 12,
                            bottom: 60,
                            child: Container(
                              width: 1,
                              decoration: const BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: Color(0xFF94A3B8),
                                    width: 1,
                                    style: BorderStyle.solid,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (showTooltip)
                          Positioned(
                            left: focusX - 6,
                            top: focusY - 6,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFE2E8F0),
                                border: Border.all(color: const Color(0xFF94A3B8), width: 2),
                              ),
                            ),
                          ),
                        if (showTooltip)
                          Positioned(
                            left: _tooltipLeft(
                              constraints.maxWidth,
                              fallbackX: focusX,
                              activeX: _activeLocalPosition?.dx,
                            ),
                            top: _tooltipTop(
                              fallbackY: focusY,
                              activeY: _activeLocalPosition?.dy,
                            ),
                            child: _ForecastTooltipCard(
                              isDark: widget.isDark,
                              hourLabel: focusHour,
                              predicted: focusPercent,
                              rangeLow: rangeLow,
                              rangeHigh: rangeHigh,
                              confidence: confidence,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Wrap(
              spacing: AppSpacing.md,
              children: [
                _LegendItem(label: 'Confidence Interval', color: widget.isDark ? const Color(0xFF4B5563) : const Color(0xFFCBD5E1), dash: true),
                _LegendItem(label: 'Predicted Occupancy', color: predictedLineColor, dash: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _resolveHoverIndex({
    required double localDx,
    required double chartWidth,
    required int dataLength,
  }) {
    if (dataLength <= 1) {
      return 0;
    }
    const leftPad = 56.0;
    const rightPad = 16.0;
    final plotWidth = chartWidth - leftPad - rightPad;
    final step = plotWidth / (dataLength - 1);
    final x = (localDx - leftPad).clamp(0, plotWidth);
    return (x / step).round().clamp(0, dataLength - 1);
  }

  double _tooltipLeft(double chartWidth, {required double fallbackX, double? activeX}) {
    final base = activeX ?? (fallbackX + 16);
    return (base + 14).clamp(10, chartWidth - 260).toDouble();
  }

  double _tooltipTop({required double fallbackY, double? activeY}) {
    final base = activeY ?? (fallbackY - 72);
    return (base - 26).clamp(56, 210).toDouble();
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.color,
    required this.dash,
  });

  final String label;
  final Color color;
  final bool dash;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
          child: dash
              ? const Align(
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 14,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _PeakHoursPanel extends StatelessWidget {
  const _PeakHoursPanel({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final state = appController.state;
    final peaks = _computePeakRanges(state.predictionPoints);

    return _SoftPanel(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFEF4444)),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Predicted Peak Hours',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Periods with >80% occupancy today',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 4),
          Text(
            'Sensors: ${state.occupiedSlots} occupied / ${state.availableSlots} available',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (peaks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1F2B3F) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
              ),
              child: Text(
                'No high congestion windows detected from local predictions.',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
              ),
            )
          else
            for (final peak in peaks.take(3)) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A263A) : const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF7F1D1D).withValues(alpha: isDark ? 0.5 : 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'High Congestion',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: const Color(0xFFDC2626),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatRange(peak.startHour, peak.endHour),
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                                ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF991B1B),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Max ${peak.maxOccupancy}% full',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
        ],
      ),
    );
  }
}

class _ForecastTooltipCard extends StatelessWidget {
  const _ForecastTooltipCard({
    required this.isDark,
    required this.hourLabel,
    required this.predicted,
    required this.rangeLow,
    required this.rangeHigh,
    required this.confidence,
  });

  final bool isDark;
  final String hourLabel;
  final int predicted;
  final int rangeLow;
  final int rangeHigh;
  final int confidence;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF020B1D) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? const Color(0xFF1E293B) : const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hourLabel,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Divider(color: Color(0xFF1E3A5F), height: 14),
          _TooltipMetric(title: 'Predicted', value: '$predicted%', dot: const Color(0xFFE2E8F0)),
          const SizedBox(height: AppSpacing.xs),
          _TooltipMetric(title: 'Range', value: '$rangeLow% - $rangeHigh%', dot: const Color(0xFF334155)),
          const SizedBox(height: AppSpacing.xs),
          _TooltipMetric(title: 'AI Confidence', value: '$confidence%', dot: null),
        ],
      ),
    );
  }
}

class _TooltipMetric extends StatelessWidget {
  const _TooltipMetric({required this.title, required this.value, this.dot});

  final String title;
  final String value;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (dot != null) ...[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(0xFF93C5FD),
              ),
        ),
        const Spacer(),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
        ),
      ],
    );
  }
}

class _PeakRange {
  const _PeakRange({
    required this.startHour,
    required this.endHour,
    required this.maxOccupancy,
  });

  final int startHour;
  final int endHour;
  final int maxOccupancy;
}

List<_PeakRange> _computePeakRanges(List<PredictionPoint> points) {
  if (points.isEmpty) {
    return const <_PeakRange>[];
  }

  const threshold = 80;
  final ranges = <_PeakRange>[];

  int? start;
  int? end;
  int maxOcc = 0;

  for (final point in points) {
    final hour = int.tryParse(point.hour);
    if (hour == null) {
      continue;
    }

    if (point.occupancy >= threshold) {
      start ??= hour;
      end = hour;
      if (point.occupancy > maxOcc) {
        maxOcc = point.occupancy;
      }
      continue;
    }

    if (start != null && end != null) {
      ranges.add(
        _PeakRange(
          startHour: start,
          endHour: (end + 1) % 24,
          maxOccupancy: maxOcc,
        ),
      );
    }
    start = null;
    end = null;
    maxOcc = 0;
  }

  if (start != null && end != null) {
    ranges.add(
      _PeakRange(
        startHour: start,
        endHour: (end + 1) % 24,
        maxOccupancy: maxOcc,
      ),
    );
  }

  ranges.sort((a, b) => b.maxOccupancy.compareTo(a.maxOccupancy));
  return ranges;
}

int _indexOfLowest(List<double> values) {
  if (values.isEmpty) {
    return 0;
  }
  int index = 0;
  double min = values.first;
  for (int i = 1; i < values.length; i++) {
    if (values[i] < min) {
      min = values[i];
      index = i;
    }
  }
  return index;
}

String _formatHourLabel(String hour) {
  final parsed = int.tryParse(hour);
  if (parsed == null) {
    return '$hour:00';
  }
  final h = parsed % 12 == 0 ? 12 : parsed % 12;
  final suffix = parsed >= 12 ? 'pm' : 'am';
  return '${h.toString().padLeft(2, '0')}:00 $suffix';
}

String _formatRange(int startHour, int endHour) {
  return '${_formatHourLabel(startHour.toString())} – ${_formatHourLabel(endHour.toString())}';
}

class _LongTermPatternPanel extends StatelessWidget {
  const _LongTermPatternPanel({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    const dayLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const hourLabels = ['0h', '2h', '4h', '6h', '8h', '10h', '12h', '14h', '16h', '18h', '20h', '22h'];

    final grid = <List<double>>[
      [0.18, 0.2, 0.36, 0.35, 0.34, 0.34, 0.35, 0.62, 0.64, 0.78, 0.9, 0.86, 0.88, 0.79, 0.76, 0.76, 0.76, 0.76, 0.76, 0.64, 0.2, 0.18],
      [0.34, 0.34, 0.33, 0.33, 0.35, 0.34, 0.2, 0.76, 0.9, 0.86, 0.75, 0.74, 0.85, 0.87, 0.84, 0.74, 0.75, 0.86, 0.9, 0.63, 0.2, 0.34],
      [0.34, 0.34, 0.34, 0.34, 0.35, 0.34, 0.2, 0.76, 0.89, 0.87, 0.76, 0.86, 0.86, 0.84, 0.77, 0.76, 0.76, 0.88, 0.9, 0.62, 0.2, 0.34],
      [0.34, 0.34, 0.34, 0.34, 0.35, 0.34, 0.2, 0.75, 0.9, 0.87, 0.76, 0.74, 0.86, 0.87, 0.84, 0.75, 0.76, 0.88, 0.91, 0.62, 0.2, 0.34],
      [0.34, 0.34, 0.34, 0.34, 0.34, 0.34, 0.2, 0.63, 0.9, 0.87, 0.86, 0.76, 0.85, 0.77, 0.76, 0.76, 0.76, 0.87, 0.64, 0.62, 0.2, 0.2],
      [0.34, 0.34, 0.34, 0.34, 0.34, 0.34, 0.2, 0.63, 0.88, 0.87, 0.86, 0.76, 0.86, 0.87, 0.77, 0.76, 0.76, 0.87, 0.88, 0.76, 0.2, 0.34],
      [0.34, 0.34, 0.34, 0.34, 0.35, 0.34, 0.35, 0.2, 0.2, 0.63, 0.76, 0.87, 0.75, 0.86, 0.86, 0.86, 0.76, 0.76, 0.76, 0.76, 0.62, 0.2],
    ];

    return _SoftPanel(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_outlined, color: Color(0xFF64748B)),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Long-term Pattern Analysis',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF15243A) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFDDE3EC)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Historical Patterns',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Average occupancy by day and hour over 30 days',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 1100,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 54),
                          child: Row(
                            children: [
                              for (int i = 0; i < hourLabels.length; i++)
                                const Expanded(
                                  flex: 2,
                                  child: SizedBox(),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 54),
                          child: Row(
                            children: [
                              for (int i = 0; i < hourLabels.length; i++)
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    hourLabels[i],
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          color: const Color(0xFF64748B),
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (int row = 0; row < dayLabels.length; row++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 54,
                                  child: Text(
                                    dayLabels[row],
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          color: const Color(0xFF64748B),
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  child: Row(
                                    children: [
                                      for (final value in grid[row])
                                        Expanded(
                                          child: AspectRatio(
                                            aspectRatio: 1.08,
                                            child: Container(
                                              margin: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: _heatColor(value),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Low',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ...[
                      const Color(0xFFBFE5CB),
                      const Color(0xFF4ED281),
                      const Color(0xFFF2C811),
                      const Color(0xFFF97316),
                      const Color(0xFFEF4444),
                    ].map(
                      (color) => Container(
                        width: 20,
                        height: 20,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'High',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _heatColor(double value) {
    if (value < 0.20) {
      return const Color(0xFFBFE5CB);
    }
    if (value < 0.45) {
      return const Color(0xFF4ED281);
    }
    if (value < 0.7) {
      return const Color(0xFFF2C811);
    }
    if (value < 0.83) {
      return const Color(0xFFF97316);
    }
    return const Color(0xFFEF4444);
  }
}

class _SoftPanel extends StatelessWidget {
  const _SoftPanel({required this.child, required this.isDark});

  final Widget child;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B263B) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFD8E3F2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.26 : 0.08),
            blurRadius: isDark ? 14 : 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _OccupancyForecastPainter extends CustomPainter {
  const _OccupancyForecastPainter({
    required this.values,
    required this.isDark,
    required this.highlightedIndex,
    required this.predictedLineColor,
  });

  final List<double> values;
  final bool isDark;
  final int? highlightedIndex;
  final Color predictedLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 56.0;
    const rightPad = 16.0;
    const topPad = 12.0;
    const bottomPad = 38.0;
    final plotWidth = size.width - leftPad - rightPad;
    final plotHeight = size.height - topPad - bottomPad;

    final axisPaint = Paint()
      ..color = isDark ? const Color(0xFF475569) : const Color(0xFFD1D5DB)
      ..strokeWidth = 1;

    final gridTextStyle = TextStyle(
      color: const Color(0xFF64748B),
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );

    for (int i = 0; i < 5; i++) {
      final t = i / 4;
      final y = topPad + plotHeight * t;
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + plotWidth, y), axisPaint);

      final label = '${(100 - (t * 100)).round()}%';
      final tp = TextPainter(
        text: TextSpan(text: label, style: gridTextStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(8, y - 8));
    }

    if (values.length < 2) {
      return;
    }

    final points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = leftPad + (i * (plotWidth / (values.length - 1)));
      final y = topPad + ((1 - values[i]) * plotHeight);
      points.add(Offset(x, y));
    }

    final bandPath = Path()..moveTo(points.first.dx, points.first.dy + 26);
    for (int i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final cur = points[i];
      final cx = (prev.dx + cur.dx) / 2;
      bandPath.cubicTo(cx, prev.dy + 26, cx, cur.dy + 26, cur.dx, cur.dy + 26);
    }
    for (int i = points.length - 1; i >= 0; i--) {
      final cur = points[i];
      if (i == points.length - 1) {
        bandPath.lineTo(cur.dx, cur.dy - 20);
      } else {
        final next = points[i + 1];
        final cx = (next.dx + cur.dx) / 2;
        bandPath.cubicTo(cx, next.dy - 20, cx, cur.dy - 20, cur.dx, cur.dy - 20);
      }
    }
    bandPath.close();

    canvas.drawPath(
      bandPath,
      Paint()
        ..color = isDark ? const Color(0xFF64748B).withValues(alpha: 0.25) : const Color(0xFFCBD5E1).withValues(alpha: 0.45)
        ..style = PaintingStyle.fill,
    );

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final cur = points[i];
      final cx = (prev.dx + cur.dx) / 2;
      linePath.cubicTo(cx, prev.dy, cx, cur.dy, cur.dx, cur.dy);
    }

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = predictedLineColor;
    canvas.drawPath(linePath, linePaint);

    final pointFill = Paint()..color = isDark ? const Color(0xFF1B263B) : Colors.white;
    final pointStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = predictedLineColor;

    for (final p in points) {
      canvas.drawCircle(p, 3.8, pointFill);
      canvas.drawCircle(p, 3.8, pointStroke);
    }

    if (highlightedIndex != null && highlightedIndex! >= 0 && highlightedIndex! < points.length) {
      final highlighted = points[highlightedIndex!];
      final glow = Paint()
        ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(highlighted, 10, glow);
      canvas.drawCircle(highlighted, 5.2, pointFill);
      canvas.drawCircle(highlighted, 5.2, pointStroke);
    }

    final ticks = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 23];
    const labels = ['10:00 am', '12:00 pm', '02:00 pm', '04:00 pm', '06:00 pm', '08:00 pm', '10:00 pm', '12:00 am', '02:00 am', '04:00 am', '06:00 am', '09:00 am'];
    for (int i = 0; i < ticks.length; i++) {
      final x = leftPad + ticks[i] * (plotWidth / (values.length - 1));
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: gridTextStyle.copyWith(fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - (tp.width / 2), topPad + plotHeight + 10));
    }
  }

  @override
  bool shouldRepaint(covariant _OccupancyForecastPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.isDark != isDark ||
        oldDelegate.highlightedIndex != highlightedIndex ||
        oldDelegate.predictedLineColor != predictedLineColor;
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