/// NWS condition icon.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// A cached NWS icon at a fixed size.
///
/// Always sized explicitly and always given a placeholder, so the layout
/// does not jump when the image resolves and a slow network does not
/// leave a hole.
class NwsIcon extends StatelessWidget {
  /// Creates an [NwsIcon].
  const NwsIcon({
    required this.url,
    this.size = 48,
    super.key,
  });

  /// Icon URL from NWS, or null.
  final String? url;

  /// Width and height in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = _Fallback(size: size);
    if (url == null) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 6),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        // Decorative: the text description beside it carries the meaning.
        placeholder: (BuildContext context, String _) => fallback,
        errorWidget: (BuildContext context, String _, Object __) => fallback,
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(size / 6),
      ),
      child: Icon(
        Icons.cloud_outlined,
        size: size / 2,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
