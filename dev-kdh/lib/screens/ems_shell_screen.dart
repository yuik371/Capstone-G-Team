import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/ems_provider.dart';
import '../widgets/common/ems_header.dart';
import '../widgets/common/ems_sidebar.dart';
import 'ems_epcr_screen.dart';
import 'ems_gis_patient_monitor_screen.dart';
import 'ems_guidelines_screen.dart';
import 'ems_split_navigation.dart';
import 'ems_start_dashboard.dart';

class EmsShellScreen extends StatelessWidget {
  const EmsShellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            const EmsHeader(),
            Expanded(
              child: Row(
                children: [
                  const EmsSidebar(),
                  Expanded(
                    child: _buildCurrentContent(ems),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: (ems.isTransferActive && ems.selectedSidebarIndex != 0)
          ? FloatingActionButton.extended(
              onPressed: () => ems.returnToTransportView(),
              backgroundColor: AppTheme.primaryRed,
              elevation: 4,
              icon: const Icon(Icons.navigation_rounded, color: Colors.white, size: 20),
              label: const Text(
                '이송 네비 복귀',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: -0.2,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildCurrentContent(EmsProvider ems) {
    if (ems.selectedSidebarIndex == 1) {
      return const EmsGisPatientMonitorScreen();
    } else if (ems.selectedSidebarIndex == 2) {
      return const EmsGuidelinesScreen();
    } else if (ems.selectedSidebarIndex == 3) {
      return const EmsEpcrScreen();
    }

    if (ems.isTransferActive) {
      return const EmsSplitNavigation();
    } else {
      return const EmsStartDashboard();
    }
  }
}
