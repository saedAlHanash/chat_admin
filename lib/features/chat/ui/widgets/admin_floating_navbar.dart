import 'dart:ui';

import 'package:drawable_text/drawable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

/// Split Floating Navigation Bar replicating fitness_storm's Apple News+ style:
/// Main glass capsule (Support, Monitor, Groups) + Detached circular button (Users).
class AdminFloatingNavbar extends StatelessWidget {
  const AdminFloatingNavbar({
    super.key,
    required this.currentIndex,
    required this.unreadSupportCount,
    required this.onTap,
  });

  final int currentIndex;
  final int unreadSupportCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final activeColor = colors.primary;
    final inactiveColor = colors.onSurfaceVariant;
    final glassBg = theme.cardColor.withValues(alpha: 0.78);
    final borderColor = colors.outlineVariant;
    final shadowColor = theme.shadowColor;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(left: 18.w, right: 18.w, bottom: 16.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Main Glass Capsule: Support (0), Monitor (1), Groups (2)
            Expanded(
              child: SizedBox(
                height: 60.r,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50.r),
                    boxShadow: [
                      BoxShadow(
                        color: shadowColor,
                        blurRadius: 18,
                        spreadRadius: 0.5,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(50.r),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w),
                        decoration: BoxDecoration(
                          color: glassBg,
                          borderRadius: BorderRadius.circular(50.r),
                          border: Border.all(color: borderColor, width: 1),
                        ),
                        child: Row(
                          children: [
                            _NavCapsuleItem(
                              icon: Icons.support_agent_rounded,
                              label: 'الدعم',
                              isActive: currentIndex == 0,
                              activeColor: activeColor,
                              inactiveColor: inactiveColor,
                              badgeCount: unreadSupportCount,
                              onTap: () => onTap(0),
                            ),
                            _NavCapsuleItem(
                              icon: Icons.visibility_rounded,
                              label: 'المراقبة',
                              isActive: currentIndex == 1,
                              activeColor: activeColor,
                              inactiveColor: inactiveColor,
                              onTap: () => onTap(1),
                            ),
                            _NavCapsuleItem(
                              icon: Icons.groups_rounded,
                              label: 'المجموعات',
                              isActive: currentIndex == 2,
                              activeColor: activeColor,
                              inactiveColor: inactiveColor,
                              onTap: () => onTap(2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(width: 14.w),

            // Detached Circular Button: Users (3)
            GestureDetector(
              onTap: () => onTap(3),
              child: Container(
                width: 60.r,
                height: 60.r,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: shadowColor,
                      blurRadius: 18,
                      spreadRadius: 0.5,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: currentIndex == 3
                            ? activeColor.withValues(alpha: 0.22)
                            : glassBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: currentIndex == 3
                              ? activeColor.withValues(alpha: 0.45)
                              : borderColor,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedScale(
                            scale: currentIndex == 3 ? 1.12 : 1.0,
                            duration: const Duration(milliseconds: 280),
                            child: ImageMultiType(
                              url: Icons.person_search_rounded,
                              width: 23.r,
                              height: 23.r,
                              color: currentIndex == 3 ? activeColor : inactiveColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavCapsuleItem extends StatelessWidget {
  const _NavCapsuleItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          margin: EdgeInsets.symmetric(vertical: 6.h, horizontal: 2.w),
          decoration: BoxDecoration(
            color: isActive ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(40.r),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedScale(
                    scale: isActive ? 1.12 : 1.0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: ImageMultiType(
                      url: icon,
                      width: 22.r,
                      height: 22.r,
                      color: isActive ? activeColor : inactiveColor,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -5.h,
                      left: -10.w,
                      child: Container(
                        constraints: BoxConstraints(minWidth: 17.r),
                        height: 17.r,
                        padding: EdgeInsets.symmetric(horizontal: 4.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: DrawableText(
                          text: badgeCount > 99 ? '99+' : '$badgeCount',
                          size: 9.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              1.verticalSpace,
              DrawableText(
                text: label,
                size: 10.sp,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? activeColor : inactiveColor,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
