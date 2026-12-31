import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

part 'map_opener.g.dart';

/// Shows a point in the map app of the device. Its own way out of the app,
/// as `ExternalLinkOpener` refuses `geo:` in what a server sent.
class MapOpener {
  const new();

  /// With a pin called [name]. False when no app could show it.
  Future<bool> open(Coordinates point, {String name = ''}) async {
    // iOS has no app for `geo:`; its own maps take their web address.
    final uri = defaultTargetPlatform == TargetPlatform.iOS
        ? Uri.https('maps.apple.com', '/', {
            'll': '${point.latitude},${point.longitude}',
            if (name.trim().isNotEmpty) 'q': name.trim(),
          })
        : geoUri(point, name: name);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
MapOpener mapOpener(Ref ref) => const MapOpener();
