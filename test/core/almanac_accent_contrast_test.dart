import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/theme/almanac_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dark presets put light text on fill', () {
    for (final preset in AlmanacBrand.accentPresets) {
      expect(
        AlmanacBrand.onFill(preset),
        const Color(0xFFFFFFFF),
        reason: 'preset ${preset.toARGB32().toRadixString(16)}',
      );
    }
  });

  test('light custom accent puts dark text on fill', () {
    expect(
      AlmanacBrand.onFill(AlmanacBrand.accentStart),
      isNot(const Color(0xFFFFFFFF)),
    );
    expect(
      AlmanacBrand.onFill(AlmanacBrand.accentStart),
      const Color(0xDE000000),
    );
  });

  test('theme onPrimary follows onFill; snackbar container stays accent', () {
    final lightAccent = buildAlmanacTheme(
      seedColor: Colors.blue,
      brightness: Brightness.light,
      accentColor: AlmanacBrand.accentStart,
    );
    expect(
      lightAccent.colorScheme.onPrimary,
      AlmanacBrand.onFill(AlmanacBrand.accentStart),
    );
    expect(lightAccent.colorScheme.onPrimary, isNot(Colors.white));
    expect(
      lightAccent.colorScheme.onPrimaryContainer,
      AlmanacBrand.accentStart,
    );

    final preset = buildAlmanacTheme(
      seedColor: Colors.blue,
      brightness: Brightness.dark,
      accentColor: AlmanacBrand.accentEnd,
    );
    expect(preset.colorScheme.onPrimary, Colors.white);
    expect(preset.colorScheme.onSecondaryContainer, Colors.white);
    expect(preset.colorScheme.onPrimaryContainer, AlmanacBrand.accentEnd);
  });
}
