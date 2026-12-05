/// Disambiguation list when a name matches several places.
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/models/place.dart';

/// Lets the user choose between places with the same name.
///
/// "Fairbanks" is a city in Alaska, a town in Wisconsin and a hamlet in
/// Oregon; guessing on the user's behalf gets it wrong most of the time.
class PlacePicker extends StatelessWidget {
  /// Creates a [PlacePicker].
  const PlacePicker({
    required this.places,
    required this.onSelected,
    super.key,
  });

  /// The candidates, best match first.
  final List<Place> places;

  /// Called with the chosen place.
  final ValueChanged<Place> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Insets.l, Insets.s, Insets.l, Insets.xl),
      children: <Widget>[
        Text(l10n.pickPlaceTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: Insets.xs),
        Text(
          l10n.pickPlaceBody(places.length),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Insets.m),
        for (final place in places)
          Card(
            margin: const EdgeInsets.only(bottom: Insets.s),
            child: ListTile(
              // ListTile is already at least 48dp tall, which satisfies
              // the minimum touch target on both platforms.
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Insets.l),
              ),
              leading: const ExcludeSemantics(
                child: Icon(Icons.place_outlined),
              ),
              title: Text(place.qualifiedLabel),
              subtitle: place.kind == null ? null : Text(place.kind!),
              trailing: const ExcludeSemantics(
                child: Icon(Icons.chevron_right),
              ),
              onTap: () => onSelected(place),
            ),
          ),
      ],
    );
  }
}
