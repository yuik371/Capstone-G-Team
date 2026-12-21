import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class NavigationBottomBar extends StatelessWidget {
  const NavigationBottomBar({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();

    return Row(
      children: [
        // 1. 지도의사 처방 버튼
        InkWell(
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('지도의사 음성 처방 녹음 및 자동 EMR 기록 채널 개통'),
                backgroundColor: AppTheme.telemetryBg,
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: AppTheme.panelDecoration(radius: 10),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.record_voice_over_outlined, color: AppTheme.primaryRed, size: 18),
                SizedBox(width: 7),
                Text(
                  '지도의사 처방',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),

        // 2. 병원 도착 및 환자 인계서 전송
        Expanded(
          child: InkWell(
            onTap: () => _showHandoverDialog(context, ems),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                gradient: AppTheme.crimsonGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.assignment_turned_in_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '병원 도착 및 환자 인계서 전송 (출동 임무 종료)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(Icons.check_circle_outline_rounded, color: Colors.white70, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showHandoverDialog(BuildContext context, EmsProvider ems) {
    final hospName = ems.selectedHospital.name;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppTheme.green, size: 26),
            SizedBox(width: 10),
            Text(
              '환자 인계 및 출동 임무 종료',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${ems.patient.name} (${ems.patient.gender}, ${ems.patient.age}세) 환자를 $hospName 응급의료팀에 최종 인계하고 출동 임무를 종료하시겠습니까?',
              style: const TextStyle(fontSize: 13.5, height: 1.5, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: AppTheme.wellDecoration(radius: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• 활력징후 및 심전도 데이터 자동 ePCR 기록 완료', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('• 12유도 ECG 및 외상 사진 $hospName EMR 연동 완료', style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  const Text(
                    '• 구급대 출동 종료 및 새 환자 대기 상태로 초기화',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.green),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ems.endMission();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$hospName 환자 인계 완료: 출동 임무가 공식 종료되었습니다.'),
                  backgroundColor: AppTheme.green,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 3),
                ),
              );
            },
            child: const Text('인계 완료 및 출동 종료', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
