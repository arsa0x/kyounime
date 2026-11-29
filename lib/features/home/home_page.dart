import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'home_controller.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final HomeController controller;

  @override
  void initState() {
    super.initState();
    controller = HomeController();
    unawaited(controller.load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KyouNime'),
        actions: [
          IconButton(
            onPressed: controller.load,
            tooltip: 'Refresh sources',
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SignalBuilder(
        builder: (context) {
          final kind = controller.contentKind.value;
          final extensions = controller.visibleExtensions;
          final error = controller.error.value;
          final isInitialLoading =
              controller.isLoading.value && controller.extensions.value.isEmpty;

          return RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                Text(
                  'What are you in the mood for?',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose a type, then pick a source to get started.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.subtext0,
                  ),
                ),
                const SizedBox(height: 24),
                _ContentKindSelector(
                  selected: kind,
                  onChanged: controller.selectContentKind,
                ),
                const SizedBox(height: 32),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Sources',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      extensions.length.toString().padLeft(2, '0'),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.overlay1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    if (controller.isLoading.value && !isInitialLoading)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isInitialLoading)
                  const _HomeLoadingState()
                else if (error != null)
                  _HomeMessage(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load sources',
                    message: error.toString(),
                    actionLabel: 'Try again',
                    onAction: controller.load,
                  )
                else if (extensions.isEmpty)
                  _HomeMessage(
                    icon: Icons.extension_outlined,
                    title: 'No sources yet',
                    message:
                        'Install an extension that supports ${kind.name} to see its catalog here.',
                    actionLabel: 'Browse extensions',
                    onAction: () => context.go('/extensions'),
                  )
                else
                  for (final extension in extensions)
                    _SourceRow(
                      key: ValueKey(extension.id),
                      name: extension.name,
                      version: extension.version,
                      capabilities: extension.capabilities
                          .map((item) => item.name)
                          .toList(growable: false),
                      kind: kind,
                      onTap: () => context.pushNamed(
                        'content-source',
                        pathParameters: {'extensionId': extension.id},
                        queryParameters: {'kind': kind.name},
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ContentKindSelector extends StatelessWidget {
  const _ContentKindSelector({
    required this.selected,
    required this.onChanged,
  });

  final rust.ContentKind selected;
  final ValueChanged<rust.ContentKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ContentKindOption(
              label: 'Anime',
              icon: Icons.movie_outlined,
              selected: selected == rust.ContentKind.anime,
              onTap: () => onChanged(rust.ContentKind.anime),
            ),
          ),
          Expanded(
            child: _ContentKindOption(
              label: 'Manga',
              icon: Icons.menu_book_outlined,
              selected: selected == rust.ContentKind.manga,
              onTap: () => onChanged(rust.ContentKind.manga),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentKindOption extends StatelessWidget {
  const _ContentKindOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? AppColors.surface0 : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? AppColors.text : AppColors.overlay1,
                ),
                const SizedBox(width: 9),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected ? AppColors.text : AppColors.subtext0,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    super.key,
    required this.name,
    required this.version,
    required this.capabilities,
    required this.kind,
    required this.onTap,
  });

  final String name;
  final String version;
  final List<String> capabilities;
  final rust.ContentKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      'v$version',
      if (capabilities.isNotEmpty) ...capabilities,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.surface0,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    kind == rust.ContentKind.anime
                        ? Icons.movie_outlined
                        : Icons.menu_book_outlined,
                    size: 21,
                    color: AppColors.subtext1,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.overlay1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: AppColors.overlay1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeLoadingState extends StatelessWidget {
  const _HomeLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 44),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _HomeMessage extends StatelessWidget {
  const _HomeMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surface0,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.subtext0, size: 22),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.subtext0,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
