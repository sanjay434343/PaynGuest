import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';

/// Animates [initialText] ("Welcome here") and [quoteText] in a continuous loop
/// where each individual letter flies in from bottom to top.
class TypingQuoteText extends StatefulWidget {
  const TypingQuoteText({
    super.key,
    required this.initialText,
    required this.quoteText,
    this.style,
    this.quoteStyle,
  });

  final String initialText;
  final String quoteText;
  final TextStyle? style;
  final TextStyle? quoteStyle;

  @override
  State<TypingQuoteText> createState() => _TypingQuoteTextState();
}

class _TypingQuoteTextState extends State<TypingQuoteText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _loopTimer;
  bool _showQuote = false;
  int _cycleId = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _startCycle();
  }

  void _startCycle() {
    _controller.forward(from: 0.0);
    _loopTimer?.cancel();
    _loopTimer = Timer.periodic(const Duration(milliseconds: 3400), (_) {
      if (!mounted) return;
      setState(() {
        _showQuote = !_showQuote;
        _cycleId++;
      });
      _controller.forward(from: 0.0);
    });
  }

  @override
  void dispose() {
    _loopTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeText = _showQuote ? widget.quoteText : widget.initialText;
    final activeStyle = _showQuote
        ? (widget.quoteStyle ?? widget.style)
        : widget.style;
    final chars = activeText.split('');
    final total = chars.length.clamp(1, 200);

    return ClipRect(
      child: Wrap(
        key: ValueKey(_cycleId),
        children: List.generate(chars.length, (i) {
          final start = (i / total) * 0.55;
          final end = (start + 0.45).clamp(0.0, 1.0);
          final anim = CurvedAnimation(
            parent: _controller,
            curve: Interval(start, end, curve: Curves.easeOutCubic),
          );

          return AnimatedBuilder(
            animation: anim,
            builder: (_, child) {
              final v = anim.value.clamp(0.0, 1.0);
              final blurX = (1.0 - v) * 2.5;
              final blurY = (1.0 - v) * 8.0;
              return Transform.translate(
                offset: Offset(0, (1.0 - v) * 20.0),
                child: Opacity(
                  opacity: v,
                  child: blurY > 0.05
                      ? ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: blurX,
                            sigmaY: blurY,
                          ),
                          child: child,
                        )
                      : child,
                ),
              );
            },
            child: Text(chars[i], style: activeStyle),
          );
        }),
      ),
    );
  }
}
