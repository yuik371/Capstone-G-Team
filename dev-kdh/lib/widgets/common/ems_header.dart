import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';
import '../../screens/account_request_screen.dart';
import '../../screens/login_screen.dart';

class EmsHeader extends StatelessWidget {
  const EmsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final bool isCompact = width < 1180;
    final bool hideSubtitle = width < 1360;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          bottom: BorderSide(color: AppTheme.cardBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // 1. Unit Identity
          _buildUnitIdentity(hideSubtitle),
          const SizedBox(width: 16),

          // 2. Live Mission Status Badge
          _buildStatusPill(ems.isTransferActive),

          const SizedBox(width: 12),

          // 3. Right Telemetry & Profile Cluster
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isCompact) ...[
                      _buildTelemetryChip(
                        icon: Icons.wifi_tethering_rounded,
                        accentColor: AppTheme.primaryRed,
                        label: '5G 망',
                        value: '4ms',
                      ),
                      const SizedBox(width: 8),
                      _buildTelemetryChip(
                        icon: Icons.satellite_alt_rounded,
                        accentColor: AppTheme.cyan,
                        label: 'RTK GPS',
                        value: '0.02m',
                      ),
                      const SizedBox(width: 8),
                      _buildPttActionButton(context),
                      const SizedBox(width: 12),
                      Container(width: 1, height: 28, color: AppTheme.cardBorder),
                      const SizedBox(width: 12),
                    ],

                    // 4. Paramedic Profile & Logout Trigger
                    _buildProfileChip(context, ems),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnitIdentity(bool isCompact) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppTheme.softRedBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.borderRed, width: 1.2),
          ),
          child: const Center(
            child: Icon(
              Icons.emergency_rounded,
              color: AppTheme.primaryRed,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '119 TACTICAL EMS',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryRed,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'AMB-704',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
            if (!isCompact) ...[
              const SizedBox(height: 1),
              const Text(
                '종로 704호 특수구급대 · 응급환자 이송 관제 단말',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildStatusPill(bool isTransferActive) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isTransferActive ? AppTheme.crimson : AppTheme.surfaceWell,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isTransferActive ? AppTheme.darkRed : AppTheme.cardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isTransferActive ? const Color(0xFFFCA5A5) : AppTheme.green,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            isTransferActive ? '긴급 출동 및 이송 중 · CODE RED' : '출동 대기 · 관제 연동 정상',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isTransferActive ? Colors.white : AppTheme.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryChip({
    required IconData icon,
    required Color accentColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: AppTheme.wellDecoration(radius: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accentColor, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: accentColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPttActionButton(BuildContext context) {
    return InkWell(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('지도의사 직통 PTT 음성 채널이 연결되었습니다.'),
            backgroundColor: AppTheme.primaryRed,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.softRedBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.borderRed),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.headset_mic_rounded, color: AppTheme.primaryRed, size: 15),
            SizedBox(width: 6),
            Text(
              '지도의사 PTT',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryRed,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileChip(BuildContext context, EmsProvider ems) {
    return InkWell(
      onTap: () => _showLogoutDialog(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: AppTheme.wellDecoration(radius: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  ems.userId,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  ems.userRole == 'ems'
                      ? '1급 응급구조사 (EMT-P)'
                      : '계정 역할: ${ems.userRole.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 9),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppTheme.softRedPill,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderRed),
              ),
              child: const Icon(Icons.person_rounded, color: AppTheme.primaryRed, size: 17),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    final ems = context.read<EmsProvider>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppTheme.primaryRed, size: 22),
            SizedBox(width: 8),
            Text(
              '대원 로그아웃',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ],
        ),
        content: Text(
          '${ems.userId} 계정에서 로그아웃하시겠습니까?',
          style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AccountRequestScreen()),
              );
            },
            child: const Text(
              '권한 신청',
              style: TextStyle(color: AppTheme.primaryRed, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ems.logoutUser();
              Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('로그아웃', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
