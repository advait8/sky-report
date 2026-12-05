/// App shell: theming, localisation and routing.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/theme.dart';
import 'features/sky/bloc/sky_bloc.dart';
import 'features/sky/data/geocoding_repository.dart';
import 'features/sky/data/sky_repository.dart';
import 'features/sky/ui/sky_screen.dart';
import 'l10n/app_localizations.dart';

/// Route names, so no path string is typed twice.
abstract final class Routes {
  /// The single screen.
  static const String home = 'home';
}

/// The application.
class SkyReportApp extends StatefulWidget {
  /// Creates a [SkyReportApp].
  const SkyReportApp({
    required this.geocoding,
    required this.sky,
    this.initialQuery,
    super.key,
  });

  /// Place lookup.
  final GeocodingRepository geocoding;

  /// Report lookup.
  final SkyRepository sky;

  /// A city to search for on launch, instead of starting empty.
  ///
  /// Supplied with `--dart-define=CITY=Fairbanks`. Exists so a demo or a
  /// screenshot run lands on the same screen every time without anyone
  /// having to type into a simulator.
  final String? initialQuery;

  @override
  State<SkyReportApp> createState() => _SkyReportAppState();
}

class _SkyReportAppState extends State<SkyReportApp> {
  late final GoRouter _router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        name: Routes.home,
        builder: (BuildContext context, GoRouterState state) =>
            const SkyScreen(),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: <RepositoryProvider<dynamic>>[
        RepositoryProvider<GeocodingRepository>.value(value: widget.geocoding),
        RepositoryProvider<SkyRepository>.value(value: widget.sky),
      ],
      child: BlocProvider<SkyBloc>(
        create: (BuildContext context) {
          final bloc = SkyBloc(
            geocoding: widget.geocoding,
            sky: widget.sky,
          );
          final query = widget.initialQuery;
          if (query != null && query.isNotEmpty) {
            bloc.add(SearchSubmitted(query));
          }
          return bloc;
        },
        child: MaterialApp.router(
          onGenerateTitle: (BuildContext context) =>
              AppLocalizations.of(context).appTitle,
          theme: SkyTheme.light(),
          darkTheme: SkyTheme.dark(),
          // Follows the system setting, so both themes are real from the
          // first screen rather than a later retrofit.
          themeMode: ThemeMode.system,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}
