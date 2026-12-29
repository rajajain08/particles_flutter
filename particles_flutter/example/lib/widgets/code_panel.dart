import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

/// Dart source in a dark well, lightly highlighted, with a copy button.
///
/// With [expand] the code fills the height it is given and scrolls inside
/// it; otherwise the panel is as tall as the code.
class CodePanel extends StatefulWidget {
  const CodePanel({
    super.key,
    required this.code,
    this.title = 'Dart',
    this.expand = false,
    this.dense = false,
  });

  final String code;
  final String title;
  final bool expand;

  /// Slightly smaller type, for narrow panels.
  final bool dense;

  @override
  State<CodePanel> createState() => _CodePanelState();
}

class _CodePanelState extends State<CodePanel> {
  bool _copied = false;
  Timer? _revert;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    _revert?.cancel();
    setState(() => _copied = true);
    _revert = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void didUpdateWidget(CodePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code && _copied) {
      _revert?.cancel();
      _copied = false;
    }
  }

  @override
  void dispose() {
    _revert?.cancel();
    super.dispose();
  }

  static const _headerHeight = 38.0;

  @override
  Widget build(BuildContext context) {
    final code = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(children: highlightDart(widget.code)),
          style: Pg.mono(size: widget.dense ? 11.5 : 12, height: 1.6),
          softWrap: false,
        ),
      ),
    );
    final header = SizedBox(
      height: _headerHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: Pg.overline(),
              ),
            ),
            _CopyButton(copied: _copied, onPressed: _copy),
          ],
        ),
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Pg.well,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Pg.border),
      ),
      child: widget.expand
          // Layered, not stacked in a column: squeezed into very little
          // height, the code is cut short instead of overflowing.
          ? Stack(
              children: [
                Positioned.fill(top: _headerHeight, child: code),
                Positioned(top: 0, left: 0, right: 0, child: header),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, Flexible(child: code)],
            ),
    );
  }
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.copied, required this.onPressed});

  final bool copied;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = copied ? Pg.codeString : Pg.textMuted;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                copied ? Icons.check_rounded : Icons.content_copy_rounded,
                size: 13,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                copied ? 'Copied' : 'Copy',
                style: Pg.ui(size: 12, weight: FontWeight.w500, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _token = RegExp(
  r"(?<comment>//[^\n]*)"
  r"|(?<string>'(?:\\.|[^'\\])*')"
  r"|(?<number>\b0x[0-9A-Fa-f]+\b|\b\d+(?:\.\d+)?\b)"
  r"|(?<keyword>\b(?:const|final|var|void|return|await|async|true|false|null|"
  r"class|extends|import|if|else|for|in|this|super|late|override)\b)"
  r"|(?<type>\b[A-Z][A-Za-z0-9_]*\b)",
);

/// Splits Dart [source] into colored spans. Just enough of a tokenizer for
/// the snippets shown in the playground.
List<TextSpan> highlightDart(String source) {
  final spans = <TextSpan>[];
  var cursor = 0;
  for (final match in _token.allMatches(source)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: source.substring(cursor, match.start)));
    }
    final Color color;
    if (match.namedGroup('comment') != null) {
      color = Pg.codeComment;
    } else if (match.namedGroup('string') != null) {
      color = Pg.codeString;
    } else if (match.namedGroup('number') != null) {
      color = Pg.codeNumber;
    } else if (match.namedGroup('keyword') != null) {
      color = Pg.codeKeyword;
    } else {
      color = Pg.codeType;
    }
    spans.add(TextSpan(text: match[0], style: TextStyle(color: color)));
    cursor = match.end;
  }
  if (cursor < source.length) {
    spans.add(TextSpan(text: source.substring(cursor)));
  }
  return spans;
}
