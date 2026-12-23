import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/helper/launcher_helper.dart';
import 'package:fitness_admin_chat/core/util/snack_bar_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

class ImagePreviewDialog extends StatelessWidget {
  const ImagePreviewDialog({
    super.key,
    required this.imageUrl,
    this.title,
  });

  final String imageUrl;
  final String? title;

  static Future<void> show(
    BuildContext context, {
    required String imageUrl,
    String? title,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (_) => ImagePreviewDialog(imageUrl: imageUrl, title: title),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.5,
              child: ImageMultiType(
                url: imageUrl,
                fit: BoxFit.contain,
                width: 1.sw,
                height: 0.85.sh,
              ),
            ),
          ),
          Positioned(
            top: 16.h,
            left: 12.w,
            right: 12.w,
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'إغلاق',
                    icon: Container(
                      padding: EdgeInsets.all(6.r),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: ImageMultiType(
                        url: Icons.close_rounded,
                        color: Colors.white,
                        width: 22.r,
                        height: 22.r,
                      ),
                    ),
                  ),
                  if (title != null && title!.trim().isNotEmpty)
                    Expanded(
                      child: DrawableText(
                        text: title!,
                        color: Colors.white,
                        size: 14.sp,
                        fontWeight: FontWeight.w600,
                        maxLines: 1,
                      ),
                    )
                  else
                    const Spacer(),
                  if (imageUrl.startsWith('http')) ...[
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: imageUrl));
                        NoteMessage.showSuccessSnackBar(
                          context: context,
                          message: 'تم نسخ رابط الصورة',
                        );
                      },
                      tooltip: 'نسخ الرابط',
                      icon: Container(
                        padding: EdgeInsets.all(6.r),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: ImageMultiType(
                          url: Icons.copy_rounded,
                          color: Colors.white,
                          width: 20.r,
                          height: 20.r,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => LauncherHelper.openPage(imageUrl),
                      tooltip: 'فتح في المتصفح',
                      icon: Container(
                        padding: EdgeInsets.all(6.r),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: ImageMultiType(
                          url: Icons.open_in_new_rounded,
                          color: Colors.white,
                          width: 20.r,
                          height: 20.r,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
