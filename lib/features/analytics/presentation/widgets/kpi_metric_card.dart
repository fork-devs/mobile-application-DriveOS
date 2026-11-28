import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Minimalist, tactile KPI tile with press scale feedback and optional animated
/// count-up.
class KpiMetricCard extends StatefulWidget {
  /// Metric display title.
  final String title;

  /// Fallback formatted value string when [numericValue] is omitted.
  final String value;

  /// Optional numeric target used for animated count-up.
  final double? numericValue;

  /// Formatter applied to the animated [numericValue].
  final String Function(double value)? valueFormatter;

  /// Optional secondary caption displayed below the value.
  final String? subtitle;

  /// Leading badge icon.
  final IconData icon;

  /// Accent color for the icon badge.
  final Color accentColor;

  /// Optional tap callback enabling tactile press animation.
  final VoidCallback? onTap;

  /// Creates a [KpiMetricCard].
  const KpiMetricCard({
    super.key,
    required this.title,
    required this.value,
    this.numericValue,
    this.valueFormatter,
    this.subtitle,
    required this.icon,
    required this.accentColor,
    this.onTap,
  });

  @override
  State<KpiMetricCard> createState() => _KpiMetricCardState();
}

class _KpiMetricCardState extends State<KpiMetricCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown:
          widget.onTap != null ? (_) => setState(() => _isPressed = true) : null,
      onTapUp:
          widget.onTap != null ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel:
          widget.onTap != null ? () => setState(() => _isPressed = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE8EDF4)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: widget.accentColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      widget.icon,
                      color: widget.accentColor,
                      size: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildValueText(),
              if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.subtitle!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF94A3B8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildValueText() {
    const style = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: DriveOSColors.graphiteText,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    if (widget.numericValue == null || widget.valueFormatter == null) {
      return Text(
        widget.value,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: widget.numericValue!),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          widget.valueFormatter!(animatedValue),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}
