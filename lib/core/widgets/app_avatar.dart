import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/extensions/extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 44,
    this.radius = 12,
    this.borderColor,
    this.borderWidth = 0,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final double radius;
  final Color? borderColor;
  final double borderWidth;

  static const List<List<Color>> _lightGradients = [
    [Color(0xFF7C3AED), Color(0xFF4F46E5)],
    [Color(0xFF0EA5E9), Color(0xFF2563EB)],
    [Color(0xFF10B981), Color(0xFF059669)],
    [Color(0xFFF59E0B), Color(0xFFD97706)],
    [Color(0xFFEC4899), Color(0xFF8B5CF6)],
    [Color(0xFF14B8A6), Color(0xFF0D9488)],
    [Color(0xFFF97316), Color(0xFFEA580C)],
    [Color(0xFF6366F1), Color(0xFF4338CA)],
  ];

  static const List<List<Color>> _darkGradients = [
    [Color(0xFF6D5CAE), Color(0xFF483B8A)],
    [Color(0xFF1E7FB3), Color(0xFF1E4F9C)],
    [Color(0xFF1A8264), Color(0xFF115E48)],
    [Color(0xFFC2821E), Color(0xFF9A5F10)],
    [Color(0xFFB5417C), Color(0xFF6C3E9E)],
    [Color(0xFF19827A), Color(0xFF115B56)],
    [Color(0xFFB95A22), Color(0xFF8D3E12)],
    [Color(0xFF4D52AC), Color(0xFF363980)],
  ];

  List<Color> _gradientForName(String input, bool isDark) {
    final palette = isDark ? _darkGradients : _lightGradients;
    final key = input.trim().isEmpty ? '?' : input.trim();
    final hash = key.codeUnits.fold<int>(0, (acc, unit) => (acc * 31 + unit) & 0x7fffffff);
    return palette[hash % palette.length];
  }

  String _initialForName(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '؟';
    return trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasValidUrl = !imageUrl.isBlank;
    final colors = _gradientForName(name, isDark);
    final innerRadius = BorderRadius.circular(radius.r);
    final outerRadius = BorderRadius.circular((radius + borderWidth).r);

    Widget content;
    if (hasValidUrl) {
      content = ImageMultiType(
        url: imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
      );
    } else {
      content = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        alignment: Alignment.center,
        child: DrawableText(
          text: _initialForName(name),
          size: (size * 0.42).sp,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    }

    final clipped = ClipRRect(
      borderRadius: innerRadius,
      child: SizedBox(
        width: size,
        height: size,
        child: content,
      ),
    );

    if (borderWidth > 0 && borderColor != null) {
      return Container(
        padding: EdgeInsets.all(borderWidth),
        decoration: BoxDecoration(
          color: borderColor,
          borderRadius: outerRadius,
        ),
        child: clipped,
      );
    }

    return clipped;
  }
}
