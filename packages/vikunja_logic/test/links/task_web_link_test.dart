import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  String? inTitle(String title) => TaskWebLink.of(title: title)?.uri.toString();

  group('in a title', () {
    const page = 'https://site.example/page';
    for (final (title, link) in [
      (page, page),
      ('Look at $page on Friday', page),
      ('$page.', page),
      ('$page…', page),
      ('See it ($page)!', page),
      (
        'https://site.example/Mars_(planet)',
        'https://site.example/Mars_(planet)',
      ),
      (
        '(https://site.example/Mars_(planet))',
        'https://site.example/Mars_(planet)',
      ),
      ('[the page]($page)', page),
      ('[$page]($page)', page),
      ('<$page>', page),
      ('HTTPS://site.example/page', page),
      ('http://site.example/?q=1&r=2#top', 'http://site.example/?q=1&r=2#top'),
      ('$page https://other.example', page),
      ('$page,https://other.example', page),
      ('https://site.example/a,b', 'https://site.example/a,b'),
      ('„$page“, lesen', page),
      ('“$page”', page),
      ('»$page«', page),
      ("'$page'", page),
      ('**$page**', page),
      ('*Read $page*', page),
      ('~~$page~~', page),
      ('`$page`', page),
      ('__${page}__.', page),
      ('_https://site.example/v/ab__', 'https://site.example/v/ab_'),
      ('https://site.example/v/ab_', 'https://site.example/v/ab_'),
      ('https:// is missing, $page', page),
    ]) {
      test(title, () => expect(inTitle(title), link));
    }

    for (final title in [
      '',
      'Water the plants',
      'site.example',
      'ftp://site.example',
      'mailto:ada@site.example',
      'https://',
      'https://)',
    ]) {
      test('none in "$title"', () => expect(inTitle(title), isNull));
    }
  });

  group('the site', () {
    for (final (address, site) in [
      ('https://www.site.example/page', 'site.example'),
      ('https://docs.site.example', 'docs.site.example'),
      ('http://localhost:3456/tasks', 'localhost:3456'),
      ('https://site.example:443/', 'site.example'),
      ('https://bank.example@trap.example/', 'trap.example'),
      // A browser opens what stands before the backslash.
      (r'https://trap.example\@bank.example/', 'trap.example'),
      ('https://müller.example/', 'müller.example'),
    ]) {
      test(address, () {
        expect(TaskWebLink.of(title: address)?.site, site);
      });
    }
  });

  group('in a description', () {
    String? inDescription(String html) =>
        TaskWebLink.of(title: 'Tickets', description: html)?.uri.toString();

    test('the first one that opens in a browser', () {
      expect(
        inDescription(
          '<p><a href="mailto:ada@site.example">Ask</a> or '
          '<a target="_blank" '
          'href="https://site.example/?a=1&amp;b=2">book</a>, '
          '<a href="https://other.example">more</a></p>',
        ),
        'https://site.example/?a=1&b=2',
      );
    });

    test('only behind one in the title', () {
      expect(
        TaskWebLink.of(
          title: 'https://title.example',
          description: '<a href="https://description.example">x</a>',
        )?.site,
        'title.example',
      );
    });

    test('none in text, images or other schemes', () {
      for (final html in [
        '',
        '<p>https://site.example</p>',
        '<img src="https://site.example/a.png">',
        '<a href="javascript:open(\'https://site.example\')">x</a>',
        '<a href="/tasks/1">x</a>',
        r'<a href="https://trap.example\@bank.example">x</a>',
        '<a>x</a>',
      ]) {
        expect(inDescription(html), isNull, reason: html);
      }
    });

    test('a long text of unclosed tags takes no time', () {
      final watch = Stopwatch()..start();
      expect(inDescription('<a ' * 200000), isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });
}
