import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Stable atlas order: changing these indices changes saved avatar choices.
abstract final class AvatarCatalog {
  static const asset = 'assets/avatars/people-v1.png';
  static const labels = [
    'Violet hoodie',
    'Braid',
    'Mint curls',
    'Lilac scarf',
    'Silver hair',
    'Soft waves',
    'Ochre shirt',
    'Teal curls',
  ];
  static const colors = {
    'Violet': '#A798FF',
    'Mint': '#69D8BD',
    'Mango': '#FFB66F',
    'Rose': '#EFA5CE',
    'Sky': '#8AC7F8',
  };
}

class AvatarPortrait extends StatelessWidget {
  const AvatarPortrait({
    super.key,
    required this.seed,
    required this.colorHex,
    this.photo,
    this.size = 48,
  });
  final int seed;
  final String colorHex;
  final String? photo;
  final double size;
  @override
  Widget build(BuildContext context) {
    final index = seed.abs() % AvatarCatalog.labels.length;
    return ClipOval(
      child: ColoredBox(
        color: Color(int.parse(colorHex.replaceFirst('#', 'FF'), radix: 16)),
        child: SizedBox.square(
          dimension: size,
          child: photo?.startsWith('data:image;base64,') == true
              ? Image.memory(
                  base64Decode(photo!.split(',').last),
                  width: size,
                  height: size,
                  cacheWidth: 240,
                  cacheHeight: 240,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const Icon(Icons.person_rounded),
                )
              : OverflowBox(
                  alignment: Alignment(
                    -1 + (index % 4) * 2 / 3,
                    -1 + (index ~/ 4) * 2,
                  ),
                  maxWidth: size * 4,
                  maxHeight: size * 2,
                  child: Image.asset(
                    AvatarCatalog.asset,
                    width: size * 4,
                    height: size * 2,
                    fit: BoxFit.fill,
                    cacheWidth: 1024,
                    cacheHeight: 512,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const Icon(Icons.person_rounded),
                  ),
                ),
        ),
      ),
    );
  }
}

Future<int?> chooseIllustratedAvatar(
  BuildContext context,
  int seed,
  String color,
) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pick a face', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('A little personality for your people.'),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < AvatarCatalog.labels.length; i++)
              Semantics(
                button: true,
                selected: seed % 8 == i,
                label: 'Avatar: ${AvatarCatalog.labels[i]}',
                child: Tooltip(
                  message: AvatarCatalog.labels[i],
                  child: InkWell(
                    key: ValueKey('avatar-choice-$i'),
                    borderRadius: BorderRadius.circular(40),
                    onTap: () => Navigator.pop(context, i),
                    child: AnimatedScale(
                      scale: seed % 8 == i ? 1 : .94,
                      duration: HisaabMotion.duration(context, 180),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 3,
                            color: seed % 8 == i
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: AvatarPortrait(
                          seed: i,
                          colorHex: color,
                          size: 64,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        TextButton.icon(
          onPressed: () =>
              Navigator.pop(context, (seed + 1 + math.Random().nextInt(7)) % 8),
          icon: const Icon(Icons.shuffle_rounded),
          label: const Text('Surprise me'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep current'),
        ),
      ],
    ),
  ),
);

class AvatarEditor extends StatelessWidget {
  const AvatarEditor({
    super.key,
    required this.seed,
    required this.color,
    required this.photo,
    required this.onAvatar,
    required this.onColor,
    required this.onPhoto,
    required this.onRemove,
    this.busy = false,
  });
  final int seed;
  final String color;
  final String? photo;
  final ValueChanged<int> onAvatar;
  final ValueChanged<String> onColor;
  final VoidCallback onPhoto, onRemove;
  final bool busy;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Semantics(
        label: 'Avatar preview',
        image: true,
        child: AvatarPortrait(
          seed: seed,
          colorHex: color,
          photo: photo,
          size: 88,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final value = await chooseIllustratedAvatar(
                      context,
                      seed,
                      color,
                    );
                    if (value != null && context.mounted) onAvatar(value);
                  },
            icon: const Icon(Icons.face_rounded),
            label: const Text('Choose avatar'),
          ),
          TextButton.icon(
            onPressed: busy ? null : onPhoto,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Upload photo'),
          ),
          if (photo != null)
            TextButton(
              onPressed: busy ? null : onRemove,
              child: const Text('Remove photo'),
            ),
        ],
      ),
      Wrap(
        spacing: 6,
        alignment: WrapAlignment.center,
        children: [
          for (final entry in AvatarCatalog.colors.entries)
            Tooltip(
              message: entry.key,
              child: Semantics(
                label: '${entry.key} avatar background',
                selected: color == entry.value,
                child: ChoiceChip(
                  label: ExcludeSemantics(
                    child: Icon(
                      Icons.circle,
                      color: Color(
                        int.parse(
                          entry.value.replaceFirst('#', 'FF'),
                          radix: 16,
                        ),
                      ),
                    ),
                  ),
                  selected: color == entry.value,
                  onSelected: busy ? null : (_) => onColor(entry.value),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
