import 'package:flutter/material.dart';
import '../models/cassette_skin.dart';
import '../models/folder_tree.dart';
import '../models/mixtape_model.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';
import 'cassette_painter.dart';
import 'cassette_photo_layers.dart';

/// Modular tab housing Mixtapes (real Side A / Side B cassettes), Favorites,
/// and the Up-Next playback queue with drag-to-reorder.
class MixtapesTab extends StatelessWidget {
  final AudioController controller;
  final VoidCallback? onItemSelected;

  const MixtapesTab({
    super.key,
    required this.controller,
    this.onItemSelected,
  });

  Future<void> _openCreateMixtapeDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final trackSearchCtrl = TextEditingController();
    String selectedSkinId = controller.currentSkin.id;
    final selectedSideA = <String>{};
    final selectedSideB = <String>{};
    bool editingSideB = false;
    String trackQuery = '';
    String filterMode = 'Todas'; // 'Todas' | 'Seleccionadas' | 'Favoritos' | <album/folder>

    final c = RetroThemeColors.of(controller.isDarkMode);
    final tracks = controller.localTracks;
    final albums = controller.discoveredAlbums;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final currentSet = editingSideB ? selectedSideB : selectedSideA;
          final filteredTracks = tracks.where((t) {
            if (filterMode == 'Seleccionadas' && !currentSet.contains(t.id)) {
              return false;
            } else if (filterMode == 'Favoritos' &&
                !controller.isFavorite(t.id)) {
              return false;
            } else if (filterMode != 'Todas' &&
                filterMode != 'Seleccionadas' &&
                filterMode != 'Favoritos' &&
                t.displayAlbum != filterMode &&
                t.folder != filterMode) {
              return false;
            }
            return trackMatchesQuery(t, trackQuery);
          }).toList();

          return AlertDialog(
            backgroundColor: c.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: c.surfaceBorder),
            ),
            title: Row(
              children: [
                Icon(Icons.album_rounded, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Crear Mixtape (Lado A / B)',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              height: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(color: c.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Nombre del cassette',
                      hintText: 'Ej: Rock 80s en Carretera',
                      labelStyle: TextStyle(color: c.textSecondary),
                      hintStyle: TextStyle(color: c.textMuted),
                      filled: true,
                      fillColor: c.surfaceInput,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Skin del cassette',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: CassetteSkin.presets.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final s = CassetteSkin.presets[idx];
                        final sel = s.id == selectedSkinId;
                        return ChoiceChip(
                          label: Text(
                            s.name,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: sel ? Colors.white : c.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          selected: sel,
                          selectedColor: s.labelAccent,
                          backgroundColor: c.surfaceInput,
                          onSelected: (_) =>
                              setState(() => selectedSkinId = s.id),
                          visualDensity: VisualDensity.compact,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Side A / Side B switcher
                  Row(
                    children: [
                      Expanded(
                        child: _SideToggleBtn(
                          label: 'LADO A (${selectedSideA.length})',
                          active: !editingSideB,
                          colors: c,
                          onTap: () => setState(() => editingSideB = false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SideToggleBtn(
                          label: 'LADO B (${selectedSideB.length})',
                          active: editingSideB,
                          colors: c,
                          onTap: () => setState(() => editingSideB = true),
                        ),
                      ),
                    ],
                  ),
                  if (tracks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    // Search bar inside Mixtape creator
                    TextField(
                      controller: trackSearchCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 12.5),
                      onChanged: (v) => setState(() => trackQuery = v),
                      decoration: InputDecoration(
                        hintText:
                            'Buscar entre ${tracks.length} pistas (título, artista, carpeta)...',
                        hintStyle: TextStyle(color: c.textMuted, fontSize: 11.5),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 17,
                          color: c.textMuted,
                        ),
                        suffixIcon: trackQuery.isNotEmpty
                            ? IconButton(
                                tooltip: 'Limpiar búsqueda',
                                icon: const Icon(Icons.clear_rounded, size: 16),
                                onPressed: () {
                                  trackSearchCtrl.clear();
                                  setState(() => trackQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: c.surfaceInput,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: c.surfaceBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Filter chips: Todas / Seleccionadas / Favoritos / Carpetas
                    SizedBox(
                      height: 30,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final preset in [
                            ('Todas', 'Todas'),
                            ('Seleccionadas', 'Elegidas (${currentSet.length})'),
                            ('Favoritos', 'Favoritos ♥'),
                          ]) ...[
                            ChoiceChip(
                              label: Text(
                                preset.$2,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: filterMode == preset.$1
                                      ? (c.isDark
                                          ? const Color(0xFF141519)
                                          : Colors.white)
                                      : c.textSecondary,
                                ),
                              ),
                              selected: filterMode == preset.$1,
                              selectedColor: c.accent,
                              backgroundColor: c.surfaceInput,
                              onSelected: (_) =>
                                  setState(() => filterMode = preset.$1),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 6),
                          ],
                          for (final album in albums.take(25)) ...[
                            ChoiceChip(
                              label: Text(
                                album,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: filterMode == album
                                      ? (c.isDark
                                          ? const Color(0xFF141519)
                                          : Colors.white)
                                      : c.textSecondary,
                                ),
                              ),
                              selected: filterMode == album,
                              selectedColor: c.accent,
                              backgroundColor: c.surfaceInput,
                              onSelected: (_) =>
                                  setState(() => filterMode = album),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Mostrando ${filteredTracks.length} de ${tracks.length} pistas',
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (filteredTracks.isNotEmpty &&
                            filteredTracks.length <= 100)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: c.accent,
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            onPressed: () {
                              setState(() {
                                for (final t in filteredTracks) {
                                  currentSet.add(t.id);
                                }
                              });
                            },
                            child: const Text(
                              '+ Agregar visibles',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 2),
                  Expanded(
                    child: tracks.isEmpty
                        ? Center(
                            child: Text(
                              'Escanea tu biblioteca primero o añade pistas luego desde el menú ⋮.',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: c.textMuted, fontSize: 12),
                            ),
                          )
                        : filteredTracks.isEmpty
                            ? Center(
                                child: Text(
                                  'Sin canciones que coincidan con el filtro.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                itemCount: filteredTracks.length,
                                itemBuilder: (_, idx) {
                                  final t = filteredTracks[idx];
                                  final checked = currentSet.contains(t.id);
                                  return CheckboxListTile(
                                    value: checked,
                                    dense: true,
                                    activeColor: c.accent,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      t.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textMuted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          currentSet.add(t.id);
                                        } else {
                                          currentSet.remove(t.id);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Cancelar', style: TextStyle(color: c.textMuted)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor:
                      c.isDark ? const Color(0xFF141519) : Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.save_rounded, size: 16),
                label: const Text(
                  'Crear Mixtape',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      await controller.createMixtape(
        name: nameCtrl.text,
        skinId: selectedSkinId,
        sideATrackIds: selectedSideA.toList(),
        sideBTrackIds: selectedSideB.toList(),
      );
    }
    nameCtrl.dispose();
    trackSearchCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = RetroThemeColors.of(controller.isDarkMode);
    final favs = controller.favoriteTracks;
    final queue = controller.upNextQueue;
    final mixtapes = controller.mixtapes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      children: [
        // Top action row: Play Favorites + New Mixtape
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF4D6D),
                  side: BorderSide(
                    color: const Color(0xFFFF4D6D).withValues(alpha: 0.65),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                onPressed: () async {
                  await controller.playFavorites();
                  if (favs.isNotEmpty) onItemSelected?.call();
                },
                icon: const Icon(Icons.favorite_rounded, size: 17),
                label: Text(
                  'Favoritos (${favs.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor:
                      c.isDark ? const Color(0xFF141519) : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                onPressed: () => _openCreateMixtapeDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Nuevo Mixtape',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ),
          ],
        ),

        // Up-Next Queue Section
        if (queue.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.queue_music_rounded, size: 17, color: c.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'COLA "A CONTINUACIÓN" (${queue.length})',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              TextButton(
                onPressed: controller.clearQueue,
                style: TextButton.styleFrom(
                  foregroundColor: c.textMuted,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Limpiar', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              color: c.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.surfaceBorder),
            ),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: queue.length,
              onReorder: controller.reorderQueue,
              itemBuilder: (context, idx) {
                final q = queue[idx];
                return ListTile(
                  key: ValueKey('${q.id}_$idx'),
                  dense: true,
                  leading: Icon(
                    Icons.drag_handle_rounded,
                    color: c.textMuted,
                    size: 18,
                  ),
                  title: Text(
                    q.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    q.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textMuted, fontSize: 10.5),
                  ),
                  onTap: () async {
                    await controller.playQueueItemAt(idx);
                    onItemSelected?.call();
                  },
                  trailing: IconButton(
                    icon: Icon(Icons.close_rounded,
                        size: 16, color: c.textMuted),
                    onPressed: () => controller.removeFromQueue(idx),
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 14),

        Text(
          'TUS CINTAS MIXTAPE (${mixtapes.length})',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 8),

        if (mixtapes.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.surfaceInput,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.surfaceBorder),
            ),
            child: Column(
              children: [
                Icon(Icons.album_outlined, size: 38, color: c.textMuted),
                const SizedBox(height: 8),
                Text(
                  'Crea tu primera cinta Mixtape',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Elige un skin retro de cassette y divide tus canciones en Lado A y Lado B. Luego toca la cinta para girarla al otro lado.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          )
        else
          for (final mix in mixtapes) ...[
            _MixtapeCard(
              mixtape: mix,
              controller: controller,
              colors: c,
              onPlaySide: (sideB) async {
                await controller.playMixtape(mix, sideB: sideB);
                onItemSelected?.call();
              },
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _MixtapeCard extends StatelessWidget {
  final Mixtape mixtape;
  final AudioController controller;
  final RetroThemeColors colors;
  final void Function(bool sideB) onPlaySide;

  const _MixtapeCard({
    required this.mixtape,
    required this.controller,
    required this.colors,
    required this.onPlaySide,
  });

  @override
  Widget build(BuildContext context) {
    final skin = CassetteSkin.byId(mixtape.skinId);
    final isActive = controller.activeMixtapeId == mixtape.id;
    final sideACount =
        controller.resolveMixtapeSideTracks(mixtape, isSideB: false).length;
    final sideBCount =
        controller.resolveMixtapeSideTracks(mixtape, isSideB: true).length;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isActive
            ? colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.10)
            : colors.surfaceInput,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? skin.labelAccent : colors.surfaceBorder,
          width: isActive ? 1.8 : 1.0,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 86,
            child: skin.photoSpec != null
                ? CassetteSkinThumbnail(
                    skin: skin,
                    title: mixtape.name,
                    subtitle: skin.typeBadge,
                  )
                : AspectRatio(
                    aspectRatio: 1.58,
                    child: CustomPaint(
                      painter: CassettePainter(
                        skin: skin,
                        title: mixtape.name,
                        subtitle: skin.typeBadge,
                        isSideB: isActive && controller.isSideB,
                        isStream: false,
                        progress: 0.4,
                        leftReelAngle: 0.3,
                        rightReelAngle: 1.0,
                        isPlaying: isActive && controller.isPlaying,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mixtape.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${skin.name} · ${sideACount + sideBCount} pistas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.textMuted, fontSize: 10.5),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _MiniPlaySideChip(
                      label: '▶ Lado A ($sideACount)',
                      active: isActive && !controller.isSideB,
                      accent: skin.labelAccent,
                      colors: colors,
                      onTap: () => onPlaySide(false),
                    ),
                    _MiniPlaySideChip(
                      label: '▶ Lado B ($sideBCount)',
                      active: isActive && controller.isSideB,
                      accent: skin.labelAccent,
                      colors: colors,
                      onTap: () => onPlaySide(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Eliminar Mixtape',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: colors.textMuted,
              size: 19,
            ),
            onPressed: () => controller.deleteMixtape(mixtape.id),
          ),
        ],
      ),
    );
  }
}

class _MiniPlaySideChip extends StatelessWidget {
  final String label;
  final bool active;
  final Color accent;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _MiniPlaySideChip({
    required this.label,
    required this.active,
    required this.accent,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accent : colors.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? accent : colors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : colors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _SideToggleBtn extends StatelessWidget {
  final String label;
  final bool active;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _SideToggleBtn({
    required this.label,
    required this.active,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? colors.accent.withValues(alpha: 0.2)
              : colors.surfaceInput,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? colors.accent : colors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? colors.accent : colors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
