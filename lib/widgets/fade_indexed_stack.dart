import 'package:material_ui/material_ui.dart';

/// Keeps every tab alive (so search/scroll state survives) while cross-fading
/// between them instead of switching instantly.
class FadeIndexedStack extends StatelessWidget {
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 260),
  });

  final int index;
  final List<Widget> children;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          IgnorePointer(
            ignoring: i != index,
            child: ExcludeSemantics(
              excluding: i != index,
              child: AnimatedOpacity(
                opacity: i == index ? 1 : 0,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: AnimatedSlide(
                  offset: i == index ? Offset.zero : const Offset(0, 0.012),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: TickerMode(
                    enabled: i == index,
                    child: RepaintBoundary(child: children[i]),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
