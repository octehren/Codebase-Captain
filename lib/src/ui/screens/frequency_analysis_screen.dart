import 'package:flutter/material.dart';

import '../../models/frequency_analysis.dart';
import '../../models/app_strings.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

enum _FrequencySort { total, direct, indirect, identifier }

enum _ClassificationFilter { all, internal, thirdParty }

enum _ReferenceKind { direct, indirect }

class FrequencyAnalysisScreen extends StatefulWidget {
  const FrequencyAnalysisScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<FrequencyAnalysisScreen> createState() =>
      _FrequencyAnalysisScreenState();
}

class _FrequencyAnalysisScreenState extends State<FrequencyAnalysisScreen> {
  static const int _pageSize = 50;

  final TextEditingController _filterController = TextEditingController();
  int _page = 0;
  bool _excludeThirdParty = false;
  _FrequencySort _sort = _FrequencySort.total;
  _ClassificationFilter _classificationFilter = _ClassificationFilter.all;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.frequencyAnalysis;
    final strings = widget.controller.strings;
    final allEntries = report?.entries ?? const <FrequencyEntry>[];
    final entries = _filteredAndSorted(allEntries);
    final pageCount = entries.isEmpty
        ? 1
        : ((entries.length - 1) ~/ _pageSize) + 1;
    _page = _page.clamp(0, pageCount - 1);
    final pageEntries = entries
        .skip(_page * _pageSize)
        .take(_pageSize)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.frequencyAnalysis,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.generateFrequencyAnalysis,
              icon: const Icon(Icons.refresh),
              label: Text(strings.generate),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.controller.project == null)
          StatusBanner(message: strings.openRepositoryBeforeFrequency)
        else if (report == null)
          StatusBanner(message: strings.noFrequencyAnalysis)
        else ...[
          StatusBanner(
            icon: Icons.info_outline,
            message: strings.frequencyAnalysisHelp,
          ),
          const SizedBox(height: 12),
          _Controls(
            strings: strings,
            filterController: _filterController,
            classificationFilter: _classificationFilter,
            sort: _sort,
            excludeThirdParty: _excludeThirdParty,
            onFilterChanged: (_) => _resetPage(),
            onClassificationChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _classificationFilter = value;
                _page = 0;
              });
            },
            onSortChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _sort = value;
                _page = 0;
              });
            },
            onExcludeThirdPartyChanged: (value) {
              setState(() {
                _excludeThirdParty = value;
                _page = 0;
              });
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(strings.entriesOfTotal(entries.length, allEntries.length)),
              const Spacer(),
              IconButton(
                tooltip: strings.previousPage,
                onPressed: _page == 0 ? null : () => setState(() => _page -= 1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(strings.pageOf(_page + 1, pageCount)),
              IconButton(
                tooltip: strings.nextPage,
                onPressed: _page >= pageCount - 1
                    ? null
                    : () => setState(() => _page += 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: pageEntries.isEmpty
                ? Center(child: Text(strings.noEntriesMatch))
                : ListView.separated(
                    itemCount: pageEntries.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final entry = pageEntries[index];
                      return _EntryRow(
                        strings: strings,
                        entry: entry,
                        onShowReferences: (kind) =>
                            _showReferences(context, entry, kind),
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }

  void _resetPage() {
    setState(() => _page = 0);
  }

  List<FrequencyEntry> _filteredAndSorted(List<FrequencyEntry> entries) {
    final query = _filterController.text.trim().toLowerCase();
    final filtered = entries
        .where((entry) {
          if (_excludeThirdParty &&
              entry.classification == DependencyClassification.thirdParty) {
            return false;
          }
          if (_classificationFilter == _ClassificationFilter.internal &&
              entry.classification != DependencyClassification.internal) {
            return false;
          }
          if (_classificationFilter == _ClassificationFilter.thirdParty &&
              entry.classification != DependencyClassification.thirdParty) {
            return false;
          }
          if (query.isNotEmpty &&
              !entry.identifier.toLowerCase().contains(query)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    final sorted = [...filtered];
    sorted.sort((a, b) {
      final primary = switch (_sort) {
        _FrequencySort.total => b.totalReuseCount.compareTo(a.totalReuseCount),
        _FrequencySort.direct => b.directReuseCount.compareTo(
          a.directReuseCount,
        ),
        _FrequencySort.indirect => b.indirectReuseCount.compareTo(
          a.indirectReuseCount,
        ),
        _FrequencySort.identifier => a.identifier.compareTo(b.identifier),
      };
      if (primary != 0) {
        return primary;
      }
      return a.identifier.compareTo(b.identifier);
    });
    return sorted;
  }

  Future<void> _showReferences(
    BuildContext context,
    FrequencyEntry entry,
    _ReferenceKind kind,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final title = kind == _ReferenceKind.direct
            ? widget.controller.strings.directReferencesTitle
            : widget.controller.strings.indirectReferencesTitle;
        final strings = widget.controller.strings;
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 640,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 460),
              child: ListView(
                shrinkWrap: true,
                children: [
                  SelectableText(
                    entry.identifier,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 14),
                  if (kind == _ReferenceKind.direct)
                    _ReferenceList(
                      paths: entry.directReferencers,
                      emptyMessage: _emptyReferenceMessage(
                        entry.directReuseCount,
                      ),
                    )
                  else ...[
                    Text(
                      strings.directlyReferencingFiles,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    _ReferenceList(
                      paths: entry.directReferencers,
                      emptyMessage: _emptyReferenceMessage(
                        entry.directReuseCount,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      strings.indirectlyReferencingFiles,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    _ReferenceList(
                      paths: entry.indirectReferencers,
                      emptyMessage: _emptyReferenceMessage(
                        entry.indirectReuseCount,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(strings.close),
            ),
          ],
        );
      },
    );
  }

  String _emptyReferenceMessage(int count) {
    if (count > 0) {
      return widget.controller.strings.regenerateFrequencyForReferences;
    }
    return widget.controller.strings.noReferencesFound;
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.strings,
    required this.filterController,
    required this.classificationFilter,
    required this.sort,
    required this.excludeThirdParty,
    required this.onFilterChanged,
    required this.onClassificationChanged,
    required this.onSortChanged,
    required this.onExcludeThirdPartyChanged,
  });

  final AppStrings strings;
  final TextEditingController filterController;
  final _ClassificationFilter classificationFilter;
  final _FrequencySort sort;
  final bool excludeThirdParty;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<_ClassificationFilter?> onClassificationChanged;
  final ValueChanged<_FrequencySort?> onSortChanged;
  final ValueChanged<bool> onExcludeThirdPartyChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 300,
          child: TextField(
            controller: filterController,
            decoration: InputDecoration(
              labelText: strings.filterItems,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: onFilterChanged,
          ),
        ),
        SizedBox(
          width: 210,
          child: DropdownButtonFormField<_ClassificationFilter>(
            initialValue: classificationFilter,
            decoration: InputDecoration(
              labelText: strings.type,
              prefixIcon: const Icon(Icons.category_outlined),
            ),
            items: _ClassificationFilter.values
                .map(
                  (filter) => DropdownMenuItem(
                    value: filter,
                    child: Text(_classificationFilterLabel(filter)),
                  ),
                )
                .toList(growable: false),
            onChanged: onClassificationChanged,
          ),
        ),
        SizedBox(
          width: 230,
          child: DropdownButtonFormField<_FrequencySort>(
            initialValue: sort,
            decoration: InputDecoration(
              labelText: strings.sortBy,
              prefixIcon: const Icon(Icons.sort),
            ),
            items: _FrequencySort.values
                .map(
                  (sort) => DropdownMenuItem(
                    value: sort,
                    child: Text(_frequencySortLabel(sort)),
                  ),
                )
                .toList(growable: false),
            onChanged: onSortChanged,
          ),
        ),
        FilterChip(
          selected: excludeThirdParty,
          avatar: const Icon(Icons.inventory_2_outlined),
          label: Text(strings.excludeThirdParty),
          onSelected: onExcludeThirdPartyChanged,
        ),
      ],
    );
  }

  String _frequencySortLabel(_FrequencySort sort) {
    return switch (sort) {
      _FrequencySort.total => strings.totalReferences,
      _FrequencySort.direct => strings.directReferences,
      _FrequencySort.indirect => strings.indirectReferences,
      _FrequencySort.identifier => strings.identifier,
    };
  }

  String _classificationFilterLabel(_ClassificationFilter filter) {
    return switch (filter) {
      _ClassificationFilter.all => strings.allClassifications,
      _ClassificationFilter.internal => strings.internalOnly,
      _ClassificationFilter.thirdParty => strings.thirdPartyOnly,
    };
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.strings,
    required this.entry,
    required this.onShowReferences,
  });

  final AppStrings strings;
  final FrequencyEntry entry;
  final ValueChanged<_ReferenceKind> onShowReferences;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              entry.classification == DependencyClassification.internal
                  ? Icons.insert_drive_file_outlined
                  : Icons.inventory_2_outlined,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.identifier, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(
                      label: Text(
                        strings.dependencyClassificationLabel(
                          entry.classification,
                        ),
                      ),
                    ),
                    _ReferenceButton(
                      label: strings.direct,
                      count: entry.directReuseCount,
                      icon: Icons.call_made,
                      onPressed: () => onShowReferences(_ReferenceKind.direct),
                    ),
                    _ReferenceButton(
                      label: strings.indirect,
                      count: entry.indirectReuseCount,
                      icon: Icons.device_hub_outlined,
                      onPressed: () =>
                          onShowReferences(_ReferenceKind.indirect),
                    ),
                    Chip(
                      label: Text(strings.totalCount(entry.totalReuseCount)),
                    ),
                    if (entry.suspectedUnusedDeclaredDependency)
                      Chip(label: Text(strings.suspectedUnused)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferenceButton extends StatelessWidget {
  const _ReferenceButton({
    required this.label,
    required this.count,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final int count;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text('$label $count'),
    );
  }
}

class _ReferenceList extends StatelessWidget {
  const _ReferenceList({required this.paths, required this.emptyMessage});

  final List<String> paths;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (paths.isEmpty) {
      return Text(emptyMessage);
    }
    return Column(
      children: [
        for (final path in paths)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insert_drive_file_outlined, size: 18),
            title: SelectableText(path),
          ),
      ],
    );
  }
}
