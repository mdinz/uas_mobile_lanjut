import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared 4-column task statistics row used on Home and Profile screens.
class TaskStatsRow extends StatelessWidget {
  final int total;
  final int active;
  final int done;
  final int overdue;

  const TaskStatsRow({
    super.key,
    required this.total,
    required this.active,
    required this.done,
    required this.overdue,
  });

  Widget _buildStatCard(String label, int value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: AppTheme.cardDecoration,
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.softSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 6),
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _buildStatCard('Total', total, Icons.list_alt_rounded, AppTheme.navy),
        const SizedBox(width: 8),
        _buildStatCard(
          'Aktif',
          active,
          Icons.pending_actions_rounded,
          AppTheme.warning,
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          'Selesai',
          done,
          Icons.check_circle_outline_rounded,
          AppTheme.tealSlate,
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          'Telat',
          overdue,
          Icons.warning_amber_rounded,
          AppTheme.danger,
        ),
      ],
    );
  }
}
