import 'package:flutter/material.dart';
import '../main.dart';
import '../services/api_service.dart';
import '../services/notification_read_service.dart';
import 'chat_screen.dart' deferred as chatDeferred;

/// Écran de réponse à une demande de partage reçue.
///
/// Ouvre directement la demande (au lieu de l'onglet « Demandes » en lecture
/// seule) et affiche : accepter, refuser et la messagerie intégrée avec
/// l'autre utilisateur.
class DemandeRecueScreen extends StatefulWidget {
  final String demandeId;
  final String userId;
  final String partenaireNom;
  final String trajetLabel;

  /// Données déjà chargées par l'écran appelant (évite un second appel API).
  final Map<String, dynamic>? demandeInitiale;

  final bool estRecue;

  /// Injection pour les tests (par défaut : appels API réels).
  final Future<Map<String, dynamic>?> Function()? chargeur;
  final Future<void> Function(bool accepter)? actionneur;

  const DemandeRecueScreen({
    super.key,
    required this.demandeId,
    required this.userId,
    required this.partenaireNom,
    required this.trajetLabel,
    this.demandeInitiale,
    this.estRecue = true,
    this.chargeur,
    this.actionneur,
  });

  @override
  State<DemandeRecueScreen> createState() => _DemandeRecueScreenState();
}

class _DemandeRecueScreenState extends State<DemandeRecueScreen> {
  Map<String, dynamic>? _demande;
  bool _chargement = true;
  bool _actionEnCours = false;
  bool _chatPret = false;

  @override
  void initState() {
    super.initState();
    _demande = widget.demandeInitiale;
    _charger();
    _chatDeferred();
  }

  Future<void> _chatDeferred() async {
    await chatDeferred.loadLibrary();
    if (mounted) setState(() => _chatPret = true);
  }

  Future<void> _charger() async {
    try {
      Map<String, dynamic>? trouve;
      if (widget.chargeur != null) {
        trouve = await widget.chargeur!();
      } else {
        final list = widget.estRecue
            ? await ApiService.getDemandesRecues(widget.userId)
            : await ApiService.getDemandesEnvoyees(widget.userId);
        trouve = list
            .where((e) => (e as Map<String, dynamic>)['id'] == widget.demandeId)
            .firstOrNull as Map<String, dynamic>?;
      }
      if (!mounted) return;
      setState(() {
        if (trouve != null) _demande = trouve;
        _chargement = false;
      });
      // Ouvrir la demande = notification consultée.
      await NotificationReadService.marquerCommeLues([widget.demandeId]);
    } catch (_) {
      if (mounted) setState(() => _chargement = false);
    }
  }

  String get _statut => (_demande?['statut'] as String?) ?? 'en_attente';

  bool get _discussionOuverte =>
      _statut == 'en_attente' || _statut == 'acceptee';

  Future<void> _traiter(bool accepter) async {
    if (_actionEnCours) return;
    setState(() => _actionEnCours = true);
    try {
      if (widget.actionneur != null) {
        await widget.actionneur!(accepter);
      } else if (accepter) {
        await ApiService.accepterDemande(widget.demandeId, widget.userId);
      } else {
        await ApiService.refuserDemande(widget.demandeId, widget.userId);
      }
      await NotificationReadService.marquerCommeLues([widget.demandeId]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accepter
            ? 'Demande acceptée — vous pouvez discuter'
            : 'Demande refusée'),
        backgroundColor: accepter ? kGreen : kRed,
      ));
      await _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: kRed),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Action impossible, réessaie.'),
        backgroundColor: kRed,
      ));
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  void _confirmerRefus() {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Refuser la demande ?'),
        content: const Text(
          'Le partenaire sera informé que sa demande n’est pas retenue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refuser', style: TextStyle(color: kRed)),
          ),
        ],
      ),
    ).then((ok) {
      if (ok == true) _traiter(false);
    });
  }

  String _libelleStatut(String s) {
    switch (s) {
      case 'acceptee':
        return 'Acceptée';
      case 'refusee':
        return 'Refusée';
      case 'annulee':
        return 'Annulée';
      default:
        return 'En attente';
    }
  }

  Color _couleurStatut(String s) {
    switch (s) {
      case 'acceptee':
        return kGreen;
      case 'refusee':
      case 'annulee':
        return kRed;
      default:
        return kOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = _demande?['ad'] as Map<String, dynamic>?;
    final demandeur = _demande?['demandeur'] as Map<String, dynamic>?;
    final nom = demandeur != null
        ? '${demandeur['prenom'] ?? ''} ${demandeur['nom'] ?? ''}'.trim()
        : widget.partenaireNom;
    final trajet = ad != null
        ? '${ad['depart'] ?? ''} → ${ad['destination'] ?? ''}'
        : widget.trajetLabel;

    return Scaffold(
      backgroundColor: kCream,
      appBar: AppBar(
        title: const Text('Réponse à la demande'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _chargement
            ? const Center(child: CircularProgressIndicator(color: kOrange))
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _carteDemande(nom, trajet, ad),
                          const SizedBox(height: 12),
                          if (widget.estRecue && _statut == 'en_attente') ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed:
                                        _actionEnCours ? null : _confirmerRefus,
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    label: const Text('Refuser'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: kRed,
                                      side: const BorderSide(color: kRed),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _actionEnCours
                                        ? null
                                        : () => _traiter(true),
                                    icon: _actionEnCours
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white),
                                          )
                                        : const Icon(Icons.check_rounded,
                                            size: 18),
                                    label: const Text('Accepter'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: kGreen,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (!_discussionOuverte)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: kBorder),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.lock_outline_rounded,
                                      color: kTextSecondary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Discussion close (${_libelleStatut(_statut)}).',
                                      style: const TextStyle(
                                          fontSize: 13, color: kTextSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_discussionOuverte)
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.48,
                      child: _chatPret
                          ? chatDeferred.ChatScreen(
                              demandeId: widget.demandeId,
                              userId: widget.userId,
                              partenaireNom: nom,
                              trajetLabel: trajet,
                              embedded: true,
                            )
                          : const Center(
                              child: CircularProgressIndicator(color: kOrange),
                            ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _carteDemande(
    String nom,
    String trajet,
    Map<String, dynamic>? ad,
  ) {
    final couleur = _couleurStatut(_statut);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: kOrangeLight,
                child: Text(
                  nom.isNotEmpty ? nom[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: kOrange, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.estRecue
                      ? 'Demande de $nom'
                      : 'Demande envoyée à $nom',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: couleur.withAlpha(40),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _libelleStatut(_statut),
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w800, color: couleur),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _info(Icons.route_rounded, 'Trajet', trajet),
          if (ad != null) ...[
            const SizedBox(height: 8),
            _info(Icons.calendar_today_rounded, 'Date',
                '${ad['dateDeplacement'] ?? '—'}'),
            const SizedBox(height: 8),
            _info(Icons.access_time_rounded, 'Heure',
                '${ad['heureDepart'] ?? '—'}'),
          ],
          const SizedBox(height: 12),
          const Text(
            'Réponds ci-dessous pour organiser le trajet avec l’autre utilisateur.',
            style: TextStyle(fontSize: 12, color: kTextSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: kOrange),
        const SizedBox(width: 8),
        Text('$label : ',
            style: const TextStyle(fontSize: 12, color: kTextSecondary)),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kTextPrimary)),
        ),
      ],
    );
  }
}
