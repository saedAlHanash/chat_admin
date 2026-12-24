class CompressConfig {
  final int quality;
  final int percentage; // 0-100
  final String format; // e.g., 'jpg', 'mp4', 'mp3'

  const CompressConfig({
    this.quality = 80,
    this.percentage = 70,
    this.format = '',
  });
}

class ImageCompressConfig extends CompressConfig {
  final int maxWidth;
  final int maxHeight;

  const ImageCompressConfig({
    int quality = 80,
    String format = 'jpg',
    this.maxWidth = 1024,
    this.maxHeight = 1024,
  }) : super(quality: quality, format: format);
}

enum VideoCompressionLevel {
  low(estimatedRatio: 0.22, qualityValue: 40),
  medium(estimatedRatio: 0.35, qualityValue: 65),
  high(estimatedRatio: 0.60, qualityValue: 85);

  const VideoCompressionLevel({
    required this.estimatedRatio,
    required this.qualityValue,
  });

  /// Approximate output size ratio relative to original mobile camera video.
  final double estimatedRatio;
  final int qualityValue;
}

class VideoCompressConfig extends CompressConfig {
  final bool includeAudio;
  final String frameRate;
  final VideoCompressionLevel level;

  const VideoCompressConfig({
    int quality = 65,
    this.includeAudio = true,
    this.frameRate = '30',
    this.level = .medium,
  }) : super(quality: quality);
}
