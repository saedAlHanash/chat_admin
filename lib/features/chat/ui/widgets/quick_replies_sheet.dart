import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:fitness_admin_chat/core/util/shared_preferences.dart';
import 'package:fitness_admin_chat/core/util/snack_bar_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

class QuickRepliesSheet extends StatefulWidget {
  const QuickRepliesSheet({
    super.key,
    required this.onSelect,
  });

  final ValueChanged<String> onSelect;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<String> onSelect,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickRepliesSheet(onSelect: onSelect),
    );
  }

  @override
  State<QuickRepliesSheet> createState() => _QuickRepliesSheetState();
}

class _QuickRepliesSheetState extends State<QuickRepliesSheet> {
  late List<String> _replies;
  final TextEditingController _controller = TextEditingController();
  bool _isAdding = false;

  @override
  void initState() {
    super.initState();
    _replies = AppSharedPreference.getQuickReplies();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addReply() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _replies.insert(0, text);
      _controller.clear();
      _isAdding = false;
    });
    await AppSharedPreference.saveQuickReplies(_replies);
    if (!mounted) return;
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: 'تمت إضافة الرد الجاهز',
    );
  }

  Future<void> _deleteReply(int index) async {
    setState(() {
      _replies.removeAt(index);
    });
    await AppSharedPreference.saveQuickReplies(_replies);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F5F9),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16.w,
              right: 16.w,
              top: 10.h,
              bottom: 16.h + bottomInset,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 0.74.sh),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 16.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 38.r,
                        height: 38.r,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        alignment: Alignment.center,
                        child: ImageMultiType(
                          url: Icons.bolt_rounded,
                          width: 22.r,
                          height: 22.r,
                          color: AppColorManager.mainColor,
                        ),
                      ),
                      10.horizontalSpace,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DrawableText(
                              text: 'الردود الجاهزة',
                              size: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1E1B4B),
                            ),
                            DrawableText(
                              text: 'اضغط على أي رد لإرساله فوراً (${_replies.length})',
                              size: 11.5.sp,
                              color: const Color(0xFF64748B),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: _isAdding
                            ? const Color(0xFFE2E8F0)
                            : AppColorManager.mainColor,
                        borderRadius: BorderRadius.circular(12.r),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12.r),
                          onTap: () => setState(() => _isAdding = !_isAdding),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            child: DrawableText(
                              text: _isAdding ? 'إلغاء' : 'رد جديد',
                              size: 12.5.sp,
                              fontWeight: FontWeight.w600,
                              color: _isAdding ? const Color(0xFF334155) : Colors.white,
                              drawablePadding: 4.w,
                              drawableStart: ImageMultiType(
                                url: _isAdding ? Icons.close_rounded : Icons.add_rounded,
                                width: 16.r,
                                height: 16.r,
                                color: _isAdding ? const Color(0xFF334155) : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _isAdding
                        ? Container(
                            margin: EdgeInsets.only(top: 14.h),
                            padding: EdgeInsets.all(12.r),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(color: const Color(0xFFDDD6FE)),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColorManager.mainColor.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                TextField(
                                  controller: _controller,
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.right,
                                  maxLines: 3,
                                  minLines: 2,
                                  autofocus: true,
                                  decoration: InputDecoration(
                                    hintText: 'اكتب نص الرد الجاهز هنا...',
                                    hintStyle: TextStyle(
                                      fontSize: 13.sp,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                                10.verticalSpace,
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColorManager.mainColor,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10.r),
                                      ),
                                      padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 9.h),
                                    ),
                                    onPressed: _addReply,
                                    child: DrawableText(
                                      text: 'حفظ الرد',
                                      color: Colors.white,
                                      size: 13.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  14.verticalSpace,
                  if (_replies.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 32.h),
                      child: DrawableText(
                        text: 'لا توجد ردود جاهزة حالياً',
                        color: const Color(0xFF94A3B8),
                        size: 14.sp,
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _replies.length,
                        separatorBuilder: (_, _) => 10.verticalSpace,
                        itemBuilder: (_, index) {
                          final reply = _replies[index];
                          return Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14.r),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(context);
                                widget.onSelect(reply);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14.r),
                                  border: Border.all(
                                    color: Colors.black.withValues(alpha: 0.05),
                                  ),
                                ),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        width: 3.5.w,
                                        color: const Color(0xFFDDD6FE),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 12.w,
                                            vertical: 12.h,
                                          ),
                                          child: DrawableText(
                                            text: reply,
                                            size: 13.5.sp,
                                            color: const Color(0xFF1E293B),
                                            textAlign: TextAlign.start,
                                            maxLines: 3,
                                          ),
                                        ),
                                      ),
                                      Center(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints: BoxConstraints.tightFor(
                                                width: 34.r,
                                                height: 34.r,
                                              ),
                                              tooltip: 'حذف الرد',
                                              onPressed: () => _deleteReply(index),
                                              icon: ImageMultiType(
                                                url: Icons.delete_outline_rounded,
                                                width: 18.r,
                                                height: 18.r,
                                                color: const Color(0xFF94A3B8),
                                              ),
                                            ),
                                            Padding(
                                              padding: EdgeInsetsDirectional.only(end: 8.w),
                                              child: Container(
                                                width: 30.r,
                                                height: 30.r,
                                                decoration: const BoxDecoration(
                                                  color: Color(0xFFEDE9FE),
                                                  shape: BoxShape.circle,
                                                ),
                                                alignment: Alignment.center,
                                                child: ImageMultiType(
                                                  url: Icons.send_rounded,
                                                  width: 14.r,
                                                  height: 14.r,
                                                  color: AppColorManager.mainColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
    );
  }
}
