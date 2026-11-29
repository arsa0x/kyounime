import 'package:material_ui/material_ui.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: const [
          ListTile(
            leading: Icon(Icons.palette_outlined),
            title: Text('Appearance'),
            subtitle: Text('Theme and display preferences'),
          ),
          ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('About KyouNime'),
          ),
        ],
      ),
    );
  }
}
