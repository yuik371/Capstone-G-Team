import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class EmsGuidelinesScreen extends StatefulWidget {
  const EmsGuidelinesScreen({super.key});

  @override
  State<EmsGuidelinesScreen> createState() => _EmsGuidelinesScreenState();
}

class _EmsGuidelinesScreenState extends State<EmsGuidelinesScreen> {
  String _selectedCategory = '전체';

  static const List<String> _categories = ['전체', '중증외상', '심혈관 STEMI', '기도·호흡'];

  static const List<_ProtocolItem> _protocols = [
    _ProtocolItem(
      category: '중증외상',
      ktasTag: 'KTAS 1급',
      title: '중증 외상성 쇼크 및 소생 수액 요법',
      accent: AppTheme.primaryRed,
      steps: [
        '대량 출혈 부위 즉시 압박 지혈 및 필요 시 지혈대(Tourniquet) 적용',
        '가온 생리식염수(Warm Normal Saline) 정맥로 2개 이상 확보',
        '허용적 저혈압(Permissive Hypotension): 수축기 혈압 80~90 mmHg / MAP 65 이상 유지',
        '체온 저하 방지를 위한 보온포 적용 및 골반 손상 시 골반 고정대 체결',
      ],
    ),
    _ProtocolItem(
      category: '심혈관 STEMI',
      ktasTag: 'KTAS 1~2급',
      title: '급성 심근경색(STEMI) 병원 전 프로토콜',
      accent: AppTheme.crimson,
      steps: [
        '흉통 발생 10분 이내 12유도 심전도 측정 및 수용 예정 응급실 즉시 전송',
        '수축기 혈압 90 mmHg 이상 확인 시 니트로글리세린 설하정 투여 고려 (우심실 경색 제외)',
        '지도의사 구두처방 하 아스피린 300mg 경구 투여 (금기사항 확인)',
        '재관류(PCI) 가능 권역심뇌혈관센터 직통 핫라인 사전 수용 확정',
      ],
    ),
    _ProtocolItem(
      category: '기도·호흡',
      ktasTag: '산소포화도 < 94%',
      title: '전문 기도 확보 및 인공호흡 프로토콜',
      accent: AppTheme.cyan,
      steps: [
        '산소포화도 94% 미만 시 비재호흡 마스크(NRB) 15L/min 즉시 적용',
        '의식 저하(GCS ≤ 8) 및 기도 반사 소실 시 비디오 후두경 기관내삽관 준비',
        '삽관 후 호기말 이산화탄소(EtCO2 35~45 mmHg) 파형으로 위치 지속 확인',
        '경추 손상 의심 외상 환자는 턱밀기(Jaw-thrust) 및 경추 보호대 유지',
      ],
    ),
  ];

  static const List<_DrugItem> _drugs = [
    _DrugItem(
      name: '에피네프린 (Epinephrine)',
      indication: '심정지 (VF/VT/PEA/Asystole)',
      dosage: '1mg IV/IO (3~5분마다 반복)',
      caution: '투여 후 생리식염수 20mL 플러싱',
    ),
    _DrugItem(
      name: '아미오다론 (Amiodarone)',
      indication: '제세동 불응성 심실세동/무맥성 심실빈맥',
      dosage: '초회 300mg IV/IO (추가 150mg)',
      caution: '저혈압·서맥 모니터링 필수',
    ),
    _DrugItem(
      name: '트라넥사믹산 (TXA)',
      indication: '외상 후 3시간 이내 중증 출혈',
      dosage: '1g IV (10분간 서서히 정주)',
      caution: '급속 정주 시 저혈압 유발 주의',
    ),
    _DrugItem(
      name: '니트로글리세린 (NTG)',
      indication: '급성 관상동맥증후군 흉통',
      dosage: '0.4mg 설하 (5분 간격 최대 3회)',
      caution: 'SBP < 90mmHg 또는 PDE5 억제제 복용 시 금기',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == '전체'
        ? _protocols
        : _protocols.where((p) => p.category == _selectedCategory).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Header & Filter Chips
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
                  child: const Icon(
                    Icons.medical_services_rounded,
                    color: AppTheme.primaryRed,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '119 특수구급대 표준 응급처치 지침 및 약물 안내',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '현장 처치 프로토콜 및 지도의사 의료지도 확인용 표준 약물 용량표',
                        style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: _categories.map((cat) {
                    final active = _selectedCategory == cat;
                    return InkWell(
                      onTap: () => setState(() => _selectedCategory = cat),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: active ? AppTheme.primaryRed : AppTheme.surfaceWell,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: active ? AppTheme.primaryRed : AppTheme.cardBorder,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? Colors.white : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Main 2-Column Content (Protocols + Drug Reference)
          LayoutBuilder(
            builder: (context, constraints) {
              final bool twoCol = constraints.maxWidth >= 900;
              final protocolColumn = Column(
                children: filtered
                    .map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildProtocolCard(item),
                        ))
                    .toList(),
              );
              final drugColumn = _buildDrugReferencePanel();

              if (twoCol) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: protocolColumn),
                    const SizedBox(width: 14),
                    Expanded(flex: 5, child: drugColumn),
                  ],
                );
              }
              return Column(
                children: [
                  protocolColumn,
                  const SizedBox(height: 4),
                  drugColumn,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProtocolCard(_ProtocolItem item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: item.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: item.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.ktasTag,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: item.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...item.steps.asMap().entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWell,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Text(
                      '${entry.key + 1}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: item.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppTheme.textSecondary,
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

  Widget _buildDrugReferencePanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.medication_outlined, color: AppTheme.primaryRed, size: 18),
              SizedBox(width: 8),
              Text(
                '구급차 비치 주요 응급 약물 용량표',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '직접 투여 전 지도의사 구두처방 및 환자 금기사항 확인 필수',
            style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          ..._drugs.map((drug) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: AppTheme.wellDecoration(radius: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          drug.name,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.softRedBg,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: AppTheme.borderRed),
                        ),
                        child: Text(
                          drug.dosage,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '적응증: ${drug.indication}',
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '주의: ${drug.caution}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.amber,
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
}

class _ProtocolItem {
  final String category;
  final String ktasTag;
  final String title;
  final Color accent;
  final List<String> steps;

  const _ProtocolItem({
    required this.category,
    required this.ktasTag,
    required this.title,
    required this.accent,
    required this.steps,
  });
}

class _DrugItem {
  final String name;
  final String indication;
  final String dosage;
  final String caution;

  const _DrugItem({
    required this.name,
    required this.indication,
    required this.dosage,
    required this.caution,
  });
}
