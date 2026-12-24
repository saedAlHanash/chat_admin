import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart';

import 'compress_config.dart';
import 'compressor_base.dart';

class VideoCompressor implements CompressorBase {
  static Subscription subscribeProgress(void Function(double) onProgress) =>
      VideoCompress.compressProgress$.subscribe(onProgress);

  static Future<MediaInfo> getMediaInfo(String path) => VideoCompress.getMediaInfo(path);

  static Future<File> getThumbnail(String path) =>
      VideoCompress.getFileThumbnail(path, quality: 75);

  static Future<void> cancel() => VideoCompress.cancelCompression();

  static VideoQuality _mapQuality(VideoCompressionLevel level) {
    return switch (level) {
      .low => VideoQuality.LowQuality,
      .medium => VideoQuality.MediumQuality,
      .high => VideoQuality.DefaultQuality,
    };
  }

  @override
  Future<File?> compress(File file, {CompressConfig? config}) async {
    final videoConfig = config as VideoCompressConfig? ?? const VideoCompressConfig();

    try {
      final info = await VideoCompress.compressVideo(
        file.path,
        quality: _mapQuality(videoConfig.level),
        deleteOrigin: false,
        includeAudio: videoConfig.includeAudio,
        frameRate: int.tryParse(videoConfig.frameRate) ?? 30,
      );
      final compressed = info?.file;
      if (compressed != null && await compressed.exists()) {
        final originalSize = await file.length();
        final compressedSize = await compressed.length();
        return compressedSize < originalSize ? compressed : file;
      }
    } catch (e) {
      debugPrint('VideoCompressor failed: $e');
    }
    return file;
  }
}
