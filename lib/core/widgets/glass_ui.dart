import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:test_nest/core/utils/theme/theme.dart';

/// Global glassmorphism performance toggle.
/// Set [enableBackdropBlur] to false on low-end devices to use crisp solid-surface fallbacks.
class GlassSurfaceConfig {
  static bool enableBackdropBlur = true;

  static bool shouldBlur(BuildContext context, bool? override) {
    if (override != null) return override;
    if (!enableBackdropBlur) return false;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return !disableAnimations;
  }
}

/// Soft-light warm canvas with subtle pastel ambient orbs behind frosted glass surfaces.
class GlassBackdrop extends StatelessWidget {
  final Widget child;
  final List<Color>? orbColors;

  const GlassBackdrop({
    super.key,
    required this.child,
    this.orbColors,
  });

  @override
  Widget build(BuildContext context) {
    final c1 = (orbColors != null && orbColors!.isNotEmpty)
        ? orbColors![0]
        : AppColors.primary;
    final c2 = (orbColors != null && orbColors!.length > 1)
        ? orbColors![1]
        : AppColors.secondary;
    final c3 = (orbColors != null && orbColors!.length > 2)
        ? orbColors![2]
        : AppColors.mint;

    return Container(
      color: AppColors.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: IgnorePointer(
              child: _PastelOrb(
                size: 260,
                color: c1.withValues(alpha: 0.14),
              ),
            ),
          ),
          Positioned(
            top: 140,
            left: -90,
            child: IgnorePointer(
              child: _PastelOrb(
                size: 220,
                color: c2.withValues(alpha: 0.14),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -40,
            child: IgnorePointer(
              child: _PastelOrb(
                size: 240,
                color: c3.withValues(alpha: 0.16),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _PastelOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _PastelOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

/// Core frosted glass container with translucent border, soft shadow, and solid-surface fallback.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final Color? tintColor;
  final double opacity;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;
  final bool? enableBlur;
  final double? width;
  final double? height;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = AppRadius.xl,
    this.blurSigma = 12,
    this.tintColor,
    this.opacity = 0.80,
    this.borderColor,
    this.gradient,
    this.boxShadow,
    this.enableBlur,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final useBlur = GlassSurfaceConfig.shouldBlur(context, enableBlur);
    final baseColor = tintColor ?? AppColors.surface;
    final effectiveColor = useBlur
        ? baseColor.withValues(alpha: opacity)
        : baseColor.withValues(alpha: 0.97);

    final decoration = BoxDecoration(
      color: gradient == null ? effectiveColor : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: borderColor ?? AppColors.border.withValues(alpha: 0.9),
        width: 1.1,
      ),
      boxShadow: boxShadow ?? AppShadows.glass,
    );

    final content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: decoration,
      child: child,
    );

    return Container(
      margin: margin,
      child: useBlur
          ? ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: content,
              ),
            )
          : content,
    );
  }
}

/// Interactive frosted glass card with optional tap feedback and entrance fade.
class GlassCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final Gradient? gradient;
  final bool? enableBlur;
  final double opacity;

  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.borderRadius = AppRadius.xl,
    this.tintColor,
    this.borderColor,
    this.gradient,
    this.enableBlur = false,
    this.opacity = 0.86,
  });

  @override
  Widget build(BuildContext context) {
    final container = GlassContainer(
      margin: margin,
      padding: padding,
      borderRadius: borderRadius,
      tintColor: tintColor,
      borderColor: borderColor,
      gradient: gradient,
      enableBlur: enableBlur,
      opacity: opacity,
      boxShadow: AppShadows.card,
      child: child,
    );

    if (onTap == null) return container;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(borderRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: container,
      ),
    );
  }
}

/// Frosted glass top app bar supporting responsive titles and safe areas.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;
  final bool centerTitle;

  const GlassAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.centerTitle = false,
  });

  @override
  Size get preferredSize => Size.fromHeight(
        kToolbarHeight + (bottom?.preferredSize.height ?? 0) + 4,
      );

  @override
  Widget build(BuildContext context) {
    final useBlur = GlassSurfaceConfig.shouldBlur(context, null);
    final bar = AppBar(
      title: subtitle == null
          ? Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : Column(
              crossAxisAlignment: centerTitle
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
      centerTitle: centerTitle,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      actions: actions,
      bottom: bottom,
      backgroundColor: useBlur
          ? AppColors.surface.withValues(alpha: 0.78)
          : AppColors.surface.withValues(alpha: 0.96),
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const Border(
        bottom: BorderSide(color: AppColors.border, width: 1),
      ),
    );

    if (!useBlur) return bar;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: bar,
      ),
    );
  }
}

/// Destination model for [GlassBottomNavigation] and adaptive tablet navigation.
class GlassNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;

  const GlassNavItem({
    required this.icon,
    IconData? activeIcon,
    required this.label,
    this.badgeCount = 0,
  }) : activeIcon = activeIcon ?? icon;
}

/// Floating frosted-glass bottom navigation bar with safe-area padding.
class GlassBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassNavItem> items;
  final Color activeColor;

  const GlassBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.activeColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: GlassContainer(
          borderRadius: AppRadius.xxl,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          opacity: 0.88,
          borderColor: AppColors.border,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == currentIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.label,
                  child: InkWell(
                    onTap: () => onTap(index),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? activeColor.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 22,
                                color: selected
                                    ? activeColor
                                    : AppColors.textSecondary,
                              ),
                              if (item.badgeCount > 0)
                                Positioned(
                                  right: -6,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.danger,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      item.badgeCount > 9
                                          ? '9+'
                                          : '${item.badgeCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? activeColor
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass metric/stat card with optional animated numeric counter.
class GlassStatCard extends StatelessWidget {
  final String label;
  final String value;
  final int? numericValue;
  final IconData icon;
  final Color accentColor;
  final String? subtitle;
  final VoidCallback? onTap;

  const GlassStatCard({
    super.key,
    required this.label,
    required this.value,
    this.numericValue,
    required this.icon,
    this.accentColor = AppColors.primary,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderRadius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const Spacer(),
              if (onTap != null)
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (numericValue != null)
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: numericValue!),
              duration: const Duration(milliseconds: 450),
              builder: (_, val, __) => Text(
                '$val',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -0.4,
                ),
              ),
            )
          else
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.3,
              ),
            ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Consistent section header with optional subtitle and trailing action.
class GlassSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const GlassSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Styled input field built on the centralized glass input decoration tokens.
class GlassInputField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final bool enabled;

  const GlassInputField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
      maxLines: maxLines,
      readOnly: readOnly,
      onTap: onTap,
      enabled: enabled,
      style: AppTypography.bodyMedium,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
        suffixIcon: suffixIcon,
      ),
    );
  }
}

enum GlassButtonVariant { primary, secondary, outlined, danger }

/// Accessible, responsive button with loading state and tactile press feedback.
class GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final GlassButtonVariant variant;
  final bool expand;
  final double height;

  const GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = GlassButtonVariant.primary,
    this.expand = true,
    this.height = 50,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || isLoading;

    final Widget content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: variant == GlassButtonVariant.outlined ||
                      variant == GlassButtonVariant.secondary
                  ? AppColors.primaryDark
                  : Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    if (variant == GlassButtonVariant.outlined) {
      return SizedBox(
        width: expand ? double.infinity : null,
        height: height,
        child: OutlinedButton(
          onPressed: disabled ? null : onPressed,
          child: content,
        ),
      );
    }

    if (variant == GlassButtonVariant.secondary) {
      return SizedBox(
        width: expand ? double.infinity : null,
        height: height,
        child: ElevatedButton(
          onPressed: disabled ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primarySoft,
            foregroundColor: AppColors.primaryDark,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              side: const BorderSide(color: AppColors.border),
            ),
          ),
          child: content,
        ),
      );
    }

    final bgColor = variant == GlassButtonVariant.danger
        ? AppColors.danger
        : AppColors.primary;

    return SizedBox(
      width: expand ? double.infinity : null,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: variant == GlassButtonVariant.primary && !disabled
              ? AppGradients.primary
              : null,
          color: variant == GlassButtonVariant.danger || disabled
              ? (disabled ? AppColors.textMuted.withValues(alpha: 0.4) : bgColor)
              : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: disabled ? null : AppShadows.elevated,
        ),
        child: ElevatedButton(
          onPressed: disabled ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// Frosted profile header card for Owner, Teacher, and Student portals.
class GlassProfileCard extends StatelessWidget {
  final String name;
  final String? subtitle;
  final String? badgeText;
  final Color accentColor;
  final Widget? trailing;
  final List<Widget>? chips;
  final VoidCallback? onTap;

  const GlassProfileCard({
    super.key,
    required this.name,
    this.subtitle,
    this.badgeText,
    this.accentColor = AppColors.primary,
    this.trailing,
    this.chips,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'T';

    return GlassCard(
      onTap: onTap,
      enableBlur: true,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accentColor.withValues(alpha: 0.22),
                  AppColors.secondary.withValues(alpha: 0.22),
                ],
              ),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: accentColor.withValues(alpha: 0.25)),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall,
                  ),
                ],
                if (badgeText != null && badgeText!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          badgeText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                          ),
                        ),
                      ),
                      if (chips != null) ...chips!,
                    ],
                  ),
                ] else if (chips != null && chips!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: chips!),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Safe, consistent frosted list tile with proper Material ink surface.
class GlassListTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  const GlassListTile({
    super.key,
    required this.icon,
    this.iconColor = AppColors.primary,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: margin,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: AppRadius.lg,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ??
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
        ],
      ),
    );
  }
}

/// Frosted dialog shell that adapts to small and landscape viewports without overflow.
class GlassDialog extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color iconColor;
  final Widget content;
  final List<Widget> actions;

  const GlassDialog({
    super.key,
    required this.title,
    this.icon,
    this.iconColor = AppColors.primary,
    required this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppBreakpoints.isTablet(context) ? 480.0 : 400.0;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: GlassContainer(
          borderRadius: AppRadius.xxl,
          padding: const EdgeInsets.all(20),
          opacity: 0.94,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Icon(icon, color: iconColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.titleLarge.copyWith(fontSize: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                content,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> showGlassConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
  bool isDestructive = false,
  IconData? icon,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: title,
      icon: icon ??
          (isDestructive
              ? Icons.warning_amber_rounded
              : Icons.help_outline_rounded),
      iconColor: isDestructive ? AppColors.danger : AppColors.primary,
      content: Text(message, style: AppTypography.bodyMedium),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelText),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                isDestructive ? AppColors.danger : AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(100, 44),
          ),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Frosted bottom sheet with drag handle, keyboard awareness, and scroll safety.
class GlassBottomSheet extends StatelessWidget {
  final String? title;
  final Widget child;

  const GlassBottomSheet({
    super.key,
    this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: GlassContainer(
          borderRadius: AppRadius.xxl,
          opacity: 0.96,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                if (title != null && title!.isNotEmpty) ...[
                  Text(title!, style: AppTypography.titleLarge),
                  const SizedBox(height: 14),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showGlassBottomSheet<T>({
  required BuildContext context,
  String? title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => GlassBottomSheet(
      title: title,
      child: builder(ctx),
    ),
  );
}

/// Unified Loading / Empty / Error state view with clear CTA.
class GlassStateView extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const GlassStateView({
    super.key,
    required this.icon,
    this.iconColor = AppColors.primary,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  factory GlassStateView.empty({
    required String title,
    required String message,
    IconData icon = Icons.inbox_outlined,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      GlassStateView(
        icon: icon,
        iconColor: AppColors.primary,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  factory GlassStateView.error({
    String title = 'Something went wrong',
    required String message,
    String actionLabel = 'Try Again',
    VoidCallback? onAction,
  }) =>
      GlassStateView(
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.danger,
        title: title,
        message: message,
        actionLabel: onAction != null ? actionLabel : null,
        onAction: onAction,
      );

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: GlassCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 32, color: iconColor),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall,
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 18),
                  GlassButton(
                    label: actionLabel!,
                    onPressed: onAction,
                    height: 44,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Adaptive workspace scaffold: renders [GlassBottomNavigation] on phones
/// and a frosted [NavigationRail] on tablets/desktops/wide landscape viewports.
class AdaptiveGlassScaffold extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlassNavItem> destinations;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final Color activeColor;
  final List<Color>? orbColors;

  const AdaptiveGlassScaffold({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.activeColor = AppColors.primary,
    this.orbColors,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = AppBreakpoints.isTablet(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: GlassBackdrop(
        orbColors: orbColors,
        child: isWide
            ? Row(
                children: [
                  SafeArea(
                    right: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
                      child: GlassContainer(
                        borderRadius: AppRadius.xxl,
                        opacity: 0.88,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: NavigationRail(
                          selectedIndex: currentIndex,
                          onDestinationSelected: onDestinationSelected,
                          backgroundColor: Colors.transparent,
                          indicatorColor: activeColor.withValues(alpha: 0.16),
                          selectedIconTheme: IconThemeData(color: activeColor),
                          selectedLabelTextStyle: TextStyle(
                            color: activeColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          unselectedLabelTextStyle: const TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                          ),
                          labelType: NavigationRailLabelType.all,
                          destinations: destinations
                              .map(
                                (d) => NavigationRailDestination(
                                  icon: Icon(d.icon),
                                  selectedIcon: Icon(d.activeIcon),
                                  label: Text(d.label),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: body),
                ],
              )
            : body,
      ),
      bottomNavigationBar: isWide
          ? null
          : GlassBottomNavigation(
              currentIndex: currentIndex,
              onTap: onDestinationSelected,
              items: destinations,
              activeColor: activeColor,
            ),
    );
  }
}

/// Lightweight animated loading skeleton bar for frosted cards.
class GlassSkeleton extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const GlassSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadius.sm,
  });

  @override
  State<GlassSkeleton> createState() => _GlassSkeletonState();
}

class _GlassSkeletonState extends State<GlassSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnim) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final color = Color.lerp(
          AppColors.surfaceAlt,
          AppColors.primarySoft,
          _controller.value * 0.65,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}
