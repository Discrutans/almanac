/// Spark исчерпан: локальный календарь не трогаем, в облако не пишем.
class SpaceQuotaExceeded implements Exception {
  const SpaceQuotaExceeded([this.message = 'cloud full']);

  final String message;

  @override
  String toString() => message;
}

bool isSpaceQuotaError(Object error) {
  if (error is SpaceQuotaExceeded) return true;
  final text = error.toString().toLowerCase();
  return text.contains('resource-exhausted') ||
      text.contains('quota') ||
      text.contains('cloud full');
}
