import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/router/router_cubit.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BottomNavbar extends StatelessWidget {
  const BottomNavbar({super.key, required this.state});
  final int state;

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: state,
      onTap: (value) => context.read<RouterCubit>().setIndex(value),
      type: BottomNavigationBarType.fixed,
      // showSelectedLabels: false,
      showUnselectedLabels: false,
      items: [
        BottomNavigationBarItem(icon: Icon(LucideIcons.home), label: "Home"),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.compass),
          label: "Explore",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.bookmark),
          label: "Save",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.download),
          label: "Download",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.settings),
          label: "Setting",
        ),
      ],
    );
  }
}
