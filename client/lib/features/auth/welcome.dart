import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../data/admin_rooms_repository.dart';
import '../../data/admin_users_repository.dart';
import '../../data/api_guest_repository.dart';
import '../../data/hotel_api.dart';
import '../../data/realtime/hotel_realtime.dart';
import '../../data/reservations_repository.dart';
import '../rooms/catalog.dart';
import 'account.dart';
import 'landscape.dart';
import 'session.dart';
import '../../dashboard.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key, this.session, this.apiBase});
  final Uri? apiBase;

  /// Sesja Keycloaka. Bez niej ekran działa w trybie demonstracyjnym (formularz i konta testowe).
  final AuthSession? session;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late final catalog = RoomCatalog.demo(DateTime.now());
  final auth = DemoAuth();
  final name = TextEditingController();
  bool registering = false;
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.session != null) {
      // Po odświeżeniu strony / ponownym uruchomieniu wracamy do zapisanej sesji.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => runSession((s) => s.restore()),
      );
    }
  }

  Future<void> openDashboard(Account account) async {
    final session = widget.session!;
    final base = widget.apiBase ?? AppConfig.fromEnvironment(Uri.base).apiBase;
    final realtime = HotelRealtime(base, session.accessToken);
    final client = http.Client();
    try {
      final guest = account.role == Role.guest
          ? ApiGuestRepository(base, client, session.accessToken)
          : null;
      final adminApi = account.role == Role.admin
          ? HotelApi(base, client, session.accessToken)
          : null;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => Dashboard(
            account,
            catalog,
            guest: guest,
            updates: realtime.events,
            adminRooms: adminApi == null
                ? null
                : ApiAdminRoomsRepository(adminApi),
            adminUsers: adminApi == null
                ? null
                : ApiAdminUsersRepository(adminApi),
            adminReservations: adminApi == null
                ? null
                : ApiReservationsRepository.admin(adminApi),
          ),
        ),
      );
    } finally {
      realtime.close();
      client.close();
    }
    await session.logout();
  }

  Future<void> runSession(
    Future<Account?> Function(AuthSession session) action,
  ) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final account = await action(widget.session!);
      if (!mounted) return;
      setState(() => busy = false);
      if (account != null) await openDashboard(account);
    } on MissingRoleException catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = e.toString();
      });
    } catch (e) {
      debugPrint('Logowanie przez Keycloak nie powiodło się: $e');
      if (!mounted) return;
      setState(() {
        busy = false;
        error =
            'Nie udało się połączyć z serwerem logowania. Spróbuj ponownie.';
      });
    }
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void switchMode() {
    FocusScope.of(context).unfocus();
    formKey.currentState!.reset();
    name.clear();
    password.clear();
    setState(() {
      registering = !registering;
      hidden = true;
      error = null;
    });
  }

  void submit() {
    if (!formKey.currentState!.validate()) return;
    if (registering) {
      final address = email.text.trim();
      if (!auth.register(name.text, address, password.text)) {
        setState(() => error = 'Konto z tym adresem już istnieje.');
        return;
      }
      switchMode();
      email.text = address;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konto utworzone. Zaloguj się.')),
      );
      return;
    }
    final account = auth.login(email.text, password.text);
    if (account == null) {
      setState(() => error = 'Nieprawidłowy e-mail lub hasło.');
      return;
    }
    FocusScope.of(context).unfocus();
    formKey.currentState!.reset();
    setState(() {
      hidden = true;
      error = null;
    });
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Dashboard(account, catalog, auth: auth),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    if (widget.session != null) return layout(keycloakPanel(primary));
    final form = Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 450),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Form(
            key: formKey,
            onChanged: () {
              if (error != null) setState(() => error = null);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'TRYB DEMONSTRACYJNY',
                  style: TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  registering ? 'Załóż konto' : 'Witaj ponownie',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 38,
                    color: primary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  registering
                      ? 'Konto gościa działa do restartu aplikacji. Użyj danych testowych.'
                      : 'Zaloguj się do swojego konta.',
                  style: const TextStyle(
                    color: Color(0xff606c68),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 28),
                if (registering) ...[
                  TextFormField(
                    controller: name,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Imię i nazwisko',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Podaj imię i nazwisko.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                ],
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Adres e-mail',
                    prefixIcon: Icon(Icons.mail_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Wpisz poprawny adres e-mail.',
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: password,
                  obscureText: hidden,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: registering
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onFieldSubmitted: registering ? null : (_) => submit(),
                  decoration: InputDecoration(
                    labelText: 'Hasło',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Pokaż hasło' : 'Ukryj hasło',
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => hidden = !hidden),
                    ),
                  ),
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Wpisz hasło.' : null,
                ),
                if (registering) ...[
                  const SizedBox(height: 20),
                  TextFormField(
                    obscureText: hidden,
                    autocorrect: false,
                    enableSuggestions: false,
                    onFieldSubmitted: (_) => submit(),
                    decoration: const InputDecoration(
                      labelText: 'Powtórz hasło',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v == password.text
                        ? null
                        : 'Hasła muszą być takie same.',
                  ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        registering ? 'Utwórz konto' : 'Zaloguj się',
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.arrow_forward, size: 20),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: switchMode,
                  child: Text(
                    registering
                        ? 'Wróć do logowania'
                        : 'Nie masz konta? Zarejestruj się',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return layout(form);
  }

  Widget keycloakPanel(Color primary) => Center(
    child: SingleChildScrollView(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 450),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'HOTEL PANORAMA',
              style: TextStyle(
                color: primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Witaj',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 38,
                color: primary,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Logowanie i zakładanie konta odbywa się na bezpiecznej stronie hotelu.',
              style: TextStyle(color: Color(0xff606c68), fontSize: 15),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: busy ? null : () => runSession((s) => s.login()),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: busy
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Zaloguj się', style: TextStyle(fontSize: 16)),
                        SizedBox(width: 12),
                        Icon(Icons.arrow_forward, size: 20),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy ? null : () => runSession((s) => s.register()),
              child: const Text('Nie masz konta? Zarejestruj się'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget layout(Widget panel) {
    final form = panel;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, size) {
            if (size.maxWidth >= 800) {
              return Row(
                children: [
                  const Expanded(child: Landscape()),
                  Expanded(child: form),
                ],
              );
            }
            return Column(
              children: [
                SizedBox(
                  height: size.maxHeight * .24,
                  child: const Landscape(),
                ),
                Expanded(child: form),
              ],
            );
          },
        ),
      ),
    );
  }
}
