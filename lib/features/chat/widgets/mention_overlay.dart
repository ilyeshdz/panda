import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/context/attachment.dart';
import '../../../core/context/built_in_actions.dart';

enum MentionItemKind { action, attachment, pickFile, pickFolder }

class MentionItem {
  const MentionItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.action,
    this.attachment,
  });

  final String id;
  final MentionItemKind kind;
  final String title;
  final String subtitle;
  final IconData icon;
  final BuiltInAction? action;
  final ChatAttachment? attachment;
}

/// Builds the filtered list of `@` mention items for [query].
List<MentionItem> buildMentionItems({
  required String query,
  required List<ChatAttachment> knownAttachments,
}) {
  final normalized = query.trim().toLowerCase();
  final items = <MentionItem>[];

  for (final action in kBuiltInActions) {
    final matches =
        normalized.isEmpty ||
        action.handle.toLowerCase().contains(normalized) ||
        action.title.toLowerCase().contains(normalized);
    if (matches) {
      items.add(
        MentionItem(
          id: 'action:${action.id}',
          kind: MentionItemKind.action,
          title: '@${action.handle}',
          subtitle: action.title,
          icon: LucideIcons.sparkles,
          action: action,
        ),
      );
    }
  }

  for (final attachment in knownAttachments) {
    if (attachment.type == AttachmentType.action) continue;
    final matches =
        normalized.isEmpty ||
        attachment.label.toLowerCase().contains(normalized);
    if (matches) {
      items.add(
        MentionItem(
          id: 'att:${attachment.id}',
          kind: MentionItemKind.attachment,
          title: attachment.label,
          subtitle: attachment.type == AttachmentType.folder
              ? 'Attached folder'
              : 'Attached file',
          icon: attachment.type == AttachmentType.folder
              ? LucideIcons.folder
              : LucideIcons.fileText,
          attachment: attachment,
        ),
      );
    }
  }

  if (normalized.isEmpty || 'file'.contains(normalized) || 'attach'.contains(normalized)) {
    items.add(
      const MentionItem(
        id: 'pick:file',
        kind: MentionItemKind.pickFile,
        title: 'Attach file…',
        subtitle: 'Reference a document or code file from your device',
        icon: LucideIcons.paperclip,
      ),
    );
  }

  if (normalized.isEmpty || 'folder'.contains(normalized) || 'attach'.contains(normalized)) {
    items.add(
      const MentionItem(
        id: 'pick:folder',
        kind: MentionItemKind.pickFolder,
        title: 'Attach folder…',
        subtitle: 'Reference a folder from your device',
        icon: LucideIcons.folderPlus,
      ),
    );
  }

  return items;
}

/// Floating `@` mention popup anchored directly above the composer.
class MentionOverlay extends StatelessWidget {
  const MentionOverlay({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<MentionItem> items;
  final int selectedIndex;
  final ValueChanged<MentionItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('mention_overlay'),
      constraints: const BoxConstraints(maxHeight: 260),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.all(6),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final isSelected = index == selectedIndex;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(item),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Container(
                  key: Key('mention_item_${item.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? theme.colorScheme.accent : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.icon,
                        size: 16,
                        color: theme.colorScheme.mutedForeground,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: theme.textTheme.small.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              item.subtitle,
                              style: theme.textTheme.muted.copyWith(
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
