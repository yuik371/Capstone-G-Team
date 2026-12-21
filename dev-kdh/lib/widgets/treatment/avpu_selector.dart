import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class AvpuSelector extends StatelessWidget {
  const AvpuSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final currentAvpu = ems.patient.avpu;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.panelDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.psychology_alt_outlined, color: AppTheme.crimson, size: 18),
              SizedBox(width: 7),
              Text(
                '의식 수준 척도 (AVPU)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Spacer(),
              Text(
                '글러브 터치 패드',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildAvpuButton(
                  code: 'A',
                  title: 'Alert (명료)',
                  isSelected: currentAvpu == 'A',
                  onTap: () => ems.setAvpu('A'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAvpuButton(
                  code: 'V',
                  title: 'Verbal (언어응답)',
                  isSelected: currentAvpu == 'V',
                  onTap: () => ems.setAvpu('V'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAvpuButton(
                  code: 'P',
                  title: 'Pain (통증반응)',
                  isSelected: currentAvpu == 'P',
                  onTap: () => ems.setAvpu('P'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAvpuButton(
                  code: 'U',
                  title: 'Unresponsive (무반응)',
                  isSelected: currentAvpu == 'U',
                  onTap: () => ems.setAvpu('U'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvpuButton({
    required String code,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryRed : AppTheme.surfaceWell,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.primaryRed : AppTheme.cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Text(
              code,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: isSelected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white.withValues(alpha: 0.9) : AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
