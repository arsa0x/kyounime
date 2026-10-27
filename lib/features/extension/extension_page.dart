import 'package:flutter/material.dart';
import 'package:kyounime/features/extension/extenson_choice.dart';
import 'package:kyounime/features/extension/pages/browse_extension_page.dart';
import 'package:kyounime/features/extension/pages/installed_extension_page.dart';
import 'package:kyounime/features/extension/pages/local_extension_page.dart';

class ExtensionPage extends StatefulWidget {
  const ExtensionPage({super.key});

  @override
  State<ExtensionPage> createState() => _ExtensionPageState();
}

class _ExtensionPageState extends State<ExtensionPage> {
  late final PageController _pageController;

  static const _pages = [
    BrowseExtensionPage(),
    LocalExtensionPage(),
    InstalledExtensionPage(),
  ];

  @override
  void initState() {
    super.initState();

    _pageController = PageController(initialPage: extensionChoice.value.index);
  }

  void _onChoiceChanged(ExtensionChoices choice) {
    if (!_pageController.hasClients) return;

    _pageController.animateToPage(
      choice.index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  void _onPageChanged(int index) {
    final choice = ExtensionChoices.values[index];

    if (extensionChoice.value != choice) {
      extensionChoice.value = choice;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: ExtensionChoice(onChanged: _onChoiceChanged),
        ),
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: _onPageChanged,
            children: _pages,
          ),
        ),
      ],
    );
  }
}
