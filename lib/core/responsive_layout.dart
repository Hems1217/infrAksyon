import 'package:flutter/material.dart';
import 'app_theme.dart';

enum DeviceFormFactor { phone, tablet, laptop }

/// Shared responsive breakpoints and adaptive layout helpers for
/// Phones (< 600), Tablets (600..1023), and Laptops/Desktops (>= 1024).
class ResponsiveLayout {
  ResponsiveLayout._();

  static const double tabletBreakpoint = 600.0;
  static const double laptopBreakpoint = 1024.0;

  static DeviceFormFactor formFactorForWidth(double width) {
    if (width >= laptopBreakpoint) return DeviceFormFactor.laptop;
    if (width >= tabletBreakpoint) return DeviceFormFactor.tablet;
    return DeviceFormFactor.phone;
  }

  static DeviceFormFactor of(BuildContext context) =>
      formFactorForWidth(MediaQuery.sizeOf(context).width);

  static bool isPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tabletBreakpoint;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= tabletBreakpoint && w < laptopBreakpoint;
  }

  static bool isLaptop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= laptopBreakpoint;

  static EdgeInsets pagePadding(BuildContext context) {
    return switch (of(context)) {
      DeviceFormFactor.phone => const EdgeInsets.all(14),
      DeviceFormFactor.tablet => const EdgeInsets.all(20),
      DeviceFormFactor.laptop => const EdgeInsets.all(24),
    };
  }

  /// Centers scrollable content at [maxWidth] on tablets and laptops while
  /// staying edge-to-edge on phones.
  static Widget constrain({
    required Widget child,
    double maxWidth = 980,
  }) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }

  /// Presents modals as a centered rounded dialog on tablets/laptops (>= 640px)
  /// and as a native bottom sheet on phones.
  static Future<T?> showAdaptiveSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    double maxDialogWidth = 600,
    double maxSheetFraction = 0.92,
  }) {
    final size = MediaQuery.sizeOf(context);
    if (size.width >= 640) {
      return showDialog<T>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxDialogWidth,
              maxHeight: size.height * 0.88,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Material(
                color: AppColors.pureWhite,
                child: builder(ctx),
              ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: maxSheetFraction,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: Material(
            color: AppColors.pureWhite,
            child: builder(ctx),
          ),
        ),
      ),
    );
  }
}

/// Builds a 1-column list on phones and a multi-column equal-height card wrap
/// on tablets/laptops without GridView aspect-ratio clipping.
class ResponsiveCardGrid extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final int tabletColumns;
  final int laptopColumns;

  const ResponsiveCardGrid({
    super.key,
    required this.children,
    this.spacing = 12,
    this.tabletColumns = 2,
    this.laptopColumns = 2,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1000
            ? laptopColumns
            : (w >= 620 ? tabletColumns : 1);

        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < children.length; i += cols) {
          final slice = children.skip(i).take(cols).toList();
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int c = 0; c < cols; c++) ...[
                  Expanded(
                    child: c < slice.length ? slice[c] : const SizedBox.shrink(),
                  ),
                  if (c < cols - 1) SizedBox(width: spacing),
                ],
              ],
            ),
          );
          if (i + cols < children.length) {
            rows.add(SizedBox(height: spacing));
          }
        }
        return Column(children: rows);
      },
    );
  }
}
