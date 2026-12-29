import 'dart:io';
import 'package:flutter/material.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
import '../models/folder_tree.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';
import 'add_radio_dialog.dart';
import 'add_to_mixtape_sheet.dart';
import 'cassette_painter.dart';
import 'cassette_photo_layers.dart';
import 'lyrics_panel.dart';
import 'mixtapes_tab.dart';
import 'radio_browser_sheet.dart';

class LibraryPanel extends StatefulWidget {
  final AudioController controller;
  final VoidCallback? onItemSelected;
  final int initialTabIndex;

  const LibraryPanel({
    super.key,
    required this.controller,
    this.onItemSelected,
    this.initialTabIndex = 0,
  });

  @override
  State<LibraryPanel> createState() => _LibraryPanelState();
}

class _LibraryPanelState extends State<LibraryPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _librarySearchCtrl = TextEditingController();
  String _libraryQuery = '';
  String _selectedAlbumFilter = 'Todas';
  String _selectedRadioGenre = 'Todas';
  bool _folderTreeView = false;
  List<String> _currentFolderPath = const [];
  FolderTreeNode? _cachedFolderTree;
  int _cachedTreeTrackCount = -1;
  String _cachedTreeRootsSig = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
  }

  @override
  void didUpdateWidget(covariant LibraryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      _tabController.animateTo(widget.initialTabIndex.clamp(0, 4));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _librarySearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAddRadioDialog() async {
    final result = await showDialog<AddRadioResult>(
      context: context,
      builder: (_) => AddRadioDialog(
        initialSkinId: widget.controller.currentSkin.id,
      ),
    );
    if (result != null) {
      await widget.controller.addRadioStation(
        name: result.name,
        url: result.url,
        genre: result.genre,
        skinId: result.skinId,
      );
      widget.onItemSelected?.call();
    }
  }

  Future<void> _openRadioBrowser() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RadioBrowserSheet(controller: widget.controller),
    );
  }

  String _shortFolderName(String fullPath) {
    final parts = fullPath
        .replaceAll('\\', '/')
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return fullPath;
    if (parts.length == 1) return parts.first;
    return '${parts[parts.length - 2]}/${parts.last}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final c = RetroThemeColors.of(ctrl.isDarkMode);
        return Container(
          decoration: BoxDecoration(
            color: c.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.surfaceBorder),
          ),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: c.isDark
                      ? const Color(0xFF101217)
                      : const Color(0xFFE6EBF2),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(17)),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: c.accent,
                  indicatorWeight: 2.5,
                  labelColor: c.accent,
                  unselectedLabelColor: c.textMuted,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                  labelStyle: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                  tabs: const [
                    Tab(
                      icon: Icon(Icons.folder_copy_rounded, size: 16),
                      text: 'MÚSICA',
                    ),
                    Tab(
                      icon: Icon(Icons.queue_music_rounded, size: 16),
                      text: 'CINTAS',
                    ),
                    Tab(
                      icon: Icon(Icons.radio_rounded, size: 16),
                      text: 'RADIOS',
                    ),
                    Tab(
                      icon: Icon(Icons.lyrics_rounded, size: 16),
                      text: 'LETRAS',
                    ),
                    Tab(
                      icon: Icon(Icons.album_rounded, size: 16),
                      text: 'SKINS',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildLibraryTab(ctrl),
                    MixtapesTab(
                      controller: ctrl,
                      onItemSelected: widget.onItemSelected,
                    ),
                    _buildRadioTab(ctrl),
                    LyricsPanel(controller: ctrl),
                    _buildSkinsTab(ctrl),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  FolderTreeNode _getFolderTree(AudioController ctrl) {
    final rootsSig = ctrl.libraryFolders.join('|');
    if (_cachedFolderTree == null ||
        _cachedTreeTrackCount != ctrl.localTracks.length ||
        _cachedTreeRootsSig != rootsSig) {
      _cachedFolderTree = FolderTreeNode.build(
        tracks: ctrl.localTracks,
        rootFolders: ctrl.libraryFolders,
      );
      _cachedTreeTrackCount = ctrl.localTracks.length;
      _cachedTreeRootsSig = rootsSig;
    }
    return _cachedFolderTree!;
  }

  Widget _buildLibraryTab(AudioController ctrl) {
    final c = RetroThemeColors.of(ctrl.isDarkMode);
    final albums = ctrl.discoveredAlbums;
    if (_selectedAlbumFilter != 'Todas' &&
        !albums.contains(_selectedAlbumFilter)) {
      _selectedAlbumFilter = 'Todas';
    }

    final query = _libraryQuery.trim();
    final filtered = ctrl.localTracks.where((t) {
      if (!_folderTreeView &&
          _selectedAlbumFilter != 'Todas' &&
          t.displayAlbum != _selectedAlbumFilter) {
        return false;
      }
      return trackMatchesQuery(t, query);
    }).toList();

    return Column(
      children: [
        // Folder + Files + Rescan toolbar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF5B942),
                    foregroundColor: const Color(0xFF141519),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: ctrl.isScanningLibrary
                      ? null
                      : ctrl.addLibraryFolder,
                  icon: const Icon(Icons.create_new_folder_rounded, size: 18),
                  label: const Text(
                    'Carpeta (recursivo)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDCE2EE),
                  side: const BorderSide(color: Color(0xFF343B4C)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: ctrl.pickLocalAudioFiles,
                icon: const Icon(Icons.audio_file_rounded, size: 17),
                label: const Text(
                  'Archivos',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
              if (ctrl.libraryFolders.isNotEmpty) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Re-escanear carpetas recursivamente',
                  onPressed:
                      ctrl.isScanningLibrary ? null : ctrl.rescanLibrary,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF28D17C),
                    size: 21,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Configured root library folders + short-clip filter toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChipPill(
                  label: ctrl.ignoreShortAudio
                      ? 'Ignorar <15s: ON'
                      : 'Ignorar <15s: OFF',
                  selected: ctrl.ignoreShortAudio,
                  colors: RetroThemeColors.of(ctrl.isDarkMode),
                  accentColor: const Color(0xFF28D17C),
                  onTap: ctrl.toggleIgnoreShortAudio,
                ),
                for (final folder in ctrl.libraryFolders) ...[
                  const SizedBox(width: 6),
                  InputChip(
                    avatar: const Icon(
                      Icons.folder_rounded,
                      size: 14,
                      color: Color(0xFFF5B942),
                    ),
                    label: Text(
                      _shortFolderName(folder),
                      style: const TextStyle(
                        color: Color(0xFFE2E7F0),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: const Color(0xFF1D222D),
                    deleteIcon: const Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: Color(0xFF8C94A6),
                    ),
                    onDeleted: () => ctrl.removeLibraryFolder(folder),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
          ),
        ),

        // Live scanning progress bar
        if (ctrl.isScanningLibrary)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF101815),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF28D17C).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF28D17C),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Escaneando subcarpetas... ${ctrl.scanFoundCount} pista(s)',
                      style: const TextStyle(
                        color: Color(0xFF8CFFBE),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Android 11+ folder permission helper banner
        if (ctrl.needsAndroidFolderPermission)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF271F11),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFF5B942).withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Permiso necesario para escanear subcarpetas en Android',
                    style: TextStyle(
                      color: Color(0xFFF5B942),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Activa el acceso a archivos para que RetroTape lea tu carpeta de música de forma recursiva.',
                    style: TextStyle(color: Color(0xFFDCE2EE), fontSize: 11.5),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF5B942),
                          foregroundColor: const Color(0xFF141519),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: ctrl.requestAndroidAllFilesAccess,
                        child: const Text(
                          'Permitir acceso',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF8CFFBE),
                          side: const BorderSide(color: Color(0xFF28D17C)),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: ctrl.rescanLibrary,
                        child: const Text(
                          'Re-escanear',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

        // Search input + Lista / Árbol de carpetas view switch + Album chips
        if (ctrl.localTracks.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _librarySearchCtrl,
                    style: TextStyle(color: c.textPrimary, fontSize: 12.5),
                    onChanged: (v) => setState(() => _libraryQuery = v),
                    decoration: InputDecoration(
                      hintText: _folderTreeView
                          ? 'Buscar en carpetas...'
                          : 'Buscar en ${ctrl.localTracks.length} pistas...',
                      hintStyle: TextStyle(color: c.textMuted, fontSize: 12),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: c.textMuted,
                      ),
                      suffixIcon: _libraryQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Limpiar búsqueda',
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              onPressed: () {
                                _librarySearchCtrl.clear();
                                setState(() => _libraryQuery = '');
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
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: c.surfaceBorder),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Segmented toggle: Lista vs Árbol de carpetas
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceInput,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.surfaceBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'Vista de lista',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => setState(() => _folderTreeView = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: !_folderTreeView
                                  ? c.accent.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              Icons.view_list_rounded,
                              size: 18,
                              color: !_folderTreeView ? c.accent : c.textMuted,
                            ),
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Explorar árbol de carpetas',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => setState(() => _folderTreeView = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _folderTreeView
                                  ? c.accent.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              Icons.account_tree_rounded,
                              size: 18,
                              color: _folderTreeView ? c.accent : c.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!_folderTreeView && query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mostrando ${filtered.length} de ${ctrl.localTracks.length} pistas',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (filtered.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: c.accent,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () async {
                        await ctrl.playFolderTracks(
                          folderLabel: 'Búsqueda: $query',
                          tracks: filtered,
                        );
                        widget.onItemSelected?.call();
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: const Text(
                        'Reproducir resultados',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!_folderTreeView && albums.length > 1)
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _FilterChipPill(
                    label: 'Todas (${ctrl.localTracks.length})',
                    selected: _selectedAlbumFilter == 'Todas',
                    colors: c,
                    onTap: () =>
                        setState(() => _selectedAlbumFilter = 'Todas'),
                  ),
                  for (final album in albums) ...[
                    const SizedBox(width: 6),
                    _FilterChipPill(
                      label: album,
                      selected: _selectedAlbumFilter == album,
                      colors: c,
                      onTap: () =>
                          setState(() => _selectedAlbumFilter = album),
                    ),
                  ],
                ],
              ),
            ),
        ],

        // Track List OR Hierarchical Folder Tree Browser
        Expanded(
          child: _folderTreeView && ctrl.localTracks.isNotEmpty
              ? _buildFolderTreeBrowser(ctrl, c, query)
              : (filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.library_music_rounded,
                              size: 42,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              ctrl.localTracks.isEmpty
                                  ? 'Tu biblioteca musical está vacía'
                                  : 'Sin coincidencias para tu filtro',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Toca "Carpeta (recursivo)" para elegir la carpeta donde guardas tu música y escanear automáticamente todas sus subcarpetas.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        return _AudioTile(
                          item: item,
                          colors: c,
                          isActive: ctrl.currentItem?.id == item.id,
                          isPlaying: ctrl.currentItem?.id == item.id &&
                              ctrl.isPlaying,
                          isFavorite: ctrl.isFavorite(item.id),
                          onToggleFavorite: () => ctrl.toggleFavorite(item.id),
                          onEnqueueNext: () => ctrl.enqueueNext(item),
                          onEnqueueEnd: () => ctrl.enqueueEnd(item),
                          onAddToList: () => showAddToMixtapeDialog(
                            context,
                            controller: ctrl,
                            item: item,
                          ),
                          onTap: () async {
                            if (_selectedAlbumFilter != 'Todas' ||
                                query.isNotEmpty) {
                              await ctrl.playFolderTracks(
                                folderLabel: _selectedAlbumFilter != 'Todas'
                                    ? _selectedAlbumFilter
                                    : 'Búsqueda: $query',
                                tracks: filtered,
                                startTrack: item,
                              );
                            } else {
                              ctrl.clearPlaybackContext();
                              await ctrl.playItem(item);
                            }
                            widget.onItemSelected?.call();
                          },
                          onDelete: () => ctrl.removeLocalTrack(item.id),
                        );
                      },
                    )),
        ),
      ],
    );
  }

  Widget _buildFolderTreeBrowser(
    AudioController ctrl,
    RetroThemeColors c,
    String query,
  ) {
    final root = _getFolderTree(ctrl);
    final foundNode = root.findByPath(_currentFolderPath);
    if (foundNode == null && _currentFolderPath.isNotEmpty) {
      _currentFolderPath = const [];
    }
    final activeNode = foundNode ?? root;

    final subfolders = activeNode.subfolders.where((sub) {
      if (query.isEmpty) return true;
      if (normalizeSearchText(sub.name).contains(normalizeSearchText(query))) {
        return true;
      }
      return sub.allTracksRecursive.any((t) => trackMatchesQuery(t, query));
    }).toList();

    final directTracks = activeNode.directTracks
        .where((t) => trackMatchesQuery(t, query))
        .toList();

    final nodeTracks = query.isEmpty
        ? activeNode.allTracksRecursive
        : activeNode.allTracksRecursive
            .where((t) => trackMatchesQuery(t, query))
            .toList();

    return Column(
      children: [
        // Interactive Breadcrumb trail + Up button
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: c.surfaceInput,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.surfaceBorder),
          ),
          child: Row(
            children: [
              if (_currentFolderPath.isNotEmpty) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => setState(
                    () => _currentFolderPath = _currentFolderPath.sublist(
                      0,
                      _currentFolderPath.length - 1,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 15,
                      color: c.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () =>
                            setState(() => _currentFolderPath = const []),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              size: 14,
                              color: c.accent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              root.name,
                              style: TextStyle(
                                color: _currentFolderPath.isEmpty
                                    ? c.accent
                                    : c.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (int i = 0; i < _currentFolderPath.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(
                            () => _currentFolderPath =
                                _currentFolderPath.sublist(0, i + 1),
                          ),
                          child: Text(
                            _currentFolderPath[i],
                            style: TextStyle(
                              color: i == _currentFolderPath.length - 1
                                  ? c.accent
                                  : c.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Play entire current folder / Shuffle current folder toolbar
        if (nodeTracks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor:
                          c.isDark ? const Color(0xFF141519) : Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () async {
                      await ctrl.playFolderTracks(
                        folderLabel: activeNode.name,
                        tracks: nodeTracks,
                        shuffled: false,
                      );
                      widget.onItemSelected?.call();
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 17),
                    label: Text(
                      'Reproducir carpeta (${nodeTracks.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.secondaryAccent,
                    side: BorderSide(
                      color: c.secondaryAccent.withValues(alpha: 0.65),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  onPressed: () async {
                    await ctrl.playFolderTracks(
                      folderLabel: activeNode.name,
                      tracks: nodeTracks,
                      shuffled: true,
                    );
                    widget.onItemSelected?.call();
                  },
                  icon: const Icon(Icons.shuffle_rounded, size: 15),
                  label: const Text(
                    'Aleatorio',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Subfolders + direct tracks list
        Expanded(
          child: (subfolders.isEmpty && directTracks.isEmpty)
              ? Center(
                  child: Text(
                    'Sin carpetas ni canciones que coincidan aquí',
                    style: TextStyle(color: c.textMuted, fontSize: 12.5),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 12),
                  itemCount: subfolders.length + directTracks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    if (idx < subfolders.length) {
                      final sub = subfolders[idx];
                      final subCount = sub.totalTrackCount;
                      final nestedDirs = sub.directSubfolderCount;
                      return Material(
                        color: c.surfaceInput,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(
                            () => _currentFolderPath = sub.pathSegments,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: ctrl.activeFolderLabel == sub.name
                                    ? c.accent
                                    : c.surfaceBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: c.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: c.accent.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.folder_rounded,
                                    color: c.accent,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sub.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        nestedDirs > 0
                                            ? '$nestedDirs subcarpeta(s) · $subCount pista(s)'
                                            : '$subCount pista(s)',
                                        style: TextStyle(
                                          color: c.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Reproducir esta carpeta',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: c.accent,
                                    size: 24,
                                  ),
                                  onPressed: () async {
                                    final subTracks = sub.allTracksRecursive;
                                    if (subTracks.isEmpty) return;
                                    await ctrl.playFolderTracks(
                                      folderLabel: sub.name,
                                      tracks: subTracks,
                                    );
                                    widget.onItemSelected?.call();
                                  },
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: c.textMuted,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final track = directTracks[idx - subfolders.length];
                    return _AudioTile(
                      item: track,
                      colors: c,
                      isActive: ctrl.currentItem?.id == track.id,
                      isPlaying:
                          ctrl.currentItem?.id == track.id && ctrl.isPlaying,
                      isFavorite: ctrl.isFavorite(track.id),
                      onToggleFavorite: () => ctrl.toggleFavorite(track.id),
                      onEnqueueNext: () => ctrl.enqueueNext(track),
                      onEnqueueEnd: () => ctrl.enqueueEnd(track),
                      onAddToList: () => showAddToMixtapeDialog(
                        context,
                        controller: ctrl,
                        item: track,
                      ),
                      onTap: () async {
                        await ctrl.playFolderTracks(
                          folderLabel: activeNode.name,
                          tracks: directTracks,
                          startTrack: track,
                        );
                        widget.onItemSelected?.call();
                      },
                      onDelete: () => ctrl.removeLocalTrack(track.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRadioTab(AudioController ctrl) {
    final filteredStations = ctrl.radioStations.where((s) {
      if (_selectedRadioGenre == 'Todas') return true;
      return s.genre.toLowerCase() == _selectedRadioGenre.toLowerCase();
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00B8D9),
                    foregroundColor: const Color(0xFF08141A),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  onPressed: _openRadioBrowser,
                  icon: const Icon(Icons.public_rounded, size: 17),
                  label: const Text(
                    'Explorar +30k radios',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF00E5FF),
                  side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                onPressed: _openAddRadioDialog,
                icon: const Icon(Icons.add_link_rounded, size: 17),
                label: const Text(
                  'URL',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),

        // Genre filter bar (Todas / Metal / Rock / Synth / Chill)
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: AudioItem.radioGenres.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final g = AudioItem.radioGenres[idx];
              final count = g == 'Todas'
                  ? ctrl.radioStations.length
                  : ctrl.radioStations
                      .where((s) => s.genre.toLowerCase() == g.toLowerCase())
                      .length;
              return _FilterChipPill(
                label: '$g ($count)',
                selected: _selectedRadioGenre == g,
                colors: RetroThemeColors.of(ctrl.isDarkMode),
                accentColor: g == 'Metal'
                    ? const Color(0xFFE94B3C)
                    : (g == 'Rock'
                        ? RetroThemeColors.of(ctrl.isDarkMode).accent
                        : const Color(0xFF00A8CC)),
                onTap: () => setState(() => _selectedRadioGenre = g),
              );
            },
          ),
        ),

        const SizedBox(height: 6),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 12),
            itemCount: filteredStations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, idx) {
              final station = filteredStations[idx];
              return _AudioTile(
                item: station,
                colors: RetroThemeColors.of(ctrl.isDarkMode),
                isActive: ctrl.currentItem?.id == station.id,
                isPlaying:
                    ctrl.currentItem?.id == station.id && ctrl.isPlaying,
                isFavorite: ctrl.isFavorite(station.id),
                onToggleFavorite: () => ctrl.toggleFavorite(station.id),
                onAddToList: () => showAddToMixtapeDialog(
                  context,
                  controller: ctrl,
                  item: station,
                ),
                badgeText: station.genre.toUpperCase(),
                onTap: () async {
                  ctrl.clearPlaybackContext();
                  await ctrl.playItem(station);
                  widget.onItemSelected?.call();
                },
                onDelete: () => ctrl.removeRadioStation(station.id),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSkinsTab(AudioController ctrl) {
    final c = RetroThemeColors.of(ctrl.isDarkMode);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor:
                    c.isDark ? const Color(0xFF141519) : Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: ctrl.pinHomeScreenWidget,
              icon: const Icon(Icons.widgets_rounded, size: 18),
              label: const Text(
                'Añadir widget cassette a la pantalla de inicio',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.05,
            ),
            itemCount: CassetteSkin.presets.length,
            itemBuilder: (context, idx) {
              final skin = CassetteSkin.presets[idx];
              final selected = ctrl.currentSkin.id == skin.id;
              return GestureDetector(
                onTap: () async {
                  await ctrl.selectSkin(skin);
                  widget.onItemSelected?.call();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: selected
                        ? c.accent.withValues(alpha: c.isDark ? 0.14 : 0.10)
                        : c.surfaceInput,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? skin.labelAccent : c.surfaceBorder,
                      width: selected ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Center(
                          child: skin.photoSpec != null
                              ? CassetteSkinThumbnail(
                                  skin: skin,
                                  title: skin.name,
                                  subtitle: skin.typeBadge,
                                )
                              : AspectRatio(
                                  aspectRatio: 1.58,
                                  child: CustomPaint(
                                    painter: CassettePainter(
                                      skin: skin,
                                      title: skin.name,
                                      subtitle: skin.typeBadge,
                                      isSideB: false,
                                      isStream: false,
                                      progress: 0.35,
                                      leftReelAngle: 0.4,
                                      rightReelAngle: 1.1,
                                      isPlaying: selected,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        skin.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        skin.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final RetroThemeColors colors;
  final Color? accentColor;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.colors,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeCol = accentColor ?? colors.accent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? activeCol.withValues(alpha: 0.18)
              : colors.surfaceInput,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? activeCol : colors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? activeCol : colors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  final AudioItem item;
  final RetroThemeColors colors;
  final bool isActive;
  final bool isPlaying;
  final bool isFavorite;
  final String? badgeText;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEnqueueNext;
  final VoidCallback? onEnqueueEnd;
  final VoidCallback? onAddToList;

  const _AudioTile({
    required this.item,
    required this.colors,
    required this.isActive,
    required this.isPlaying,
    this.isFavorite = false,
    this.badgeText,
    required this.onTap,
    required this.onDelete,
    this.onToggleFavorite,
    this.onEnqueueNext,
    this.onEnqueueEnd,
    this.onAddToList,
  });

  @override
  Widget build(BuildContext context) {
    final skin = item.preferredSkinId != null
        ? CassetteSkin.byId(item.preferredSkinId!)
        : CassetteSkin.presets.first;
    final coverPath = item.coverArtPath;
    final hasCover =
        coverPath != null && coverPath.isNotEmpty && File(coverPath).existsSync();
    final durLabel = item.formattedDuration;

    return Material(
      color: isActive
          ? colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.10)
          : colors.surfaceInput,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? colors.accent.withValues(alpha: 0.75)
                  : colors.surfaceBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: skin.labelAccent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isActive
                        ? colors.accent
                        : skin.labelAccent.withValues(alpha: 0.5),
                  ),
                ),
                child: hasCover
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(coverPath),
                              fit: BoxFit.cover,
                              cacheWidth: 114,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.audiotrack_rounded,
                                color: skin.labelAccent,
                                size: 18,
                              ),
                            ),
                            if (isPlaying)
                              Container(
                                color: Colors.black.withValues(alpha: 0.45),
                                child: Icon(
                                  Icons.graphic_eq_rounded,
                                  color: colors.accent,
                                  size: 18,
                                ),
                              ),
                          ],
                        ),
                      )
                    : Icon(
                        isPlaying
                            ? Icons.graphic_eq_rounded
                            : (item.isStream
                                ? Icons.radio_rounded
                                : Icons.audiotrack_rounded),
                        color: isActive ? colors.accent : skin.labelAccent,
                        size: 18,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isActive
                                  ? colors.accent
                                  : colors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (durLabel.isNotEmpty &&
                            (badgeText == null || badgeText!.isEmpty)) ...[
                          const SizedBox(width: 6),
                          Text(
                            durLabel,
                            style: TextStyle(
                              color: colors.textMuted,
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if (badgeText != null && badgeText!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeText == 'METAL'
                                  ? const Color(0xFFE53935)
                                      .withValues(alpha: 0.18)
                                  : colors.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              badgeText!,
                              style: TextStyle(
                                color: badgeText == 'METAL'
                                    ? const Color(0xFFE53935)
                                    : colors.accent,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (onToggleFavorite != null)
                IconButton(
                  tooltip: isFavorite ? 'Quitar de favoritos' : 'Favorito',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite
                        ? const Color(0xFFFF4D6D)
                        : colors.textMuted,
                    size: 18,
                  ),
                  onPressed: onToggleFavorite,
                ),
              if (onEnqueueNext != null || onAddToList != null)
                PopupMenuButton<String>(
                  tooltip: 'Más opciones',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: colors.textMuted,
                    size: 18,
                  ),
                  onSelected: (value) {
                    if (value == 'next') {
                      onEnqueueNext?.call();
                    } else if (value == 'end') {
                      onEnqueueEnd?.call();
                    } else if (value == 'add_list') {
                      onAddToList?.call();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (_) => [
                    if (onEnqueueNext != null)
                      const PopupMenuItem(
                        value: 'next',
                        child: Row(
                          children: [
                            Icon(Icons.playlist_play_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Reproducir a continuación'),
                          ],
                        ),
                      ),
                    if (onEnqueueEnd != null)
                      const PopupMenuItem(
                        value: 'end',
                        child: Row(
                          children: [
                            Icon(Icons.queue_music_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Añadir al final de la cola'),
                          ],
                        ),
                      ),
                    if (onAddToList != null)
                      const PopupMenuItem(
                        value: 'add_list',
                        child: Row(
                          children: [
                            Icon(Icons.playlist_add_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Agregar a una lista...'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Eliminar de la lista'),
                        ],
                      ),
                    ),
                  ],
                )
              else
                IconButton(
                  tooltip: 'Eliminar',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: colors.textMuted,
                    size: 18,
                  ),
                  onPressed: onDelete,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
