extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return toLowerCase();
    toLowerCase();
    return "${this[0].toUpperCase()}${toLowerCase().substring(1)}";
  }
}
