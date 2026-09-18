import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:stamina_flutter/stamina_flutter.dart';

/// Exemple : pointe par défaut sur le serveur de conformité local (stamina-sdk-conformance/server.js).
/// Simulateur iOS : 127.0.0.1 ; émulateur Android : 10.0.2.2. Retirer `endpoint` pour parler à l'API réelle.
const _endpoint = String.fromEnvironment('STAMINA_ENDPOINT', defaultValue: '');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Stamina.configure(
    iosApiKey: 'stam_ios_test_example',
    androidApiKey: 'stam_android_test_example',
    endpoint: _endpoint.isNotEmpty ? _endpoint : (Platform.isAndroid ? 'http://10.0.2.2:4999' : 'http://127.0.0.1:4999'),
  );
  runApp(const ExampleApp());
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  String _log = 'STAMINA prêt.';

  Future<void> _run(String title, Future<Object?> Function() action) async {
    try {
      final r = await action();
      setState(() => _log = '$title\n${r ?? 'ok'}');
    } catch (e) {
      setState(() => _log = '$title\nerreur : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('stamina_flutter')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: () => _run('sendTestEvent', () async {
                  final t = await Stamina.sendTestEvent();
                  return '${t.success} — ${t.message}';
                }),
                child: const Text('Tester la connexion'),
              ),
              FilledButton(
                onPressed: () => _run('purchase', () async {
                  await Stamina.sendEvent('purchase', params: {'revenue': 9.99, 'currency': 'EUR'});
                  await Stamina.flush();
                  return 'événement envoyé';
                }),
                child: const Text('Envoyer un achat 9,99 €'),
              ),
              FilledButton(
                onPressed: () => _run('trackOnboardingStep', () => Stamina.trackOnboardingStep('choose_goal', step: 2)),
                child: const Text('Étape d\'onboarding'),
              ),
              FilledButton(
                onPressed: () => _run('deviceInfo', () async {
                  final info = await Stamina.deviceInfo();
                  final id = await Stamina.deviceUserId();
                  final v = await Stamina.nativeSdkVersion;
                  return 'device_user_id $id\nnatif $v\n${info.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
                }),
                child: const Text('Signaux collectés'),
              ),
              FilledButton(
                onPressed: () => _run('attribution', () async {
                  final a = await Stamina.refreshAttribution();
                  return a == null ? 'null' : '${a.status} ${a.source ?? ''} ${a.method ?? ''}';
                }),
                child: const Text('Attribution'),
              ),
              const SizedBox(height: 16),
              Expanded(child: SingleChildScrollView(child: SelectableText(_log, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)))),
            ],
          ),
        ),
      ),
    );
  }
}
