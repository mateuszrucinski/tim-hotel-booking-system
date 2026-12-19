import 'package:material_ui/material_ui.dart';

import 'app/config.dart';
import 'features/auth/keycloak_session.dart';
import 'features/auth/session.dart';
import 'features/auth/welcome.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(Uri.base);
  final session = config.authMode == AuthMode.keycloak
      ? KeycloakSession(config)
      : null;
  runApp(HotelApp(session: session, apiBase: config.apiBase));
}

class HotelApp extends StatelessWidget {
  const HotelApp({super.key, this.session, this.apiBase});
  final Uri? apiBase;

  /// Sesja Keycloaka; `null` oznacza tryb demonstracyjny.
  final AuthSession? session;

  @override
  Widget build(BuildContext context) => MaterialApp(
    locale: const Locale('pl'),
    supportedLocales: const [Locale('pl')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    title: 'Hotel Panorama',
    theme: ThemeData(
      scaffoldBackgroundColor: const Color(0xfffaf9f5),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff17584e))
          .copyWith(primary: const Color(0xff154e46)),
    ),
    home: Welcome(session: session, apiBase: apiBase),
  );
}
