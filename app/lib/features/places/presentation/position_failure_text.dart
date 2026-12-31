import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';

String positionFailureText(AppLocalizations l10n, PositionProblem problem) =>
    switch (problem) {
      PositionProblem.denied => l10n.forkPositionDenied,
      PositionProblem.blocked => l10n.forkPositionBlocked,
      PositionProblem.off => l10n.forkPositionOff,
      PositionProblem.unavailable => l10n.forkPositionUnavailable,
    };
