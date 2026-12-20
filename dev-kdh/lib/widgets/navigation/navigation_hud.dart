import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class NavigationHud extends StatelessWidget {
  const NavigationHud({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final nav = ems.navigation;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.telemetryBg.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.telemetryBorder),
      ),
      child: Row(
        children: [
          // 1. ETA
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '도착 예정 (ETA)',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                ),
                const SizedBox(height: 1),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      nav.etaText,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFF87171),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      '예상',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                    ),
                  ],
                ),
                const Text(
                  '정체 없음 · 최적 경로',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.emerald),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          Container(width: 1, height: 34, color: AppTheme.telemetryBorder),
          const SizedBox(width: 12),

          // 2. Remaining Distance
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '잔여 거리',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                ),
                const SizedBox(height: 1),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      nav.remainingDistanceKm.replaceAll(' km', ''),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'km',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                    ),
                  ],
                ),
                Text(
                  ems.selectedHospital.name,
                  style: const TextStyle(fontSize: 10, color: AppTheme.textLight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          Container(width: 1, height: 34, color: AppTheme.telemetryBorder),
          const SizedBox(width: 12),

          // 3. Current Location Coordinates
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '현재 위치 좌표',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                ),
                const SizedBox(height: 2),
                Text(
                  nav.roadName,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${nav.currentAmbulanceLocation.latitude.toStringAsFixed(4)}, ${nav.currentAmbulanceLocation.longitude.toStringAsFixed(4)}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF38BDF8),
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // 4. Divert Route Button
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppTheme.telemetrySurface,
              side: const BorderSide(color: AppTheme.telemetryBorder),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('실시간 교통 반영: 을지로 방면 우회 보조 경로 분석 완료'),
                  backgroundColor: AppTheme.telemetryBg,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.alt_route_rounded, size: 15),
            label: const Text('우회', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
