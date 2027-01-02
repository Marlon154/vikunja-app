import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/common/presentation/external_link.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_meta.dart';

/// The link [task] is about, which its row, card and page open.
TaskWebLink? taskWebLinkOf(Task task) =>
    TaskWebLink.of(title: task.title, description: task.description);

/// How a screen reader opens it from a row or a card, whose parts it doesn't
/// reach.
(String, VoidCallback) openTaskLinkAction(
  BuildContext context,
  WidgetRef ref,
  TaskWebLink link,
) => (
  context.l10n.forkOpenSite(link.site),
  () => unawaited(openExternalOrSay(context, ref, link.uri)),
);

/// Opens [link] with one tap. It names the site, as the link's own text may
/// say anything.
class TaskLinkButton extends ConsumerWidget {
  const new({required this.link, this.onOpen, super.key});

  final TaskWebLink link;

  /// In place of the browser.
  final VoidCallback? onOpen;

  /// The end of a host says whose it is, so a long one loses its start.
  static String shortened(String site) =>
      site.length <= 32 ? site : '…${site.substring(site.length - 31)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (label, open) = openTaskLinkAction(context, ref, link);
    final onTap = onOpen ?? open;
    return Semantics(
      container: true,
      link: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        // Taller than it looks, so that a finger finds it in a row that is
        // itself tapped.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.open_in_new,
                    size: metaIconSize(context),
                    color: colors.primary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      shortened(link.site),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
