import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class VitalQuadGrid extends StatelessWidget {
  const VitalQuadGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final patient = ems.patient;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildVitalCard(
                icon: Icons.favorite_border_rounded,
                accentColor: AppTheme.crimson,
                title: '혈압 (NIBP)',
                alertBadge: '저혈압 위급',
                badgeBg: AppTheme.softRedPill,
                mainValue: '${patient.systolicBp}/${patient.diastolicBp}',
                unit: 'mmHg',
                subLeft: 'MAP ${patient.mapBp} mmHg',
                subRight: '기준 미달',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildVitalCard(
                icon: Icons.monitor_heart_outlined,
                accentColor: AppTheme.crimson,
                title: '맥박수 (PR)',
                alertBadge: '빈맥 경보',
                badgeBg: AppTheme.softRedPill,
                mainValue: '${patient.heartRate}',
                unit: 'BPM',
                subLeft: 'R-R ${patient.rrIntervalMs}ms',
                subRight: '동성빈맥',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildVitalCard(
                icon: Icons.air_rounded,
                accentColor: AppTheme.cyan,
                title: '산소포화도 (SpO2)',
                alertBadge: '산소 15L/m 투여',
                badgeBg: AppTheme.lightCyan,
                mainValue: '${patient.spo2}',
                unit: '%',
                subLeft: 'NRB 마스크 착용',
                subRight: 'PI 4.8',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildVitalCard(
                icon: Icons.thermostat_outlined,
                accentColor: AppTheme.green,
                title: '체온 / 호흡수',
                alertBadge: '정상 범위',
                badgeBg: AppTheme.lightGreen,
                mainValue: '${patient.bodyTemp}°C · ${patient.respRate}',
                unit: '회/분',
                subLeft: '고막 체온계 연동',
                subRight: '체온 보온포 적용',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVitalCard({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String alertBadge,
    required Color badgeBg,
    required String mainValue,
    required String unit,
    required String subLeft,
    required String subRight,
  }) {
    return Container(
      decoration: AppTheme.panelDecoration(radius: 12),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: accentColor, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            alertBadge,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          mainValue,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: accentColor,
                            letterSpacing: -0.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          unit,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            subLeft,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          subRight,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
