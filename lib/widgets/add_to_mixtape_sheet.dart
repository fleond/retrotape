import 'package:flutter/material.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
import '../models/folder_tree.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';

/// Opens a clean modal dialog allowing the user to add [item] to any specific
/// Mixtape (Side A or Side B) OR create a brand-new Mixtape containing [item]
/// right on the spot.
Future<void> showAddToMixtapeDialog(
  BuildContext context, {
  required AudioController controller,
  required AudioItem item,
}) async {
  final newListNameCtrl = TextEditingController();
  final filterCtrl = TextEditingController();
  bool creatingNew = false;
  String listQuery = '';

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final c = RetroThemeColors.of(controller.isDarkMode);
        final allMixes = controller.mixtapes;
        final q = normalizeSearchText(listQuery.trim());
        final mixes = q.isEmpty
            ? allMixes
            : allMixes
                .where((m) => normalizeSearchText(m.name).contains(q))
                .toList();

        return AlertDialog(
          backgroundColor: c.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.surfaceBorder),
          ),
          title: Row(
            children: [
              Icon(Icons.playlist_add_rounded, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Agregar a una lista',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!creatingNew)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.accent,
                      side: BorderSide(color: c.accent.withValues(alpha: 0.7)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => setState(() => creatingNew = true),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Crear nueva lista con esta canción',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.surfaceInput,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: c.accent.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: newListNameCtrl,
                          autofocus: true,
                          style: TextStyle(color: c.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Nombre de la nueva lista...',
                            hintStyle: TextStyle(color: c.textMuted),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  setState(() => creatingNew = false),
                              child: Text(
                                'Cancelar',
                                style: TextStyle(
                                  color: c.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: c.accent,
                                foregroundColor: c.isDark
                                    ? const Color(0xFF141519)
                                    : Colors.white,
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () async {
                                await controller.createMixtape(
                                  name: newListNameCtrl.text.trim().isEmpty
                                      ? 'Lista ${allMixes.length + 1}'
                                      : newListNameCtrl.text.trim(),
                                  skinId: controller.currentSkin.id,
                                  sideATrackIds: [item.id],
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                              child: const Text(
                                'Crear y agregar',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (allMixes.length >= 4) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: filterCtrl,
                    style: TextStyle(color: c.textPrimary, fontSize: 12.5),
                    onChanged: (v) => setState(() => listQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Filtrar tus listas...',
                      hintStyle: TextStyle(color: c.textMuted, fontSize: 12),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 17,
                        color: c.textMuted,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: c.surfaceInput,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: c.surfaceBorder),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (allMixes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Aún no tienes listas creadas. Toca "Crear nueva lista con esta canción" para empezar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textMuted, fontSize: 12),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: mixes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, idx) {
                        final mix = mixes[idx];
                        final skin = CassetteSkin.byId(mix.skinId);
                        final inA = mix.sideATrackIds.contains(item.id);
                        final inB = mix.sideBTrackIds.contains(item.id);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceInput,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: (inA || inB)
                                  ? c.secondaryAccent.withValues(alpha: 0.6)
                                  : c.surfaceBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: skin.labelAccent,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mix.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'A: ${mix.sideATrackIds.length} · B: ${mix.sideBTrackIds.length}',
                                      style: TextStyle(
                                        color: c.textMuted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              _SideAddButton(
                                label: inA ? '✓ A' : '+ Lado A',
                                added: inA,
                                colors: c,
                                onTap: () async {
                                  await controller.addTrackToMixtape(
                                    mix.id,
                                    item.id,
                                    toSideB: false,
                                  );
                                  setState(() {});
                                },
                              ),
                              const SizedBox(width: 5),
                              _SideAddButton(
                                label: inB ? '✓ B' : '+ Lado B',
                                added: inB,
                                colors: c,
                                onTap: () async {
                                  await controller.addTrackToMixtape(
                                    mix.id,
                                    item.id,
                                    toSideB: true,
                                  );
                                  setState(() {});
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cerrar',
                style: TextStyle(
                  color: c.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  newListNameCtrl.dispose();
  filterCtrl.dispose();
}

class _SideAddButton extends StatelessWidget {
  final String label;
  final bool added;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _SideAddButton({
    required this.label,
    required this.added,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: added
              ? colors.secondaryAccent.withValues(alpha: 0.18)
              : colors.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: added ? colors.secondaryAccent : colors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: added ? colors.secondaryAccent : colors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
