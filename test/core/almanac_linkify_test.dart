import 'package:almanac/core/text/almanac_linkify.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_link_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('splitAlmanacLinks', () {
    test('leaves plain text alone', () {
      final parts = splitAlmanacLinks('Обсудить смету');
      expect(parts, hasLength(1));
      expect(parts.single, isA<AlmanacPlainPart>());
      expect(parts.single.text, 'Обсудить смету');
    });

    test('splits https and keeps surrounding words', () {
      final parts = splitAlmanacLinks(
        'Созвон https://meet.example.com/abc в 10',
      );
      expect(parts, hasLength(3));
      expect(parts[0].text, 'Созвон ');
      expect(parts[1], isA<AlmanacLinkPart>());
      expect(
        (parts[1] as AlmanacLinkPart).uri.toString(),
        'https://meet.example.com/abc',
      );
      expect(parts[2].text, ' в 10');
    });

    test('strips a trailing period from a url', () {
      final parts = splitAlmanacLinks('Смотри https://example.com.');
      expect(parts.last.text, '.');
      expect(
        (parts[1] as AlmanacLinkPart).uri.toString(),
        'https://example.com',
      );
    });

    test('keeps balanced parentheses in a wikipedia path', () {
      const url = 'https://en.wikipedia.org/wiki/Foo_(bar)';
      final parts = splitAlmanacLinks(url);
      expect(parts, hasLength(1));
      expect((parts.single as AlmanacLinkPart).text, url);
    });

    test('does not swallow a closing paren around a url', () {
      final parts = splitAlmanacLinks('(см. https://example.com)');
      expect(
        (parts[1] as AlmanacLinkPart).uri.toString(),
        'https://example.com',
      );
      expect(parts.last.text, ')');
    });

    test('upgrades www to https', () {
      final parts = splitAlmanacLinks('www.example.com/x');
      expect(
        (parts.single as AlmanacLinkPart).uri.toString(),
        'https://www.example.com/x',
      );
    });

    test('turns an email into mailto', () {
      final parts = splitAlmanacLinks('писать name@example.com');
      expect(
        (parts[1] as AlmanacLinkPart).uri.toString(),
        'mailto:name@example.com',
      );
    });

    test('keeps almanac invite links', () {
      const link = 'almanac://space?code=abc123&kind=collaborative';
      final parts = splitAlmanacLinks(link);
      expect(parts, hasLength(1));
      expect((parts.single as AlmanacLinkPart).uri.toString(), link);
    });

    test('rejects javascript urls', () {
      final parts = splitAlmanacLinks('javascript:alert(1)');
      expect(parts.single, isA<AlmanacPlainPart>());
    });
  });

  testWidgets('tap on a url calls onOpen', (tester) async {
    Uri? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAlmanacTheme(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        home: Scaffold(
          body: AlmanacLinkText(
            'Созвон https://meet.example.com/abc',
            onOpen: (uri) async => opened = uri,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('meet.example.com'));
    await tester.pumpAndSettle();

    expect(opened, Uri.parse('https://meet.example.com/abc'));
  });
}
