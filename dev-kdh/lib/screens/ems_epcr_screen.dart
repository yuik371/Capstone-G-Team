import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/ems_provider.dart';

class EmsEpcrScreen extends StatelessWidget {
  const EmsEpcrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final patient = ems.patient;
    final hospital = ems.selectedHospital;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Document Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: AppTheme.panelDecoration(),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppTheme.softRedBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderRed),
                  ),
                  child: const Icon(Icons.assignment_rounded, color: AppTheme.primaryRed, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ePCR 전자 구급활동일지',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '출동번호 RUN #26-8849 · 환자 ID ${patient.id} · 자동 생체기록 동기화 중',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryRed,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  onPressed: () {
                    ems.completeHandover();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${hospital.name} EMR 서버로 ePCR 기록이 동기화되었습니다.'),
                        backgroundColor: AppTheme.green,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                  label: const Text(
                    '병원 EMR 즉시 전송',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Main 2-Column Record Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final bool twoCol = constraints.maxWidth >= 880;
              final left = _buildPatientSummaryCard(ems);
              final right = _buildTimelineCard(ems);

              if (twoCol) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: left),
                    const SizedBox(width: 14),
                    Expanded(flex: 5, child: right),
                  ],
                );
              }
              return Column(
                children: [
                  left,
                  const SizedBox(height: 14),
                  right,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPatientSummaryCard(EmsProvider ems) {
    final p = ems.patient;
    final h = ems.selectedHospital;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '환자 평가 및 이송 기록',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow('환자 성명 / 인적', '${p.name} (${p.gender}, ${p.age}세)'),
          _buildInfoRow('중증도 분류', p.ktasLevel),
          _buildInfoRow('주증상 소견', p.symptom),
          _buildInfoRow('의식 수준 (AVPU)', '${p.avpu} 단계'),
          _buildInfoRow('출동 구급대', '종로 704호 특수구급대 (${ems.userId})'),
          _buildInfoRow('이송 예정 병원', '${h.name} (${h.distance}, ETA ${h.eta})'),
          const SizedBox(height: 14),

          // Dark Vitals Snapshot
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.telemetryBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppTheme.telemetryBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '최종 기록 생체 징후',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textLight,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildVitalCell('NIBP', '${p.systolicBp}/${p.diastolicBp}', 'mmHg', const Color(0xFFF87171)),
                    _buildVitalCell('맥박', '${p.heartRate}', 'BPM', const Color(0xFF34D399)),
                    _buildVitalCell('SpO2', '${p.spo2}', '%', const Color(0xFF38BDF8)),
                    _buildVitalCell('체온', '${p.bodyTemp}', '℃', const Color(0xFFFBBF24)),
                    _buildVitalCell('호흡', '${p.respRate}', '/min', const Color(0xFFA78BFA)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(EmsProvider ems) {
    final events = [
      ('11:31:18', '출동 지령 수신 및 현장 출동', AppTheme.primaryRed),
      ('11:34:05', '현장 도착 · PRE-KTAS 1급 중증외상 분류', AppTheme.crimson),
      ('11:35:22', 'LP-15 12유도 심전도 측정 (ST-Elevation +2.1mm)', AppTheme.cyan),
      ('11:36:10', '임상 사진 ${ems.patient.clinicalPhotos.length}건 암호화 전송', AppTheme.green),
      ('현재 (${ems.currentTimeString})', '${ems.selectedHospital.name} 인계 프로토콜 대기', AppTheme.amber),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '처치 및 이송 타임라인',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          ...events.map((e) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: e.$3),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 96,
                    child: Text(
                      e.$1,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      e.$2,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.cardBorder, width: 0.7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalCell(String label, String value, String unit, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textLight),
        ),
        const SizedBox(height: 3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 2),
            Text(
              unit,
              style: const TextStyle(fontSize: 9.5, color: AppTheme.textLight),
            ),
          ],
        ),
      ],
    );
  }
}
