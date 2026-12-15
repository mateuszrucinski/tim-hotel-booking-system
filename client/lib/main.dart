import 'package:material_ui/material_ui.dart';

import 'features/auth/welcome.dart';

void main() => runApp(const HotelApp());

class HotelApp extends StatelessWidget {
  const HotelApp({super.key});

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
    home: const Welcome(),
  );
}
