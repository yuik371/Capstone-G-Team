import 'package:flutter/material.dart';
import '../widgets/treatment/patient_summary_bar.dart';
import '../widgets/navigation/recommended_hospitals_sidebar.dart';
import '../widgets/navigation/hospital_destination_card.dart';
import '../widgets/navigation/green_wave_banner.dart';
import '../widgets/navigation/emergency_map_view.dart';
import '../widgets/navigation/navigation_bottom_bar.dart';

class EmsSplitNavigation extends StatelessWidget {
  const EmsSplitNavigation({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PatientSummaryBar(),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 820;

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(
                        width: 356,
                        child: RecommendedHospitalsSidebar(),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          children: const [
                            HospitalDestinationCard(),
                            SizedBox(height: 10),
                            GreenWaveBanner(),
                            SizedBox(height: 10),
                            Expanded(child: EmergencyMapView()),
                            SizedBox(height: 10),
                            NavigationBottomBar(),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: const [
                    HospitalDestinationCard(),
                    SizedBox(height: 8),
                    GreenWaveBanner(),
                    SizedBox(height: 8),
                    Expanded(flex: 5, child: EmergencyMapView()),
                    SizedBox(height: 8),
                    Expanded(flex: 4, child: RecommendedHospitalsSidebar()),
                    SizedBox(height: 8),
                    NavigationBottomBar(),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
