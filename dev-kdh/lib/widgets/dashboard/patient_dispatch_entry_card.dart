import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class PatientDispatchEntryCard extends StatefulWidget {
  final bool expandToFill;

  const PatientDispatchEntryCard({
    super.key,
    this.expandToFill = false,
  });

  @override
  State<PatientDispatchEntryCard> createState() => _PatientDispatchEntryCardState();
}

class _PatientDispatchEntryCardState extends State<PatientDispatchEntryCard> {
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _symptomController;
  String _selectedGender = '남';
  int _selectedKtasLevel = 1;

  final List<Map<String, dynamic>> _ktasLevels = [
    {
      'level': 1,
      'name': 'KTAS 1급',
      'sub': '최중증·소생',
      'detail': '심정지, 중증 호흡부전, 무의식',
      'color': const Color(0xFF991B1B),
      'bgColor': const Color(0xFFFEF2F2),
    },
    {
      'level': 2,
      'name': 'KTAS 2급',
      'sub': '중증·응급',
      'detail': '뇌졸중, STEMI, 다발성 외상',
      'color': const Color(0xFFEA580C),
      'bgColor': const Color(0xFFFFF7ED),
    },
    {
      'level': 3,
      'name': 'KTAS 3급',
      'sub': '응급',
      'detail': '극심한 복통, 고열, 중등도 외상',
      'color': const Color(0xFFD97706),
      'bgColor': const Color(0xFFFFFBEB),
    },
    {
      'level': 4,
      'name': 'KTAS 4급',
      'sub': '준응급',
      'detail': '단순 열상, 경미한 통증·질환',
      'color': const Color(0xFF0284C7),
      'bgColor': const Color(0xFFF0F9FF),
    },
  ];

  final List<String> _quickSymptoms = [
    '흉부 둔상 및 호흡 곤란 (KTAS 1급)',
    '심정지 (Cardiac Arrest / CPR)',
    '급성 뇌졸중 의심 (FAST 양성)',
    '급성 흉통 / STEMI 의심',
    '중증 복부 둔상 및 내부 출혈',
    '다발성 골절 및 대량 출혈',
  ];

  @override
  void initState() {
    super.initState();
    final patient = context.read<EmsProvider>().patient;
    _nameController = TextEditingController(text: patient.name);
    _ageController = TextEditingController(text: patient.age.toString());
    _symptomController = TextEditingController(text: patient.symptom);
    _selectedGender = patient.gender;

    if (patient.ktasLevel.contains('2')) {
      _selectedKtasLevel = 2;
    } else if (patient.ktasLevel.contains('3')) {
      _selectedKtasLevel = 3;
    } else if (patient.ktasLevel.contains('4')) {
      _selectedKtasLevel = 4;
    } else {
      _selectedKtasLevel = 1;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _symptomController.dispose();
    super.dispose();
  }

  String _getKtasString(int level) {
    switch (level) {
      case 1:
        return 'KTAS 1급 (최중증·소생)';
      case 2:
        return 'KTAS 2급 (중증·응급)';
      case 3:
        return 'KTAS 3급 (응급)';
      case 4:
        return 'KTAS 4급 (준응급)';
      default:
        return 'KTAS 1급 (최중증·소생)';
    }
  }

  void _syncPatientData(EmsProvider ems) {
    ems.updatePatient(
      name: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : '무명 환자',
      age: int.tryParse(_ageController.text.trim()) ?? 60,
      gender: _selectedGender,
      ktasLevel: _getKtasString(_selectedKtasLevel),
      symptom: _symptomController.text.trim().isNotEmpty
          ? _symptomController.text.trim()
          : '흉부 둔상 및 호흡 곤란',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 820;

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 7,
                child: _buildTriageFormPanel(ems, fillHeight: widget.expandToFill),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 5,
                child: _buildTelemetryActionColumn(ems, fillHeight: widget.expandToFill),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTriageFormPanel(ems, fillHeight: false),
            const SizedBox(height: 14),
            _buildTelemetryActionColumn(ems, fillHeight: false),
          ],
        );
      },
    );
  }

  Widget _buildTriageFormPanel(EmsProvider ems, {required bool fillHeight}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.panelDecoration(radius: 14),
      child: Column(
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 환자 인적 사항
          _buildSectionHeader(
            icon: Icons.person_outline_rounded,
            title: '환자 인적 사항',
            caption: '현장 확인 기준',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: _buildCompactInputField(
                  controller: _nameController,
                  label: '성명',
                  hint: '예: 홍길동',
                  icon: Icons.badge_outlined,
                  onChanged: (_) => _syncPatientData(ems),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _buildCompactInputField(
                  controller: _ageController,
                  label: '나이',
                  hint: '62',
                  icon: Icons.calendar_today_outlined,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _syncPatientData(ems),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.all(3),
                  decoration: AppTheme.wellDecoration(radius: 9),
                  child: Row(
                    children: [
                      _buildGenderButton('남', '남성 (M)', Icons.male_rounded, ems),
                      const SizedBox(width: 4),
                      _buildGenderButton('여', '여성 (F)', Icons.female_rounded, ems),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 2. PRE-KTAS 중증도 4단계 선택기
          _buildSectionHeader(
            icon: Icons.crisis_alert_rounded,
            title: 'PRE-KTAS 중증도 분류',
            caption: '글러브 터치 최적화',
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final bool twoByTwo = box.maxWidth < 680;
              if (twoByTwo) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildKtasTile(_ktasLevels[0], ems)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildKtasTile(_ktasLevels[1], ems)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildKtasTile(_ktasLevels[2], ems)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildKtasTile(_ktasLevels[3], ems)),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: _ktasLevels.asMap().entries.map((entry) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: entry.key < 3 ? 8 : 0),
                      child: _buildKtasTile(entry.value, ems),
                    ),
                  );
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 16),

          // 3. 주증상 및 현장 소견
          _buildSectionHeader(
            icon: Icons.medical_services_outlined,
            title: '주증상 및 현장 상황 소견',
            caption: '직접 입력 또는 빠른 선택',
          ),
          const SizedBox(height: 10),
          _buildCompactInputField(
            controller: _symptomController,
            label: '주증상',
            hint: '환자의 주요 호소 증상, 발생 경위, 외상 부위를 입력하세요',
            icon: Icons.notes_rounded,
            onChanged: (_) => _syncPatientData(ems),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _quickSymptoms.map((s) {
              final isSelected = _symptomController.text == s;
              return InkWell(
                onTap: () {
                  setState(() => _symptomController.text = s);
                  _syncPatientData(ems);
                },
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.softRedBg : AppTheme.surfaceWell,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected ? AppTheme.primaryRed : AppTheme.cardBorder,
                      width: isSelected ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.add_circle_outline_rounded,
                        size: 13.5,
                        color: isSelected ? AppTheme.primaryRed : AppTheme.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        s,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? AppTheme.primaryRed : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (fillHeight) const Spacer(),
        ],
      ),
    );
  }

  Widget _buildKtasTile(Map<String, dynamic> ktas, EmsProvider ems) {
    final int lvl = ktas['level'] as int;
    final bool isSelected = _selectedKtasLevel == lvl;
    final Color color = ktas['color'] as Color;
    final Color bgColor = ktas['bgColor'] as Color;

    return InkWell(
      onTap: () {
        setState(() => _selectedKtasLevel = lvl);
        _syncPatientData(ems);
      },
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected ? color : bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.35),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? Colors.white : color,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${ktas['name']} · ${ktas['sub']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: isSelected ? Colors.white : color,
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 15),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ktas['detail'] as String,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.92)
                    : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryActionColumn(EmsProvider ems, {required bool fillHeight}) {
    final patient = ems.patient;
    final currentKtas = _ktasLevels.firstWhere((k) => k['level'] == _selectedKtasLevel);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.panelDecoration(radius: 14),
      child: Column(
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dark Ruggedized Instrument Deck
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.telemetryBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.telemetryBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.emerald,
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      '실시간 생체 징후 모니터',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'LP-15 연동',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.emerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 2x2 Vitals Grid + AVPU bar
                Row(
                  children: [
                    Expanded(
                      child: _buildTelemetryCell(
                        title: '혈압 (NIBP)',
                        value: '${patient.systolicBp}/${patient.diastolicBp}',
                        unit: 'mmHg',
                        color: const Color(0xFFF87171),
                        icon: Icons.favorite_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTelemetryCell(
                        title: '맥박수 (PR)',
                        value: '${patient.heartRate}',
                        unit: 'BPM',
                        color: const Color(0xFF34D399),
                        icon: Icons.monitor_heart_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildTelemetryCell(
                        title: '산소포화도 (SpO2)',
                        value: '${patient.spo2}',
                        unit: '%',
                        color: const Color(0xFF38BDF8),
                        icon: Icons.water_drop_outlined,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTelemetryCell(
                        title: '체온 (BT) · 호흡',
                        value: '${patient.bodyTemp}',
                        unit: '℃ / ${patient.respRate}회',
                        color: const Color(0xFFFBBF24),
                        icon: Icons.thermostat_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.telemetrySurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.telemetryBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.psychology_rounded, size: 15, color: Color(0xFFA78BFA)),
                      const SizedBox(width: 7),
                      const Text(
                        '의식 수준 (AVPU)',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textLight),
                      ),
                      const Spacer(),
                      Text(
                        '${patient.avpu} 단계',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFA78BFA),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Dispatch Readiness Summary Well
          Container(
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.wellDecoration(radius: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '출동 콜 발송 요약',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: (currentKtas['color'] as Color).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        currentKtas['name'] as String,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: currentKtas['color'] as Color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${_nameController.text.trim().isEmpty ? "무명 환자" : _nameController.text.trim()} ($_selectedGender, ${_ageController.text.trim().isEmpty ? "60" : _ageController.text.trim()}세)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _symptomController.text.trim().isEmpty
                      ? '주증상 미입력'
                      : _symptomController.text.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),

          if (fillHeight) const Spacer() else const SizedBox(height: 14),

          // Primary Dispatch CTA
          SizedBox(
            height: 62,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              onPressed: ems.isLoadingHospitals
                  ? null
                  : () async {
                      _syncPatientData(ems);
                      await ems.sendEmergencyCallAndNavigate();
                    },
              child: Ink(
                decoration: BoxDecoration(
                  gradient: AppTheme.crimsonGradient,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: ems.isLoadingHospitals
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'AI 최적 병원 및 병상 조회 중...',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.emergency_share_rounded, color: Colors.amber, size: 22),
                            SizedBox(width: 10),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '긴급 콜 발송 및 AI 병원 추천',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  '실시간 병상·거리 분석 후 이송 경로 안내',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                            Spacer(),
                            Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryCell({
    required String title,
    required String value,
    required String unit,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.telemetrySurface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.telemetryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12.5, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textLight,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  unit,
                  style: const TextStyle(fontSize: 10, color: AppTheme.textLight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String caption,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primaryRed),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const Spacer(),
        Text(
          caption,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildCompactInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textAlignVertical: TextAlignVertical.center,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: AppTheme.textLight),
          constraints: const BoxConstraints(minHeight: 44, maxHeight: 44),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 11, right: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: AppTheme.primaryRed),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  width: 1,
                  height: 15,
                  color: AppTheme.cardBorder,
                ),
              ],
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 44, maxHeight: 44),
          isDense: true,
          filled: true,
          fillColor: AppTheme.surfaceWell,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AppTheme.cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AppTheme.primaryRed, width: 1.6),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildGenderButton(String code, String label, IconData icon, EmsProvider ems) {
    final bool isSelected = _selectedGender == code;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _selectedGender = code);
          _syncPatientData(ems);
        },
        borderRadius: BorderRadius.circular(7),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryRed : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : AppTheme.textSecondary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? Colors.white : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
