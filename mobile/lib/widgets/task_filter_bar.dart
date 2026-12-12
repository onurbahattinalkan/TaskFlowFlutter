import 'package:flutter/material.dart';

import '../models/task_item.dart';
import '../utils/task_filter.dart';
import 'task_status_style.dart';

// Görev listelerinin üstündeki arama kutusu + filtre çipleri (Onur, 7. hafta).
// Kendisi filtre tutmaz: mevcut filtreyi alır, değişince onChanged ile
// yenisini ekrana bildirir. Filtreleme işini ekran (TaskFilter) yapar.
class TaskFilterBar extends StatefulWidget {
  const TaskFilterBar({
    super.key,
    required this.filter,
    required this.onChanged,
    this.showOnlyMine = true,
    this.statusCounts,
    this.totalCount,
    this.resultCount,
    this.scrollableChips = true,
    this.hintText = 'Görev ara',
  });

  final TaskFilter filter;
  final ValueChanged<TaskFilter> onChanged;

  // "Bana atananlar" çipi görünsün mü? (Profil'de zaten hepsi bana atanmış)
  final bool showOnlyMine;

  // Verilirse çip adlarında sayı görünür: "Tümü (5)", "Tamamlandı (2)"
  final Map<TaskStatus, int>? statusCounts;

  // Filtre açıkken "3 / 10 görev gösteriliyor" satırı için:
  // toplam görev sayısı ve filtreye uyan görev sayısı
  final int? totalCount;
  final int? resultCount;

  // true: çipler tek satırda yana kayar (Kanban'da yer kazanmak için)
  // false: sığmayan çip alt satıra geçer (Profil gibi kaydırılan sayfalarda)
  final bool scrollableChips;

  final String hintText;

  @override
  State<TaskFilterBar> createState() => _TaskFilterBarState();
}

class _TaskFilterBarState extends State<TaskFilterBar> {
  late final TextEditingController _searchController =
      TextEditingController(text: widget.filter.query);

  @override
  void didUpdateWidget(covariant TaskFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Filtre dışarıdan değiştiyse (ör. "Filtreleri temizle") kutuyu da güncelle
    if (widget.filter.query != _searchController.text) {
      _searchController.text = widget.filter.query;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    widget.onChanged(widget.filter.withQuery(''));
  }

  // Sayı verildiyse "Ad (sayı)", verilmediyse sadece ad
  String _label(String name, int? count) =>
      count == null ? name : '$name ($count)';

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final total = widget.totalCount;
    final result = widget.resultCount;

    final chips = <Widget>[
      if (widget.showOnlyMine)
        FilterChip(
          avatar: const Icon(Icons.person_outline, size: 18),
          label: const Text('Bana atananlar'),
          selected: filter.onlyMine,
          onSelected: (value) => widget.onChanged(filter.withOnlyMine(value)),
        ),
      ChoiceChip(
        // Sayılar istenmişse "Tümü" çipinde toplam görev sayısı
        label: Text(_label('Tümü', widget.statusCounts == null ? null : total)),
        selected: filter.status == null,
        onSelected: (_) => widget.onChanged(filter.withStatus(null)),
      ),
      for (final status in TaskStatus.values)
        ChoiceChip(
          avatar: Icon(status.icon, size: 18),
          label: Text(_label(status.label, widget.statusCounts?[status])),
          selected: filter.status == status,
          // Seçili çipe tekrar basınca filtre kalkar
          onSelected: (selected) =>
              widget.onChanged(filter.withStatus(selected ? status : null)),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Yazdıkça filtrelenir (veriler zaten cihazda, API'ye gidilmez)
        TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Aramayı temizle',
                    icon: const Icon(Icons.clear),
                    onPressed: _clearSearch,
                  ),
          ),
          onChanged: (value) => widget.onChanged(filter.withQuery(value)),
        ),
        const SizedBox(height: 8),
        if (widget.scrollableChips)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final chip in chips)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: chip,
                  ),
              ],
            ),
          )
        else
          Wrap(spacing: 8, runSpacing: 4, children: chips),
        // Filtre açıkken kaç görevin göründüğü + tek dokunuşla temizleme
        if (filter.isActive && total != null && result != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  '$result / $total görev gösteriliyor',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
              TextButton(
                onPressed: () => widget.onChanged(const TaskFilter()),
                child: const Text('Filtreleri temizle'),
              ),
            ],
          ),
      ],
    );
  }
}
