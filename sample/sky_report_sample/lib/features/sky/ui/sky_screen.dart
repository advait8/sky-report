/// The one screen.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sky_report/sky_report.dart';

import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../bloc/sky_bloc.dart';
import '../data/models/place.dart';
import 'widgets/alerts_list.dart';
import 'widgets/city_search_field.dart';
import 'widgets/current_card.dart';
import 'widgets/forecast_views.dart';
import 'widgets/message_view.dart';
import 'widgets/moon_card.dart';
import 'widgets/place_picker.dart';
import 'widgets/status_banner.dart';
import 'widgets/sun_card.dart';

/// Search for a city and see everything the package knows about it.
class SkyScreen extends StatelessWidget {
  /// Creates a [SkyScreen].
  const SkyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: <Widget>[
          BlocBuilder<SkyBloc, SkyState>(
            buildWhen: (SkyState a, SkyState b) =>
                (a is SkyLoaded) != (b is SkyLoaded),
            builder: (BuildContext context, SkyState state) {
              if (state is! SkyLoaded) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: l10n.refreshButton,
                onPressed: () =>
                    context.read<SkyBloc>().add(const ReportRefreshed()),
              );
            },
          ),
        ],
      ),
      // Every root scaffold gets a SafeArea; status bar and home
      // indicator heights are never hardcoded.
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Insets.l, Insets.s, Insets.l, Insets.s),
              child: BlocBuilder<SkyBloc, SkyState>(
                builder: (BuildContext context, SkyState state) {
                  final bloc = context.read<SkyBloc>();
                  return CitySearchField(
                    isBusy: state is SkySearching ||
                        state is SkyLoadingReport ||
                        (state is SkyLoaded && state.isRefreshing),
                    onSubmitted: (String query) =>
                        bloc.add(SearchSubmitted(query)),
                    onCleared: () => bloc.add(const SearchCleared()),
                  );
                },
              ),
            ),
            Expanded(
              child: BlocBuilder<SkyBloc, SkyState>(
                builder: (BuildContext context, SkyState state) =>
                    _Body(state: state),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final SkyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bloc = context.read<SkyBloc>();

    // Every state is handled explicitly. The switch is exhaustive over
    // the sealed hierarchy, so a new state cannot be forgotten here.
    return switch (state) {
      SkyInitial() => MessageView(
          icon: Icons.travel_explore,
          title: l10n.emptyTitle,
          body: l10n.emptyBody,
        ),
      SkySearching() => LoadingView(label: l10n.searchingLabel),
      SkyLoadingReport(:final Place place) =>
        LoadingView(label: '${l10n.loadingLabel} · ${place.label}'),
      SkyNoResults(:final String query) => MessageView(
          icon: Icons.search_off,
          title: l10n.noResultsTitle(query),
          body: l10n.noResultsBody,
        ),
      SkyPlaceOptions(:final List<Place> places) => PlacePicker(
          places: places,
          onSelected: (Place place) => bloc.add(PlaceSelected(place)),
        ),
      SkyFailure(:final SkyFailureKind kind, :final String message) =>
        MessageView(
          icon: kind == SkyFailureKind.offline
              ? Icons.wifi_off
              : Icons.error_outline,
          title: kind == SkyFailureKind.offline
              ? l10n.offlineTitle
              : l10n.errorTitle,
          body: kind == SkyFailureKind.offline ? l10n.offlineBody : message,
          actionLabel: l10n.retryButton,
          onAction: () => bloc.add(const ReportRefreshed()),
        ),
      SkyLoaded(:final SkyReport report, :final Place place) =>
        _ReportView(place: place, report: report),
    };
  }
}

class _ReportView extends StatelessWidget {
  const _ReportView({required this.place, required this.report});

  final Place place;
  final SkyReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = SkyFormat(
      report,
      locale: Localizations.localeOf(context).toLanguageTag(),
    );
    final weather = report.weather;

    return RefreshIndicator(
      onRefresh: () async =>
          context.read<SkyBloc>().add(const ReportRefreshed()),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
            Insets.l, Insets.s, Insets.l, Insets.xl),
        children: <Widget>[
          _Header(place: place, report: report),
          const SizedBox(height: Insets.l),

          WeatherStatusBanner(format: format),
          if (weather.status != WeatherStatus.fresh || weather.error != null)
            const SizedBox(height: Insets.l),

          // Sun and moon come first: they always have an answer.
          SunCard(format: format),
          const SizedBox(height: Insets.l),

          if (report.moon != null) ...<Widget>[
            MoonCard(format: format, moon: report.moon!),
            const SizedBox(height: Insets.l),
          ],

          if (weather.current != null) ...<Widget>[
            CurrentCard(format: format, conditions: weather.current!),
            const SizedBox(height: Insets.l),
          ],

          if (weather.hourly.isNotEmpty) ...<Widget>[
            HourlyStrip(format: format, periods: weather.hourly),
            const SizedBox(height: Insets.l),
          ],

          if (weather.daily.isNotEmpty) ...<Widget>[
            DailyList(format: format, periods: weather.daily),
            const SizedBox(height: Insets.l),
          ],

          // Rendered even when empty: "no active alerts" is a useful
          // answer, and its absence would be ambiguous.
          if (weather.status != WeatherStatus.unavailable) ...<Widget>[
            AlertsList(format: format, alerts: weather.alerts),
            const SizedBox(height: Insets.l),
          ],

          Text(
            l10n.attribution,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.place, required this.report});

  final Place place;
  final SkyReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = SkyFormat(
      report,
      locale: Localizations.localeOf(context).toLanguageTag(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(place.qualifiedLabel, style: theme.textTheme.headlineSmall),
        const SizedBox(height: Insets.xs),
        Text(
          // Naming the zone matters: the times below are the town's, not
          // the phone's, and Alaska alone spans two of them.
          '${l10n.timeZoneLabel(report.timeZone)} · '
          '${format.time(report.generatedAt)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
