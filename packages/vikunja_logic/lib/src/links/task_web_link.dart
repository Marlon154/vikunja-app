import 'package:html/parser.dart' as html_parser;
import 'package:meta/meta.dart';
import 'package:vikunja_logic/src/links/url_text.dart';

/// The link a task is about, for the button that opens it.
@immutable
final class TaskWebLink {
  const new _(this.uri, this.site);

  /// The first web link of [title], else the first one of [description],
  /// the HTML the server stores; null without any.
  static TaskWebLink? of({required String title, String description = ''}) =>
      _inText(title) ?? _inHtml(description);

  final Uri uri;

  /// Whose site it opens: the host without a leading "www.", with the port
  /// if it names one. Never what stands before an @ in the address.
  final String site;

  @override
  bool operator ==(Object other) => other is TaskWebLink && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  @override
  String toString() => 'TaskWebLink($uri)';
}

final _start = RegExp('https?://', caseSensitive: false);

/// Nothing of these belongs to a link in running text: spaces, controls,
/// quotes of any kind, square and angle brackets, and the backslash, which
/// a browser reads as a slash, so that the site would not be the one shown.
final _end = RegExp(r'''[\s\x00-\x20\x7F"`\\<>\[\]“”„‟«»‹›‘’‚‛]''');
final _closing = RegExp(r"[.,;:!?…'*~]$");

TaskWebLink? _inText(String text) {
  for (final start in _start.allMatches(text)) {
    final link = _linkOf(_address(text, start.start, start.end));
    if (link != null) return link;
  }
  return null;
}

/// The address that begins at [from], whose host would begin at [host].
String _address(String text, int from, int host) {
  var end = text.length;
  var open = 0;
  for (var i = host; i < text.length; i++) {
    final char = text[i];
    if (char == '(') open++;
    // A parenthesis that was opened before the link closes after it.
    final closes = char == ')' && --open < 0;
    // "a,https://b" are two links.
    final next = char == ',' && _start.matchAsPrefix(text, i + 1) != null;
    if (closes || next || _end.hasMatch(char)) {
      end = i;
      break;
    }
  }
  var underscores = 0;
  while (from - underscores > 0 && text[from - underscores - 1] == '_') {
    underscores++;
  }
  var address = text.substring(from, end);
  // The marks that end the sentence or the emphasis around the link. An
  // underscore only where one opened it: the address may end in its own.
  while (true) {
    if (_closing.hasMatch(address)) {
      address = address.substring(0, address.length - 1);
    } else if (underscores > 0 && address.endsWith('_')) {
      address = address.substring(0, address.length - 1);
      underscores--;
    } else {
      return address;
    }
  }
}

/// No `<` inside, so a description full of unclosed tags costs no more than
/// its length.
final _anchor = RegExp(r'<a\s[^<>]*>', caseSensitive: false);

TaskWebLink? _inHtml(String html) {
  for (final tag in _anchor.allMatches(html)) {
    final href = html_parser
        .parseFragment(tag[0])
        .querySelector('a')
        ?.attributes['href'];
    if (href == null) continue;
    final address = cleanUrlText(href);
    if (_start.matchAsPrefix(address) == null || address.contains(r'\')) {
      continue;
    }
    if (_linkOf(address) case final link?) return link;
  }
  return null;
}

TaskWebLink? _linkOf(String address) {
  final uri = Uri.tryParse(address);
  if (uri == null || uri.host.isEmpty) return null;
  final host = _readable(uri.host);
  final site = host.startsWith('www.') ? host.substring(4) : host;
  return TaskWebLink._(uri, uri.hasPort ? '$site:${uri.port}' : site);
}

final _letters = RegExp(r'^[\p{L}\p{M}\p{N}.-]+$', unicode: true);

/// `müller.example`, which [Uri] holds in escapes; anything but letters and
/// digits stays escaped.
String _readable(String host) {
  if (!host.contains('%')) return host;
  try {
    final decoded = Uri.decodeComponent(host);
    return _letters.hasMatch(decoded) ? decoded : host;
  } on FormatException {
    return host;
  }
}
