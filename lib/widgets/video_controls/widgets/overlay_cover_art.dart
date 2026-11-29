import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../media/ids.dart';
import '../../../media/media_item.dart';
import '../../../media/media_kind.dart';
import '../../../providers/multi_server_provider.dart';
import '../../../services/settings_service.dart';
import '../../../theme/app_skin.dart';
import '../../optimized_media_image.dart';

/// Poster cover art displayed on the video player OSD and Now Playing info card.
///
/// Controlled by [SettingsService.overlayCoverArtSize] (`off`, `small`, `medium`, `large`).
class OverlayCoverArt extends StatelessWidget {
  final MediaItem metadata;
  final String? serverId;
  final OverlayCoverArtSize size;
  final AppSkinSpec skinSpec;
  final EdgeInsetsGeometry? margin;

  const OverlayCoverArt({
    super.key,
    required this.metadata,
    this.serverId,
    required this.size,
    required this.skinSpec,
    this.margin,
  });

  String? _resolvePosterPath() {
    if (metadata.kind == MediaKind.episode) {
      return metadata.parentThumbPath ?? metadata.grandparentThumbPath ?? metadata.thumbPath;
    }
    return metadata.thumbPath ?? metadata.parentThumbPath ?? metadata.grandparentThumbPath;
  }

  @override
  Widget build(BuildContext context) {
    if (size == OverlayCoverArtSize.off) return const SizedBox.shrink();
    final imagePath = _resolvePosterPath();
    if (imagePath == null || imagePath.isEmpty) return const SizedBox.shrink();

    final effectiveServerId = serverId ?? metadata.serverId;
    final multiServer = context.read<MultiServerProvider?>();
    final client = effectiveServerId != null ? multiServer?.serverManager.getClient(ServerId(effectiveServerId)) : null;
    if (client == null && !imagePath.startsWith('http://') && !imagePath.startsWith('https://')) {
      return const SizedBox.shrink();
    }

    final radius = (skinSpec.panelRadius * 0.55).clamp(8.0, 14.0);
    return Container(
      margin: margin,
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: skinSpec.osdBorderColor ?? Colors.white.withValues(alpha: 0.22), width: 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 0.5),
        child: OptimizedMediaImage.poster(
          client: client,
          imagePath: imagePath,
          width: size.width,
          height: size.height,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
