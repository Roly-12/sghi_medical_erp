/// Formats alignés sur le frontend Vue (FCFA, dates FR).
class FormatUtils {
  FormatUtils._();

  static String fcfa(dynamic value) {
    final n = value is num ? value : num.tryParse(value?.toString() ?? '') ?? 0;
    return '${n.toStringAsFixed(0)} FCFA';
  }

  static String hubDate(String? raw) {
    if (raw == null || raw.isEmpty) return 'Date non définie';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    const months = [
      'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
      'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
    ];
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} · $h:$m';
  }

  static String shortDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
