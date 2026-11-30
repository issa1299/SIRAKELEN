import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sirakele/screens/demande_recue_screen.dart';
import 'package:sirakele/widgets/todo_section.dart';

Map<String, dynamic> demandeFausse({String statut = 'en_attente'}) => {
      'id': 'demande-123',
      'statut': statut,
      'demandeur': {
        'id': 'user-2',
        'prenom': 'Ali',
        'nom': 'Traoré',
      },
      'ad': {
        'id': 'ad-1',
        'depart': 'Bamako',
        'destination': 'Ségou',
        'dateDeplacement': '2026-12-01',
        'heureDepart': '08:30',
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('le clic « Répondre » transmet la demande reçue', (tester) async {
    final demande = demandeFausse();
    Map<String, dynamic>? recue;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TodoSection(
          demandesRecues: [demande],
          nbMessagesNonLus: 0,
          userId: 'user-1',
          onRepondre: (d) => recue = d,
          onVoirNotifications: () {},
        ),
      ),
    ));

    await tester.tap(find.text('Demande de Ali'));
    await tester.pumpAndSettle();

    expect(recue, isNotNull);
    expect(recue!['id'], 'demande-123');
  });

  testWidgets('la demande reçue affiche réponse et messagerie', (tester) async {
    var statut = 'en_attente';
    final actions = <bool>[];

    await tester.pumpWidget(MaterialApp(
      home: DemandeRecueScreen(
        demandeId: 'demande-123',
        userId: 'user-1',
        partenaireNom: 'Ali Traoré',
        trajetLabel: 'Bamako → Ségou',
        demandeInitiale: demandeFausse(),
        chargeur: () async => demandeFausse(statut: statut),
        actionneur: (accepter) async {
          actions.add(accepter);
          statut = 'acceptee';
        },
      ),
    ));

    await tester.pumpAndSettle();

    expect(find.text('Réponse à la demande'), findsOneWidget);
    expect(find.text('Demande de Ali Traoré'), findsOneWidget);
    expect(find.text('Écris le premier message pour\norganiser le trajet.'),
        findsOneWidget);

    await tester.tap(find.text('Accepter'));
    await tester.pumpAndSettle();

    expect(actions, [true]);
    expect(find.text('Discussion close'), findsNothing);
  });

  testWidgets('refuser met fin à la discussion', (tester) async {
    var statut = 'en_attente';

    await tester.pumpWidget(MaterialApp(
      home: DemandeRecueScreen(
        demandeId: 'demande-123',
        userId: 'user-1',
        partenaireNom: 'Ali Traoré',
        trajetLabel: 'Bamako → Ségou',
        demandeInitiale: demandeFausse(),
        chargeur: () async => demandeFausse(statut: statut),
        actionneur: (_) async {
          statut = 'refusee';
        },
      ),
    ));

    await tester.pumpAndSettle();
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refuser').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Discussion close'), findsOneWidget);
  });
}
