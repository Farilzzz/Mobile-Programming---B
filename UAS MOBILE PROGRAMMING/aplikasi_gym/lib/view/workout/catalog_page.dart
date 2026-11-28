import 'dart:async';
import 'package:flutter/material.dart';
import '../../model/exercise_model.dart';
import '../../service/catalog_store.dart';
import '../widgets/exercise_gif_widget.dart';
import 'detail_exercise_page.dart';

class CatalogPage extends StatefulWidget {
  final bool pick, favoritesOnly;
  final String category;
  const CatalogPage({
    super.key,
    this.pick = false,
    this.favoritesOnly = false,
    this.category = 'all',
  });
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final store = CatalogStore.instance;
  final search = TextEditingController();
  Timer? debounce;
  String query = '', body = 'all';

  @override
  void initState() {
    super.initState();
    body =
        {
          'legs': 'upper legs',
          'abdominals': 'waist',
          'middle_back': 'back',
        }[widget.category.toLowerCase()] ??
        widget.category.toLowerCase();
    store.addListener(_changed);
    if (widget.favoritesOnly) {
      store.initialize().catchError((Object _) {});
    } else {
      store.sync();
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    store.removeListener(_changed);
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.favoritesOnly
        ? store.favorites.values
        : store.items.values;
    final parts = <String>{
      'all',
      body,
      ...source.expand((e) => e.bodyParts),
    }.toList()..sort();
    final list = source
        .where(
          (e) =>
              e.name.toLowerCase().contains(query) &&
              (body == 'all' ||
                  e.bodyParts.any((p) => p.toLowerCase() == body) ||
                  e.targetMuscles.any((p) => p.toLowerCase() == body)),
        )
        .toList();

    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF1C1C1E),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF00F0FF)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1C1C1E),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF2C2C2E),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          hintStyle: const TextStyle(color: Colors.white54),
          labelStyle: const TextStyle(color: Colors.white70),
          prefixIconColor: const Color(0xFF00F0FF),
          suffixIconColor: Colors.white54,
        ),
        listTileTheme: const ListTileThemeData(
          textColor: Colors.white,
          iconColor: Color(0xFF00F0FF),
        ),
        dropdownMenuTheme: const DropdownMenuThemeData(
          textStyle: TextStyle(color: Colors.white),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.pick
                ? 'Pilih Latihan'
                : widget.favoritesOnly
                ? 'List Favorit'
                : 'Katalog Latihan',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: Column(
          children: [
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: TextField(
                controller: search,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Cari nama latihan...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            debounce?.cancel();
                            search.clear();
                            setState(() => query = '');
                          },
                        )
                      : null,
                ),
                onChanged: (s) {
                  debounce?.cancel();
                  debounce = Timer(const Duration(milliseconds: 300), () {
                    if (mounted) setState(() => query = s.trim().toLowerCase());
                  });
                },
              ),
            ),
            // Body part filter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: DropdownButtonFormField<String>(
                initialValue: parts.contains(body) ? body : 'all',
                isExpanded: true,
                dropdownColor: const Color(0xFF2C2C2E),
                decoration: const InputDecoration(labelText: 'Body Part'),
                style: const TextStyle(color: Colors.white),
                items: parts
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(
                          p == 'all' ? 'Semua Body Part' : p,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => body = v ?? 'all'),
              ),
            ),
            // Status bar (catalog only)
            if (!widget.favoritesOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${store.items.length} latihan dimuat'
                      '${store.total > 0 ? ' / ${store.total}' : ''} • '
                      '${store.complete
                          ? 'Katalog lengkap'
                          : store.syncing
                          ? 'Memuat…'
                          : 'Belum lengkap'}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    if (!store.complete)
                      const Text(
                        'Hasil pencarian mungkin belum lengkap.',
                        style: TextStyle(color: Colors.amber, fontSize: 11),
                      ),
                    if (store.syncing) ...[
                      const SizedBox(height: 4),
                      const LinearProgressIndicator(
                        color: Color(0xFF00F0FF),
                        backgroundColor: Color(0xFF2C2C2E),
                      ),
                    ],
                    if (!store.complete && !store.syncing)
                      TextButton.icon(
                        onPressed: store.sync,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Muat lebih banyak'),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF00F0FF),
                        ),
                      ),
                    if (store.error.isNotEmpty)
                      Text(
                        store.error,
                        style: const TextStyle(
                          color: Colors.amber,
                          fontSize: 11,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            // Exercise list
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.favoritesOnly && query.isEmpty
                              ? 'Belum ada latihan favorit.\nTambahkan dari Katalog Latihan.'
                              : store.syncing && store.items.isEmpty
                              ? 'Memuat katalog pertama kali...'
                              : 'Tidak ada latihan ditemukan.',
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final e = list[i];
                        return ListTile(
                          key: ValueKey(e.exerciseId),
                          leading: ExerciseGifWidget(
                            gifUrl: e.gifUrl,
                            fallbackMuscle: e.primaryTarget,
                            width: 60,
                            height: 60,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          title: Text(
                            e.formattedName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${e.primaryBodyPart} • ${e.primaryTarget}',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          trailing: widget.pick
                              ? const Icon(
                                  Icons.add_circle_outline,
                                  color: Color(0xFF00F0FF),
                                )
                              : FavoriteButton(exercise: e),
                          onTap: () => widget.pick
                              ? Navigator.pop(context, e)
                              : Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DetailExercisePage(exercise: e),
                                  ),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  final ExerciseModel exercise;
  const FavoriteButton({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: CatalogStore.instance,
    builder: (context, _) => IconButton(
      tooltip: CatalogStore.instance.favorites.containsKey(exercise.exerciseId)
          ? 'Hapus dari favorit'
          : 'Tambah ke favorit',
      icon: Icon(
        CatalogStore.instance.favorites.containsKey(exercise.exerciseId)
            ? Icons.favorite
            : Icons.favorite_border,
        color: Colors.pinkAccent,
      ),
      onPressed: exercise.exerciseId.isEmpty
          ? null
          : () async {
              try {
                await CatalogStore.instance.toggleFavorite(exercise);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Favorit gagal disimpan: $e')),
                  );
                }
              }
            },
    ),
  );
}
