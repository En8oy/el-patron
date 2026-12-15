import 'package:material_ui/material_ui.dart';

const _labels = {
  'notifications': 'notifications',
  'full_screen': 'full-screen notifications',
  'overlay': 'show on top of other apps',
  'battery': 'unrestricted battery',
};

/// Names each Android permission the alert still needs.
class MissingPermissions extends StatelessWidget {
  const MissingPermissions({
    super.key,
    required this.missing,
    required this.onOpen,
  });

  final List<String> missing;
  final void Function(String name) onOpen;

  @override
  Widget build(BuildContext context) {
    if (missing.isEmpty) return const Text('All permissions granted');
    return Column(
      children: [
        for (final name in missing)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Missing: ${_labels[name] ?? name}'),
            trailing: TextButton(
              onPressed: () => onOpen(name),
              child: const Text('Fix'),
            ),
          ),
      ],
    );
  }
}
