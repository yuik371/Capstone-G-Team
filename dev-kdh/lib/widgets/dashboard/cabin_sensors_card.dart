import 'package:flutter/material.dart';
import '../../config/app_theme.dart';

class CabinSensorsCard extends StatelessWidget {
  const CabinSensorsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.panelDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.sensors_rounded, color: AppTheme.primaryRed, size: 16),
              SizedBox(width: 6),
              Text(
                '구급실 장비 및 센서 연동',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Spacer(),
              Icon(Icons.circle, color: AppTheme.green, size: 7),
              SizedBox(width: 5),
              Text(
                '전체 정상 연동',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildSensorItem(
                  icon: Icons.monitor_heart_outlined,
                  title: 'LP-15 제세동기',
                  statusText: 'BT 연동됨',
                  statusColor: AppTheme.crimson,
                  isDotGreen: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSensorItem(
                  icon: Icons.air_rounded,
                  title: '이동식 인공호흡기',
                  statusText: '대기 중 (정상)',
                  statusColor: AppTheme.green,
                  isDotGreen: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSensorItem(
                  icon: Icons.propane_tank_outlined,
                  title: '주산소 탱크',
                  statusText: '14.8 MPa',
                  statusColor: AppTheme.textPrimary,
                  valueBadge: '98%',
                  badgeColor: AppTheme.crimson,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSensorItem({
    required IconData icon,
    required String title,
    required String statusText,
    required Color statusColor,
    bool isDotGreen = false,
    String? valueBadge,
    Color? badgeColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: AppTheme.wellDecoration(radius: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: AppTheme.textSecondary),
              const Spacer(),
              if (valueBadge != null)
                Text(
                  valueBadge,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: badgeColor ?? AppTheme.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else if (isDotGreen)
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppTheme.green,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: statusColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
