import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/command_palette_dialog.dart';
import 'app_shell.dart';

Future<void> showMoreSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MoreTile(
                icon: Icons.search,
                title: 'Command Palette',
                subtitle: 'Jump to screens, gyms, templates & exercises (${shortcutPrefix()}K)',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  showCommandPalette(context, router: GoRouter.of(context));
                },
              ),
              _MoreTile(
                icon: Icons.auto_awesome_outlined,
                title: 'AI Coach',
                subtitle: 'Optional BYOK coaching drawer',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  AppShell.openAiCoach(context);
                },
              ),
              const Divider(height: 1),
              _MoreTile(
                icon: Icons.person_outline,
                title: 'My Profile',
                subtitle: 'Gyms, equipment, training defaults & 1RMs',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  context.go('/profile');
                },
              ),
              _MoreTile(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Setup guide, reminders, theme, AI & backups',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  context.go('/settings');
                },
              ),
              _MoreTile(
                icon: Icons.menu_book_outlined,
                title: 'Exercise Catalog',
                subtitle: 'Browse seeded exercises & muscles',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  context.go('/catalog');
                },
              ),
              _MoreTile(
                icon: Icons.bookmarks_outlined,
                title: 'Saved Templates',
                subtitle: 'Reusable workout templates',
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  context.go('/templates');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
