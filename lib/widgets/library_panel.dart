import 'package:flutter/material.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
import '../services/audio_controller.dart';
import 'add_radio_dialog.dart';
import 'cassette_painter.dart';

class LibraryPanel extends StatefulWidget {
  final AudioController controller;
  final VoidCallback? onItemSelected;

  const LibraryPanel({
    super.key,
    required this.controller,
    this.onItemSelected,
  });

  @override
  State<LibraryPanel> createState() => _LibraryPanelState();
}

class _LibraryPanelState extends State<LibraryPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF15181E),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF2B303C)),
          ),
          child: Column(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF101217),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(17)),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: const Color(0xFFF5B942),
                  indicatorWeight: 2.5,
                  labelColor: const Color(0xFFF5B942),
                  unselectedLabelColor: const Color(0xFF8C94A6),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                  tabs: const [
                    Tab(
                      icon: Icon(Icons.library_music_rounded, size: 18),
                      text: 'LOCAL',
                    ),
                    Tab(
                      icon: Icon(Icons.radio_rounded, size: 18),
                      text: 'RADIOS',
                    ),
                    Tab(
                      icon: Icon(Icons.album_rounded, size: 18),
                      text: 'CASSETTES',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildLocalTab(ctrl),
                    _buildRadioTab(ctrl),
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

  Widget _buildLocalTab(AudioController ctrl) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF5B942),
                foregroundColor: const Color(0xFF141519),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: ctrl.pickLocalAudioFiles,
              icon: const Icon(Icons.folder_open_rounded, size: 19),
              label: const Text(
                'Añadir archivos de audio (MP3, FLAC, WAV, OGG)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ),
        ),
        Expanded(
          child: ctrl.localTracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.music_note_rounded,
                          size: 42,
                          color: Color(0xFF434A59),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Tu mixtape local está vacío',
                          style: TextStyle(
                            color: Color(0xFFD0D6E2),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Toca el botón de arriba para cargar tus canciones o cambia a la pestaña RADIOS para escuchar música ahora mismo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF7D8596),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                  itemCount: ctrl.localTracks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final item = ctrl.localTracks[idx];
                    return _AudioTile(
                      item: item,
                      isActive: ctrl.currentItem?.id == item.id,
                      isPlaying:
                          ctrl.currentItem?.id == item.id && ctrl.isPlaying,
                      onTap: () async {
                        await ctrl.playItem(item);
                        widget.onItemSelected?.call();
                      },
                      onDelete: () => ctrl.removeLocalTrack(item.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRadioTab(AudioController ctrl) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF00E5FF),
                side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _openAddRadioDialog,
              icon: const Icon(Icons.add_link_rounded, size: 19),
              label: const Text(
                'Agregar emisora o stream por URL',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
            itemCount: ctrl.radioStations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, idx) {
              final station = ctrl.radioStations[idx];
              return _AudioTile(
                item: station,
                isActive: ctrl.currentItem?.id == station.id,
                isPlaying:
                    ctrl.currentItem?.id == station.id && ctrl.isPlaying,
                onTap: () async {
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
    return GridView.builder(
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
                  ? const Color(0xFF222733)
                  : const Color(0xFF101318),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? skin.labelAccent
                    : const Color(0xFF2A2F3B),
                width: selected ? 2.0 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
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
                  style: const TextStyle(
                    color: Color(0xFFF2F4F8),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                Text(
                  skin.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8C94A6),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AudioTile extends StatelessWidget {
  final AudioItem item;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _AudioTile({
    required this.item,
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final skin = item.preferredSkinId != null
        ? CassetteSkin.byId(item.preferredSkinId!)
        : CassetteSkin.presets.first;

    return Material(
      color: isActive ? const Color(0xFF222733) : const Color(0xFF101318),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? const Color(0xFFF5B942).withValues(alpha: 0.7)
                  : const Color(0xFF242934),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: skin.labelAccent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: skin.labelAccent.withValues(alpha: 0.5),
                  ),
                ),
                child: Icon(
                  isPlaying
                      ? Icons.graphic_eq_rounded
                      : (item.isStream
                          ? Icons.radio_rounded
                          : Icons.audiotrack_rounded),
                  color: isActive ? const Color(0xFFF5B942) : skin.labelAccent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isActive
                            ? const Color(0xFFF5B942)
                            : const Color(0xFFEDF1F7),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8C94A6),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFF697285),
                  size: 19,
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
