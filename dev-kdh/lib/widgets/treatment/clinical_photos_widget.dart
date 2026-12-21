import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/ems_provider.dart';

class ClinicalPhotosWidget extends StatelessWidget {
  const ClinicalPhotosWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ems = context.watch<EmsProvider>();
    final photos = ems.patient.clinicalPhotos;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.panelDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.photo_camera_outlined, color: AppTheme.textSecondary, size: 16),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  '임상 사진 및 응급의료센터 동기화',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 6),
              Icon(Icons.cloud_done_outlined, color: AppTheme.green, size: 14),
              SizedBox(width: 4),
              Text(
                '실시간 공유 완료',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildPhotoThumbnail(
                  title: photos.isNotEmpty ? photos[0].title : '흉부 둔상 부위 (05:32)',
                  badge: null,
                  customPreview: _buildChestInjuryMock(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildPhotoThumbnail(
                  title: photos.length > 1 ? photos[1].title : '12유도 심전도 전송',
                  badge: '12-LEAD',
                  customPreview: _build12LeadEcgMock(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildAddPhotoCard(context, ems),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoThumbnail({
    required String title,
    String? badge,
    required Widget customPreview,
  }) {
    return Container(
      height: 92,
      decoration: BoxDecoration(
        color: AppTheme.telemetryBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.telemetryBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            Positioned.fill(child: customPreview),
            if (badge != null)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.crimson,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                color: Colors.black.withValues(alpha: 0.72),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChestInjuryMock() {
    return Container(
      color: const Color(0xFF2B221D),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.healing_rounded, color: Colors.amber.shade200, size: 26),
            const SizedBox(height: 3),
            const Text(
              '흉부 외상 처치',
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _build12LeadEcgMock() {
    return Container(
      color: AppTheme.telemetryBg,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.show_chart_rounded, color: Color(0xFF38BDF8), size: 26),
            const SizedBox(height: 3),
            Text(
              '12유도 심전도',
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Colors.cyan.shade200),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddPhotoCard(BuildContext context, EmsProvider ems) {
    return InkWell(
      onTap: () => _showAddPhotoDialog(context, ems),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 92,
        decoration: AppTheme.wellDecoration(radius: 10),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_outlined, color: AppTheme.primaryRed, size: 22),
            SizedBox(height: 5),
            Text(
              '환부 추가 촬영',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            SizedBox(height: 1),
            Text(
              '병원 EMR 자동 동기화',
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddPhotoDialog(BuildContext context, EmsProvider ems) {
    final titleController = TextEditingController(text: '우측 하지 열상 부위');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.camera_alt_rounded, color: AppTheme.crimson, size: 22),
            SizedBox(width: 8),
            Text(
              '환부 사진 촬영 및 ER 전송',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '촬영 부위 설명 및 메모:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: titleController,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.surfaceWell,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.softRedBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.cloud_upload_outlined, color: AppTheme.crimson, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '촬영 즉시 수용 예정 응급의료센터 EMR 모니터로 암호화 전송됩니다.',
                      style: TextStyle(fontSize: 11.5, color: AppTheme.crimson, height: 1.35),
                    ),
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
              backgroundColor: AppTheme.primaryRed,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () {
              final text = titleController.text.trim();
              if (text.isNotEmpty) {
                ems.addClinicalPhoto('$text (추가)', '05:38');
              }
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('환부 사진이 응급실로 실시간 전송되었습니다.'),
                  backgroundColor: AppTheme.green,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('촬영 및 전송', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
