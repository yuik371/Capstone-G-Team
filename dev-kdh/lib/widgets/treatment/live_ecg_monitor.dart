import 'dart:math';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';

class LiveEcgMonitor extends StatefulWidget {
  const LiveEcgMonitor({super.key});

  @override
  State<LiveEcgMonitor> createState() => _LiveEcgMonitorState();
}

class _LiveEcgMonitorState extends State<LiveEcgMonitor>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.panelDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.favorite_outline_rounded, color: AppTheme.crimson, size: 16),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '실시간 심전도 모니터 (Lead II · 25mm/s, 10mm/mV)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: AppTheme.softRedPill,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  'ST-Elevation (+2.1mm)',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.crimson,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.lightGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, color: AppTheme.green, size: 6),
                    SizedBox(width: 4),
                    Text(
                      'PVC 감지 안됨',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 84,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.ecgPaper,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.ecgGrid),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  return CustomPaint(
                    painter: _EcgWavePainter(progress: _animController.value),
                    size: const Size(double.infinity, 84),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EcgWavePainter extends CustomPainter {
  final double progress;

  _EcgWavePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppTheme.ecgGrid
      ..strokeWidth = 0.6;

    const gridSpacing = 12.0;
    for (double x = 0; x < size.width; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final ecgPaint = Paint()
      ..color = AppTheme.ecgRed
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    final baselineY = size.height * 0.58;
    const waveLength = 140.0;
    final offset = progress * waveLength;

    bool firstPoint = true;
    for (double x = 0; x <= size.width; x += 1.5) {
      final t = (x + offset) % waveLength;
      final y = _getEcgSample(t, waveLength, baselineY);

      if (firstPoint) {
        path.moveTo(x, y);
        firstPoint = false;
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, ecgPaint);
  }

  double _getEcgSample(double t, double waveLength, double base) {
    final norm = t / waveLength;

    if (norm < 0.15) {
      return base;
    } else if (norm < 0.22) {
      final pNorm = (norm - 0.15) / 0.07;
      return base - sin(pNorm * pi) * 6.0;
    } else if (norm < 0.28) {
      return base;
    } else if (norm < 0.31) {
      return base + 5.0;
    } else if (norm < 0.36) {
      final rNorm = (norm - 0.31) / 0.05;
      if (rNorm < 0.5) {
        return base + 5.0 - (rNorm * 2) * 44.0;
      } else {
        return (base - 39.0) + ((rNorm - 0.5) * 2) * 50.0;
      }
    } else if (norm < 0.40) {
      return base + 11.0;
    } else if (norm < 0.58) {
      final stNorm = (norm - 0.40) / 0.18;
      final stElevatedBase = base - 7.5;
      return stElevatedBase - sin(stNorm * pi) * 8.0;
    } else {
      return base;
    }
  }

  @override
  bool shouldRepaint(covariant _EcgWavePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
