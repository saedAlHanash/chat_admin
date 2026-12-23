import 'dart:ui';

import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

class MessageActionItem {
  const MessageActionItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.isDestructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final bool isDestructive;
}

Future<void> showMessageActionsPopup({
  required BuildContext context,
  required Offset anchorPosition,
  required List<MessageActionItem> items,
  bool alignEnd = false,
}) {
  if (items.isEmpty) return Future.value();

  final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'dismiss_message_menu',
    barrierColor: Colors.black.withValues(alpha: isIOS ? 0.14 : 0.08),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, _) {
      final size = MediaQuery.of(dialogContext).size;
      final padding = MediaQuery.of(dialogContext).padding;
      final menuWidth = 196.w;
      final estimatedHeight = (items.length * 46.h) + 12.h;

      double left = alignEnd ? anchorPosition.dx - menuWidth + 16.w : anchorPosition.dx - 16.w;
      left = left.clamp(12.w, size.width - menuWidth - 12.w);

      double top = anchorPosition.dy + 10.h;
      if (top + estimatedHeight > size.height - padding.bottom - 16.h) {
        top = (anchorPosition.dy - estimatedHeight - 10.h).clamp(padding.top + 12.h, size.height);
      }

      final menuContent = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.6,
                color: isIOS
                    ? Colors.black.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
              ),
            _PopupActionRow(
              item: items[i],
              isIOS: isIOS,
              onPressed: () {
                Navigator.of(dialogContext).pop();
                items[i].onTap();
              },
            ),
          ],
        ],
      );

      final Widget menuCard = isIOS
          ? ClipRRect(
              borderRadius: BorderRadius.circular(18.r),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  width: menuWidth,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.65),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: menuContent,
                ),
              ),
            )
          : Material(
              color: Colors.white,
              elevation: 10,
              shadowColor: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16.r),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: menuWidth,
                child: menuContent,
              ),
            );

      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: menuCard,
          ),
        ],
      );
    },
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
          alignment: alignEnd ? Alignment.topRight : Alignment.topLeft,
          child: child,
        ),
      );
    },
  );
}

class _PopupActionRow extends StatelessWidget {
  const _PopupActionRow({
    required this.item,
    required this.isIOS,
    required this.onPressed,
  });

  final MessageActionItem item;
  final bool isIOS;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = item.isDestructive
        ? AppColorManager.red
        : (item.color ?? const Color(0xFF1E293B));

    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: isIOS ? 12.h : 11.h),
        child: Row(
          children: [
            Expanded(
              child: DrawableText(
                text: item.label,
                size: 13.5.sp,
                fontWeight: item.isDestructive ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
            10.horizontalSpace,
            ImageMultiType(
              url: item.icon,
              width: 19.r,
              height: 19.r,
              color: item.isDestructive ? AppColorManager.red : (item.color ?? AppColorManager.mainColor),
            ),
          ],
        ),
      ),
    );
  }
}

class SwipeToReplyWidget extends StatefulWidget {
  const SwipeToReplyWidget({
    super.key,
    required this.child,
    required this.enabled,
    required this.onReply,
    this.onLongPressStart,
  });

  final Widget child;
  final bool enabled;
  final VoidCallback onReply;
  final GestureLongPressStartCallback? onLongPressStart;

  @override
  State<SwipeToReplyWidget> createState() => _SwipeToReplyWidgetState();
}

class _SwipeToReplyWidgetState extends State<SwipeToReplyWidget>
    with SingleTickerProviderStateMixin {
  static const double _triggerDistance = 56.0;
  static const double _maxDragDistance = 76.0;

  double _dragOffset = 0.0;
  bool _triggered = false;

  late final AnimationController _resetController;
  late Animation<double> _resetAnimation;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        setState(() => _dragOffset = _resetAnimation.value);
      });
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _animateBack() {
    _resetAnimation = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _resetController, curve: Curves.easeOutCubic),
    );
    _resetController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dragOffset / _triggerDistance).clamp(0.0, 1.0);

    return GestureDetector(
      onLongPressStart: widget.onLongPressStart,
      onHorizontalDragUpdate: widget.enabled
          ? (details) {
              if (_resetController.isAnimating) _resetController.stop();
              final delta = details.delta.dx;
              if (delta > 0 || _dragOffset > 0) {
                final next = (_dragOffset + delta).clamp(0.0, _maxDragDistance);
                setState(() => _dragOffset = next);
                if (!_triggered && next >= _triggerDistance) {
                  _triggered = true;
                  HapticFeedback.lightImpact();
                } else if (_triggered && next < _triggerDistance) {
                  _triggered = false;
                }
              }
            }
          : null,
      onHorizontalDragEnd: widget.enabled
          ? (_) {
              if (_triggered) {
                widget.onReply();
              }
              _triggered = false;
              _animateBack();
            }
          : null,
      onHorizontalDragCancel: widget.enabled
          ? () {
              _triggered = false;
              _animateBack();
            }
          : null,
      child: Stack(
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        children: [
          if (_dragOffset > 4)
            Positioned(
              left: 4.w,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.65 + (0.35 * progress),
                  child: Container(
                    width: 30.r,
                    height: 30.r,
                    decoration: BoxDecoration(
                      color: AppColorManager.mainColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: ImageMultiType(
                      url: Icons.reply_rounded,
                      width: 17.r,
                      height: 17.r,
                      color: AppColorManager.mainColor,
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
