import 'package:flutter/material.dart';

/// Reduced-motion-aware primary set-completion button (`#228`).
class AnimatedCompleteButton extends StatefulWidget {
  const AnimatedCompleteButton({
    super.key,
    required this.isComplete,
    this.isPr = false,
    required this.onPressed,
    this.minHeight = 48,
    this.completeLabel = 'Completed',
    this.incompleteLabel = 'Complete Set',
    this.fontSize,
  });

  final bool isComplete;
  final bool isPr;
  final VoidCallback onPressed;
  final double minHeight;
  final String completeLabel;
  final String incompleteLabel;
  final double? fontSize;

  @override
  State<AnimatedCompleteButton> createState() => _AnimatedCompleteButtonState();
}

class _AnimatedCompleteButtonState extends State<AnimatedCompleteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 1.04).chain(CurveTween(curve: Curves.easeOut)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.04, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 55,
    ),
  ]).animate(_controller);

  @override
  void didUpdateWidget(covariant AnimatedCompleteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isComplete && widget.isComplete) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _controller.forward(from: 0.0);
      } else {
        _controller.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    final dur = reduceMotion ? Duration.zero : const Duration(milliseconds: 190);
    final bgColor = widget.isComplete ? const Color(0xFF2EA043) : scheme.primary;
    final fgColor = widget.isComplete ? Colors.white : scheme.onPrimary;

    final button = AnimatedContainer(
      duration: dur,
      curve: Curves.easeOut,
      constraints: BoxConstraints(minHeight: widget.minHeight),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: widget.onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.isComplete ? Icons.check_circle : Icons.check,
                  color: fgColor,
                  size: widget.minHeight >= 64 ? 26 : 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.isComplete ? widget.completeLabel : widget.incompleteLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontWeight: FontWeight.bold,
                      fontSize: widget.fontSize ?? (widget.minHeight >= 64 ? 20 : 15),
                    ),
                  ),
                ),
                if (widget.isComplete && widget.isPr) ...[
                  const SizedBox(width: 8),
                  AnimatedScale(
                    scale: 1.0,
                    duration: dur,
                    curve: Curves.easeOutBack,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '★ PR',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (reduceMotion) return button;
    return ScaleTransition(scale: _scale, child: button);
  }
}

/// Compact reduced-motion-aware checkmark pulse icon for List, Card, and
/// Wallboard queue rows (`#228`).
class AnimatedCompleteIcon extends StatelessWidget {
  const AnimatedCompleteIcon({
    super.key,
    required this.isComplete,
    this.size = 22,
    this.incompleteIcon = Icons.check_circle_outline,
  });

  final bool isComplete;
  final double size;
  final IconData incompleteIcon;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final icon = Icon(
      isComplete ? Icons.check_circle : incompleteIcon,
      key: ValueKey<bool>(isComplete),
      size: size,
      color: isComplete ? const Color(0xFF3FB950) : null,
    );
    if (reduceMotion) return icon;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween<double>(begin: 0.78, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
      child: icon,
    );
  }
}
