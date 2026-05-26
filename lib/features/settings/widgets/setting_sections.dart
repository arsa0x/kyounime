import 'package:flutter/widgets.dart';

class SettingSections extends StatelessWidget {
  const SettingSections({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _GeneralSettingSection(),
        _AppearanceSettingSection(),
        _AboutSettingSection(),
      ],
    );
  }
}

class _GeneralSettingSection extends StatelessWidget {
  const _GeneralSettingSection();

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

class _AppearanceSettingSection extends StatelessWidget {
  const _AppearanceSettingSection();

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

class _AboutSettingSection extends StatelessWidget {
  const _AboutSettingSection();

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
