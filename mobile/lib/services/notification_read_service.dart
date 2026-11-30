import 'package:shared_preferences/shared_preferences.dart';

/// Mémorise les notifications déjà consultées afin que le badge de la cloche
/// disparaisse après lecture, même si la demande reste en attente côté serveur.
class NotificationReadService {
  static const _cle = 'notifications_lues';

  static Future<Set<String>> _lues() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_cle) ?? []).toSet();
  }

  static Future<bool> estLue(String id) async {
    if (id.isEmpty) return false;
    return (await _lues()).contains(id);
  }

  static Future<void> marquerCommeLues(Iterable<String> ids) async {
    final aMarquer = ids.where((e) => e.isNotEmpty).toSet();
    if (aMarquer.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final toutes = (prefs.getStringList(_cle) ?? []).toSet()..addAll(aMarquer);
    await prefs.setStringList(_cle, toutes.take(500).toList());
  }

  /// Filtre les éléments non encore consultés (utilisé pour le badge).
  static Future<List<Map<String, dynamic>>> nonLues(
    List<Map<String, dynamic>> elements,
  ) async {
    final lues = await _lues();
    return elements.where((e) => !lues.contains(e['id'] as String? ?? '')).toList();
  }

  static String _cleMessagesLus(String demandeId) =>
      'messages_lus_$demandeId';

  /// Date du dernier message considéré comme lu pour une discussion.
  static Future<DateTime?> derniereLecture(String demandeId) async {
    final prefs = await SharedPreferences.getInstance();
    final brut = prefs.getString(_cleMessagesLus(demandeId));
    if (brut == null || brut.isEmpty) return null;
    return DateTime.tryParse(brut);
  }

  /// Marque tous les messages actuels d'une discussion comme lus.
  static Future<void> marquerMessagesLus(String demandeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cleMessagesLus(demandeId),
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Nombre de messages reçus après la dernière lecture (0 si erreur de date).
  static Future<int> nbMessagesNonLus(
    List<dynamic> messages,
    String demandeId,
    String userId,
  ) async {
    final lu = await derniereLecture(demandeId);
    return messages.where((m) {
      final map = m as Map<String, dynamic>;
      if ((map['auteurId'] as String?) == userId) return false;
      if (lu == null) return true;
      final date = DateTime.tryParse(map['creeLe'] as String? ?? '');
      return date == null || date.isAfter(lu);
    }).length;
  }
}
