import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class EmsSidebar extends StatelessWidget {
  const EmsSidebar({super.key});

  static const List<_SidebarItemData> _items = [
    _SidebarItemData(
      index: 0,
      icon: Icons.emergency_outlined,
      activeIcon: Icons.emergency_rounded,
      label: '응급 이송 콜',
      shortLabel: '이송 콜',
    ),
    _SidebarItemData(
      index: 1,
      icon: Icons.monitor_heart_outlined,
      activeIcon: Icons.monitor_heart_rounded,
      label: '환자 생체 모니터',
      shortLabel: '모니터',
    ),
    _SidebarItemData(
      index: 2,
      icon: Icons.medical_services_outlined,
      activeIcon: Icons.medical_services_rounded,
      label: '응급처치 지침·약물',
      shortLabel: '지침',
    ),
    _SidebarItemData(
      index: 3,
      icon: Icons.assignment_outlined,
      activeIcon: Icons.assignment_rounded,
      label: 'ePCR 구급활동일지',
      shortLabel: 'ePCR',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final emsProvider = context.watch<EmsProvider>();
    final selectedIndex = emsProvider.selectedSidebarIndex;
    final bool isCompact = MediaQuery.sizeOf(context).width < 880;

    return Container(
      width: isCompact ? 80 : 216,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          right: BorderSide(color: AppTheme.cardBorder, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: 14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._items.map((item) {
            final isSelected = selectedIndex == item.index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _buildNavItem(
                item: item,
                isSelected: isSelected,
                isCompact: isCompact,
                onTap: () => emsProvider.setSidebarIndex(item.index),
              ),
            );
          }),

          const Spacer(),

          // Bottom SSE & Terminal Power Module
          _buildBottomStatusCard(emsProvider, isCompact),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required _SidebarItemData item,
    required bool isSelected,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 6 : 12,
          vertical: isCompact ? 10 : 11,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.softRedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.borderRed : Colors.transparent,
          ),
        ),
        child: isCompact
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? item.activeIcon : item.icon,
                    color: isSelected ? AppTheme.primaryRed : AppTheme.textMuted,
                    size: 21,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.shortLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? AppTheme.primaryRed : AppTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              )
            : Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 3.5,
                    height: isSelected ? 20 : 0,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryRed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(width: isSelected ? 9 : 0),
                  Icon(
                    isSelected ? item.activeIcon : item.icon,
                    color: isSelected ? AppTheme.primaryRed : AppTheme.textMuted,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? AppTheme.primaryRed : AppTheme.textSecondary,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildBottomStatusCard(EmsProvider ems, bool isCompact) {
    if (isCompact) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: AppTheme.wellDecoration(radius: 10),
        child: const Column(
          children: [
            Icon(Icons.battery_charging_full_rounded, color: AppTheme.green, size: 18),
            SizedBox(height: 2),
            Text(
              '98%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.green,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.wellDecoration(radius: 10),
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
                  color: ems.isSseConnected ? AppTheme.green : AppTheme.amber,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ems.isSseConnected ? '관제 SSE 연결됨' : '관제 SSE 대기',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: AppTheme.cardBorder),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '단말기 전원',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              Row(
                children: [
                  Icon(Icons.battery_charging_full_rounded, color: AppTheme.green, size: 15),
                  SizedBox(width: 3),
                  Text(
                    '98%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.green,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SidebarItemData {
  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String shortLabel;

  const _SidebarItemData({
    required this.index,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.shortLabel,
  });
}
