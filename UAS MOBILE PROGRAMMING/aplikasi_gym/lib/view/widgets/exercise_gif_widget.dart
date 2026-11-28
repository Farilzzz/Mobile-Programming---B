import 'package:flutter/material.dart';

class ExerciseGifWidget extends StatelessWidget {
  final String gifUrl;
  final String fallbackMuscle;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const ExerciseGifWidget({
    super.key,
    required this.gifUrl,
    this.fallbackMuscle = '',
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.borderRadius,
  });

  String _getImageAsset(String muscle) {
    switch (muscle.toLowerCase()) {
      case 'chest':
        return 'assets/images/chest.png';
      case 'back':
      case 'lats':
      case 'middle_back':
        return 'assets/images/back.png';
      case 'biceps':
        return 'assets/images/biceps.png';
      case 'triceps':
        return 'assets/images/triceps.png';
      case 'legs':
      case 'quadriceps':
      case 'calves':
        return 'assets/images/legs.jpg';
      case 'abdominals':
        return 'assets/images/abs.jpg';
      case 'shoulders':
      case 'traps':
        return 'assets/images/shoulders.png';
      default:
        return 'assets/images/gym_logo.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(16);

    if (gifUrl.isEmpty || !gifUrl.startsWith('http')) {
      return _buildFallback(radius);
    }

    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        gifUrl,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            return child;
          }
          final totalBytes = loadingProgress.expectedTotalBytes;
          final loadedBytes = loadingProgress.cumulativeBytesLoaded;
          final progress = (totalBytes != null && totalBytes > 0)
              ? loadedBytes / totalBytes
              : null;

          return Container(
            width: width,
            height: height,
            color: const Color(0xFF2C2C2E),
            alignment: Alignment.center,
            child: SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2.5,
                color: const Color(0xFF00F0FF),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildFallback(radius);
        },
      ),
    );
  }

  Widget _buildFallback(BorderRadius radius) {
    if (fallbackMuscle.isNotEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          _getImageAsset(fallbackMuscle),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stackTrace) =>
              _buildPlaceholder(radius),
        ),
      );
    }
    return _buildPlaceholder(radius);
  }

  Widget _buildPlaceholder(BorderRadius radius) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: radius,
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fitness_center_rounded, color: Colors.white38, size: 36),
          SizedBox(height: 6),
          Text(
            'Exercise Animation',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white38,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
