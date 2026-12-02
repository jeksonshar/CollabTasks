import 'package:flutter/widgets.dart';

typedef ResponsiveLayoutWidgetBuilder =
    Widget Function(BuildContext context, BoxConstraints constraints, bool isWide);

/// Selects a UI branch from the constraints available to this widget.
///
/// This deliberately has no knowledge of device models, orientation, or
/// business state. Use local constraints for local layout decisions.
class ResponsiveLayoutBuilder extends StatelessWidget {
  const ResponsiveLayoutBuilder({required this.breakpoint, required this.builder, super.key});

  final double breakpoint;
  final ResponsiveLayoutWidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(context, constraints, constraints.maxWidth >= breakpoint),
    );
  }
}
