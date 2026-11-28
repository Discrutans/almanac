/// Разбор http(s), www, almanac:// и email в тексте заметок и приглашений.

sealed class AlmanacTextPart {
  const AlmanacTextPart(this.text);
  final String text;
}

class AlmanacPlainPart extends AlmanacTextPart {
  const AlmanacPlainPart(super.text);
}

class AlmanacLinkPart extends AlmanacTextPart {
  const AlmanacLinkPart(super.text, this.uri);
  final Uri uri;
}

final _linkPattern = RegExp(
  r'''(https?://[^\s<>"'«»]+)|(www\.[^\s<>"'«»]+)|(almanac://[^\s<>"'«»]+)|(\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b)''',
  caseSensitive: false,
);

const _trailingPunctuation = r''',.;:!?)]}'"»”’''';

/// Куски текста по порядку: обычный и ссылки.
List<AlmanacTextPart> splitAlmanacLinks(String text) {
  if (text.isEmpty) return const [];
  final parts = <AlmanacTextPart>[];
  var index = 0;
  for (final match in _linkPattern.allMatches(text)) {
    final raw = match.group(0);
    if (raw == null) continue;
    final trimmed = stripAlmanacLinkPunctuation(raw);
    final uri = almanacLinkUri(trimmed);
    if (uri == null) continue;
    if (match.start > index) {
      parts.add(AlmanacPlainPart(text.substring(index, match.start)));
    }
    parts.add(AlmanacLinkPart(trimmed, uri));
    index = match.start + trimmed.length;
  }
  if (index < text.length) {
    parts.add(AlmanacPlainPart(text.substring(index)));
  }
  return parts;
}

String stripAlmanacLinkPunctuation(String raw) {
  var value = raw;
  while (value.isNotEmpty) {
    final last = value[value.length - 1];
    if (!_trailingPunctuation.contains(last)) break;
    if (last == ')' && _countChar(value, '(') >= _countChar(value, ')')) {
      break;
    }
    if (last == ']' && _countChar(value, '[') >= _countChar(value, ']')) {
      break;
    }
    value = value.substring(0, value.length - 1);
  }
  return value;
}

Uri? almanacLinkUri(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;
  final lower = value.toLowerCase();
  if (lower.startsWith('www.')) {
    value = 'https://$value';
  } else if (_looksLikeEmail(value)) {
    value = 'mailto:$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasScheme) return null;
  switch (uri.scheme.toLowerCase()) {
    case 'https':
    case 'http':
      return uri.host.isEmpty ? null : uri;
    case 'mailto':
      return uri.path.isEmpty ? null : uri;
    case 'almanac':
      return uri.host.isEmpty && uri.path.isEmpty ? null : uri;
    default:
      return null;
  }
}

bool _looksLikeEmail(String value) {
  return !value.contains('://') &&
      RegExp(r'^[^:/@]+@[^:/@]+\.[^:/@]+$').hasMatch(value);
}

int _countChar(String value, String char) {
  var count = 0;
  for (var i = 0; i < value.length; i++) {
    if (value[i] == char) count++;
  }
  return count;
}
