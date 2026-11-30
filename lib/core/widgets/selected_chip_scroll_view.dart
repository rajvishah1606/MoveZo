import 'package:flutter/material.dart';

/// Horizontal scroller for a row of fixed-width chips that keeps the selected
/// chip in view: it scrolls to [selectedIndex] on first layout and whenever
/// the selection (or chip count) changes, e.g. after a custom date/time is
/// picked and appended as the last chip.
class SelectedChipScrollView extends StatefulWidget {
  const SelectedChipScrollView({
    required this.selectedIndex,
    required this.itemCount,
    required this.itemExtent,
    required this.child,
    this.spacing = 6,
    super.key,
  });

  /// Index of the selected chip, or a negative value when none is selected.
  final int selectedIndex;
  final int itemCount;

  /// Width of one chip, excluding [spacing].
  final double itemExtent;
  final double spacing;
  final Widget child;

  @override
  State<SelectedChipScrollView> createState() => _SelectedChipScrollViewState();
}

class _SelectedChipScrollViewState extends State<SelectedChipScrollView> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _scheduleReveal(animate: false);
  }

  @override
  void didUpdateWidget(covariant SelectedChipScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.itemCount != widget.itemCount) {
      _scheduleReveal(animate: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Waits for layout so a newly appended chip is part of the scroll extent.
  void _scheduleReveal({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients || widget.selectedIndex < 0) {
        return;
      }
      final position = _controller.position;
      final start = widget.selectedIndex * (widget.itemExtent + widget.spacing);
      final end = start + widget.itemExtent;
      final double target;
      if (start < position.pixels) {
        target = start;
      } else if (end > position.pixels + position.viewportDimension) {
        target = end - position.viewportDimension;
      } else {
        return; // Already fully visible.
      }
      final offset = target.clamp(0.0, position.maxScrollExtent);
      if (animate) {
        _controller.animateTo(
          offset,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _controller.jumpTo(offset);
      }
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    scrollDirection: Axis.horizontal,
    child: widget.child,
  );
}
