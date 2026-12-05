/// The city input.
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';

/// Text field for entering a city name.
class CitySearchField extends StatefulWidget {
  /// Creates a [CitySearchField].
  const CitySearchField({
    required this.onSubmitted,
    required this.onCleared,
    this.isBusy = false,
    super.key,
  });

  /// Called when the user submits a non-empty query.
  final ValueChanged<String> onSubmitted;

  /// Called when the user empties the field.
  final VoidCallback onCleared;

  /// Whether a request is in flight, shown as a spinner in the field.
  final bool isBusy;

  @override
  State<CitySearchField> createState() => _CitySearchFieldState();
}

class _CitySearchFieldState extends State<CitySearchField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    _focusNode.unfocus();
    widget.onSubmitted(query);
  }

  void _clear() {
    _controller.clear();
    widget.onCleared();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasText = _controller.text.trim().isNotEmpty;

    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      textCapitalization: TextCapitalization.words,
      onSubmitted: (_) => _submit(),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        // The visible hint is not announced as a label, so set one.
        labelText: null,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _buildSuffix(context, l10n, hasText),
      ),
    );
  }

  Widget? _buildSuffix(
    BuildContext context,
    AppLocalizations l10n,
    bool hasText,
  ) {
    if (widget.isBusy) {
      return const Padding(
        padding: EdgeInsets.all(Insets.m),
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (!hasText) return null;
    return IconButton(
      icon: const Icon(Icons.clear),
      tooltip: l10n.clearButton,
      onPressed: _clear,
      // Keeps the tap target at the 48dp both platforms require.
      constraints: const BoxConstraints(
        minWidth: Insets.minTouchTarget,
        minHeight: Insets.minTouchTarget,
      ),
    );
  }
}
