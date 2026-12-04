import 'package:material_ui/material_ui.dart';

import 'motion.dart';

class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.busy,
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });
  final bool busy;
  final String label;
  final VoidCallback onPressed;
  final bool enabled;
  @override
  Widget build(BuildContext context) => HisaabPress(
    child: FilledButton(
      onPressed: busy || !enabled ? null : onPressed,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        child: busy
            ? Row(
                key: const ValueKey('saving'),
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (MediaQuery.disableAnimationsOf(context))
                    const Icon(Icons.hourglass_top_rounded, size: 18)
                  else
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  const SizedBox(width: 10),
                  const Text('Saving…'),
                ],
              )
            : Text(label, key: ValueKey(label)),
      ),
    ),
  );
}
