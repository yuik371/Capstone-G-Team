import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../models/hospital_model.dart';
import '../../providers/ems_provider.dart';

class RecommendedHospitalsSidebar extends StatelessWidget {
  const RecommendedHospitalsSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final hospitals = ems.hospitals.take(3).toList();
    if (hospitals.isEmpty) return const SizedBox.shrink();

    final firstHosp = hospitals.first;

    return Container(
      decoration: AppTheme.panelDecoration(radius: 14),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1순위 병원 네비 안내 바로 시작 버튼
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryRed,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                ems.startNavigation(hospital: firstHosp);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('1순위 추천 병원(${firstHosp.name}) 최단 경로 안내를 시작합니다.'),
                    backgroundColor: AppTheme.primaryRed,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              icon: const Icon(Icons.navigation_rounded, size: 18, color: Colors.amber),
              label: Text(
                '1순위 (${firstHosp.name}) 네비 시작',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              const Icon(Icons.local_hospital_outlined, color: AppTheme.textSecondary, size: 16),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'AI 수용 적합도 추천 병원',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: '요청 상태 조회 (/statuses)',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.refresh_rounded, size: 17, color: Color(0xFF0284C7)),
                onPressed: () async {
                  final res = await ems.fetchRequestStatuses();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res != null
                            ? '병원 요청 상태를 최신화했습니다.'
                            : '병원 요청 상태 조회에 실패했습니다.',
                      ),
                      backgroundColor:
                          res != null ? const Color(0xFF0284C7) : const Color(0xFF991B1B),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
              const SizedBox(width: 4),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: const Color(0xFF991B1B),
                ),
                onPressed: () async {
                  await ems.cancelEmergencyCall();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('긴급 콜 및 이송 요청이 취소되었습니다.'),
                      backgroundColor: Color(0xFF4B5563),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: const Text(
                  '이송 취소',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Expanded(
            child: ListView.separated(
              itemCount: hospitals.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final h = hospitals[idx];
                final isSelected = (ems.selectedHospital.name == h.name);
                return _buildHospitalCard(context, ems, h, idx, isSelected);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHospitalCard(
    BuildContext context,
    EmsProvider ems,
    HospitalModel hospital,
    int index,
    bool isSelected,
  ) {
    final Color badgeColor = index == 0
        ? AppTheme.primaryRed
        : (index == 1 ? AppTheme.cyan : AppTheme.textSecondary);
    final String priorityText = index == 0
        ? '1순위 최우선'
        : (index == 1 ? '2순위 예비' : '3순위 예비');

    return InkWell(
      onTap: () => ems.selectHospital(hospital),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.softRedBg : AppTheme.surfaceWell,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.primaryRed : AppTheme.cardBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    priorityText,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  '적합도 ${hospital.suitabilityScore}%',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                if (isSelected && ems.isNavigationActive)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryRed,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.navigation_rounded, color: Colors.white, size: 10),
                        SizedBox(width: 3),
                        Text(
                          '안내 중',
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ],
                    ),
                  )
                else if (isSelected)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.telemetryBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '선택됨',
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),

            // Suitability progress indicator
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (hospital.suitabilityScore / 100.0).clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: AppTheme.cardBorder,
                valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
              ),
            ),
            const SizedBox(height: 8),

            Text(
              hospital.name,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isSelected ? AppTheme.primaryRed : AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              hospital.address,
              style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Text(
                    '${hospital.distance} · ETA ${hospital.eta}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hospital.bedStatus['응급실 가용 상태'] ??
                        hospital.bedStatus.values.firstOrNull ??
                        '가용',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.green,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),

            if (isSelected && !ems.isNavigationActive)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: double.infinity,
                  height: 36,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => ems.startNavigation(hospital: hospital),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      '${hospital.name} 네비 시작',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),

            SizedBox(
              width: double.infinity,
              height: 38,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => _callHospital(context, hospital),
                icon: const Icon(Icons.phone_in_talk_rounded, size: 15),
                label: Text(
                  '직통 통화 · ${hospital.phone}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _callHospital(BuildContext context, HospitalModel hospital) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.phone_forwarded_rounded, color: AppTheme.green, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${hospital.name} 직통 핫라인',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '직통 전화번호: ${hospital.phone}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: AppTheme.green,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '응급실 외상의과 수용 협의 및 환자 사전 인계를 위한 다이렉트 통화 연결 채널입니다.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary, height: 1.45),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${hospital.name} (${hospital.phone}) 핫라인 통화 연결 시작'),
                  backgroundColor: AppTheme.green,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.call_rounded, size: 16),
            label: const Text('통화 연결', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
