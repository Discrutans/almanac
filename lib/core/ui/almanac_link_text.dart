import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../network/almanac_open_url.dart';
import '../text/almanac_linkify.dart';
import 'almanac_feedback.dart';

/// Выделяемый текст, в котором http(s), www, email и `almanac://` открываются тапом.
class AlmanacLinkText extends StatefulWidget {
  const AlmanacLinkText(this.text, {super.key, this.style, this.onOpen});

  final String text;
  final TextStyle? style;
  final Future<void> Function(Uri uri)? onOpen;

  @override
  State<AlmanacLinkText> createState() => _AlmanacLinkTextState();
}

class _AlmanacLinkTextState extends State<AlmanacLinkText> {
  final List<TapGestureRecognizer> _recognizers = [];
  late TextSpan _span;
  var _hasLink = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebuildSpan();
  }

  @override
  void didUpdateWidget(covariant AlmanacLinkText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _rebuildSpan();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _rebuildSpan() {
    _disposeRecognizers();
    final base = widget.style ?? DefaultTextStyle.of(context).style;
    final scheme = Theme.of(context).colorScheme;
    final linkStyle = base.copyWith(
      color: scheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary,
      fontWeight: FontWeight.w600,
    );
    final parts = splitAlmanacLinks(widget.text);
    _hasLink = parts.any((part) => part is AlmanacLinkPart);
    _span = TextSpan(
      style: base,
      children: [
        for (final part in parts)
          if (part is AlmanacLinkPart)
            TextSpan(
              text: part.text,
              style: linkStyle,
              recognizer: _recognizerFor(part.uri),
              mouseCursor: SystemMouseCursors.click,
            )
          else
            TextSpan(text: part.text),
      ],
    );
  }

  TapGestureRecognizer _recognizerFor(Uri uri) {
    final recognizer = TapGestureRecognizer()
      ..onTap = () => unawaited(_open(uri));
    _recognizers.add(recognizer);
    return recognizer;
  }

  Future<void> _open(Uri uri) async {
    if (widget.onOpen != null) {
      await widget.onOpen!(uri);
      return;
    }
    final opened = await AlmanacOpenUrl.open(uri);
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!mounted) return;
    AlmanacFeedback.showInfo(context, AppLocalizations.of(context).linkCopied);
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasLink) {
      return SelectableText(widget.text, style: widget.style);
    }
    return SelectableText.rich(_span);
  }
}
