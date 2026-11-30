import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sirakele/services/trip_selection.dart';
import 'package:sirakele/widgets/hero_trip_card.dart';

Map<String, dynamic> trajetFaux() => {
      'id': 'ad-1',
      'statut': 'actif',
      'role': 'conducteur',
      'depart': 'Bamako',
      'destination': 'Ségou',
      'dateDeplacement': '2026-12-10',
      'heureDepart': '08:00',
      'moyenTransport': 'Voiture',
      'placesDisponibles': 3,
    };

Map<String, dynamic> demande(String id, String statut, String prenom) => {
      'id': id,
      'statut': statut,
      'demandeur': {'id': 'u-$id', 'prenom': prenom, 'nom': 'Traoré'},
      'ad': trajetFaux(),
    };

Widget carte({
  required List<Map<String, dynamic>> demandes,
  Map<String, int> messagesNonLus = const {},
  Set<String> actionsEnCours = const {},
  void Function(Map<String, dynamic>)? onAccepter,
  void Function(Map<String, dynamic>)? onRefuser,
  void Function(Map<String, dynamic>)? onEcrire,
  VoidCallback? onDiscussions,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: HeroTripCard(
          vedette: TrajetEnVedetteResult(
            trajet: trajetFaux(),
            contexte: 'sans_partenaire',
          ),
          userId: 'moi',
          prenom: 'Moi',
          onDetail: () {},
          onModifier: () {},
          onAnnuler: () {},
          onVoirCompatibles: () {},
          onVoirDemande: () {},
          onDiscuter: () {},
          demandes: demandes,
          messagesNonLus: messagesNonLus,
          actionsEnCours: actionsEnCours,
          onAccepter: onAccepter ?? (_) {},
          onRefuser: onRefuser ?? (_) {},
          onEcrire: onEcrire ?? (_) {},
          onDiscussions: onDiscussions ?? () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('sans demande : affichage inchangé', (tester) async {
    await tester.pumpWidget(carte(demandes: []));
    await tester.pumpAndSettle();

    expect(find.textContaining('En attente de partenaires'), findsOneWidget);
    expect(find.text('Voir les trajets compatibles'), findsOneWidget);
    expect(find.textContaining('demandes reçues'), findsNothing);
  });

  testWidgets('demandes en attente : une ligne avec Refuser et Accepter',
      (tester) async {
    final acceptees = <String>[];
    final refusees = <String>[];
    await tester.pumpWidget(carte(
      demandes: [demande('d1', 'en_attente', 'Ali')],
      onAccepter: (d) => acceptees.add(d['id'] as String),
      onRefuser: (d) => refusees.add(d['id'] as String),
    ));
    await tester.pumpAndSettle();

    expect(find.text('1 demandes reçues'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);

    await tester.tap(find.text('Accepter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();

    expect(acceptees, ['d1']);
    expect(refusees, ['d1']);
  });

  testWidgets('partenaire confirmé : bouton Écrire et point rouge',
      (tester) async {
    final ecrits = <String>[];
    await tester.pumpWidget(carte(
      demandes: [demande('d1', 'acceptee', 'Ali')],
      messagesNonLus: const {'d1': 2},
      onEcrire: (d) => ecrits.add(d['id'] as String),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Ali confirmé(e)'), findsOneWidget);
    expect(find.text('Écrire à Ali'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Écrire à Ali'));
    await tester.pumpAndSettle();
    expect(ecrits, ['d1']);
  });

  testWidgets('plusieurs confirmés : avatars et Discussions (N)',
      (tester) async {
    var discussions = 0;
    await tester.pumpWidget(carte(
      demandes: [
        demande('d1', 'acceptee', 'Ali'),
        demande('d2', 'acceptee', 'Moussa'),
      ],
      onDiscussions: () => discussions++,
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('partenaires confirmés'), findsOneWidget);
    expect(find.text('Discussions (2)'), findsOneWidget);

    await tester.tap(find.text('Discussions (2)'));
    await tester.pumpAndSettle();
    expect(discussions, 1);
  });
}
