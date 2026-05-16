import 'package:flutter/material.dart';

import '../../models/app_map.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class AppMapScreen extends StatefulWidget {
  const AppMapScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<AppMapScreen> createState() => _AppMapScreenState();
}

class _AppMapScreenState extends State<AppMapScreen> {
  final Set<String> _expanded = {};
  AppMapItem? _selected;

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.appMap;
    final strings = widget.controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.appMap,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            OutlinedButton.icon(
              onPressed: report == null
                  ? null
                  : () => setState(() {
                      _expanded
                        ..clear()
                        ..addAll(
                          report.items
                              .where((item) => item.isFolder)
                              .map((item) => item.path),
                        );
                    }),
              icon: const Icon(Icons.unfold_more),
              label: Text(strings.openAll),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: report == null
                  ? null
                  : () => setState(() {
                      _expanded.clear();
                    }),
              icon: const Icon(Icons.unfold_less),
              label: Text(strings.closeAll),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.generateAppMap,
              icon: const Icon(Icons.refresh),
              label: Text(strings.generate),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.controller.project == null)
          StatusBanner(message: strings.openRepositoryBeforeAppMap)
        else if (report == null)
          StatusBanner(message: strings.noAppMapGenerated)
        else
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _TreeView(
                      controller: widget.controller,
                      items: report.items,
                      expanded: _expanded,
                      selected: _selected,
                      onToggle: (path) {
                        setState(() {
                          if (!_expanded.remove(path)) {
                            _expanded.add(path);
                          }
                        });
                      },
                      onSelect: (item) => setState(() => _selected = item),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _DetailsPanel(
                    controller: widget.controller,
                    item: _selected,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TreeView extends StatelessWidget {
  const _TreeView({
    required this.controller,
    required this.items,
    required this.expanded,
    required this.selected,
    required this.onToggle,
    required this.onSelect,
  });

  final AppController controller;
  final List<AppMapItem> items;
  final Set<String> expanded;
  final AppMapItem? selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<AppMapItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final children = <String, List<AppMapItem>>{};
    for (final item in items) {
      children.putIfAbsent(_parentOf(item.path), () => []).add(item);
    }
    for (final childList in children.values) {
      childList.sort((a, b) {
        if (a.isFolder != b.isFolder) {
          return a.isFolder ? -1 : 1;
        }
        return _basename(a.path).compareTo(_basename(b.path));
      });
    }
    final rows = <Widget>[];
    void append(String parent, int depth) {
      for (final item in children[parent] ?? const <AppMapItem>[]) {
        rows.add(
          _TreeRow(
            controller: controller,
            item: item,
            depth: depth,
            expanded: expanded.contains(item.path),
            selected: selected?.path == item.path,
            onToggle: onToggle,
            onSelect: onSelect,
          ),
        );
        if (item.isFolder && expanded.contains(item.path)) {
          append(item.path, depth + 1);
        }
      }
    }

    append('', 0);
    return ListView(children: rows);
  }

  String _parentOf(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '' : path.substring(0, index);
  }

  String _basename(String path) => path.split('/').last;
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.controller,
    required this.item,
    required this.depth,
    required this.expanded,
    required this.selected,
    required this.onToggle,
    required this.onSelect,
  });

  final AppController controller;
  final AppMapItem item;
  final int depth;
  final bool expanded;
  final bool selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<AppMapItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => onSelect(item),
      child: Container(
        height: 34,
        padding: EdgeInsets.only(left: 8 + depth * 18, right: 8),
        color: selected ? scheme.primary.withValues(alpha: 0.10) : null,
        child: Row(
          children: [
            if (item.isFolder)
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 26,
                  height: 26,
                ),
                onPressed: () => onToggle(item.path),
                icon: Icon(expanded ? Icons.expand_more : Icons.chevron_right),
              )
            else
              const SizedBox(width: 26),
            Icon(
              item.isFolder
                  ? Icons.folder_outlined
                  : Icons.insert_drive_file_outlined,
              size: 17,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.path.split('/').last,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              controller.strings.appMapItemTypeLabel(item.type),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsPanel extends StatelessWidget {
  const _DetailsPanel({required this.controller, required this.item});

  final AppController controller;
  final AppMapItem? item;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    final strings = controller.strings;
    if (item == null) {
      return StatusBanner(message: strings.selectFilesystemItem);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(item.path, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Chip(label: Text(strings.appMapItemTypeLabel(item.type))),
            const SizedBox(height: 14),
            Text(
              strings.briefSummary,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(item.briefSummary),
            const SizedBox(height: 14),
            Text(
              strings.broadSummary,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(item.broadSummary),
            if (item.uncertaintyNotes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                strings.uncertaintyNotes,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              ...item.uncertaintyNotes.map(
                (note) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.help_outline, size: 18),
                  title: Text(note),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed:
                  item.isFolder || controller.isBusy || !controller.canRunBob
                  ? null
                  : () => controller.enrichAppMapItem(item),
              icon: const Icon(Icons.auto_awesome),
              label: Text(strings.enrichSelected),
            ),
          ],
        ),
      ),
    );
  }
}
