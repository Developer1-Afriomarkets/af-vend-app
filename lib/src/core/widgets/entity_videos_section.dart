import 'dart:io';
import 'package:adaptive_dialog/adaptive_dialog.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flex_expansion_tile/flex_expansion_tile.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:medusa_admin/src/core/constants/colors.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/extensions/text_style_extension.dart';
import 'package:medusa_admin/src/core/services/media_pipeline_service.dart';
import 'package:url_launcher/url_launcher.dart';

class EntityVideosSection extends StatefulWidget {
  const EntityVideosSection({
    super.key,
    required this.entityType,
    required this.entityId,
    this.title = 'Videos & Reels',
    this.subtitle = 'Upload MP4, MOV, or WebM clips directly to Afriomarkets video CDN.',
    this.maxVideos = 5,
    this.initiallyExpanded = false,
  });

  final String entityType;
  final String entityId;
  final String title;
  final String subtitle;
  final int maxVideos;
  final bool initiallyExpanded;

  @override
  State<EntityVideosSection> createState() => _EntityVideosSectionState();
}

class _EntityVideosSectionState extends State<EntityVideosSection> {
  final ImagePicker _picker = ImagePicker();
  List<PlatformMediaAsset> _assets = [];
  bool _loading = true;
  bool _uploading = false;
  double _progress = 0;
  String _stage = '';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant EntityVideosSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entityId != widget.entityId ||
        oldWidget.entityType != widget.entityType) {
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.entityId.isEmpty) {
      setState(() {
        _assets = [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await MediaPipelineService.fetchVideos(
        entityType: widget.entityType,
        entityId: widget.entityId,
      );
      if (mounted) {
        setState(() => _assets = list);
      }
    } catch (e) {
      debugPrint('Failed to load videos: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUpload() async {
    if (_uploading) return;
    if (_assets.length >= widget.maxVideos) {
      context.showSnackBar(
        'Maximum of ${widget.maxVideos} videos reached. Delete one to add another.',
      );
      return;
    }

    final source = await showModalActionSheet<ImageSource>(
      context: context,
      title: 'Upload Video',
      message: 'Pick an existing video or record a quick clip (up to 90s).',
      actions: const [
        SheetAction(
          icon: Icons.video_library_outlined,
          label: 'Choose from Gallery',
          key: ImageSource.gallery,
        ),
        SheetAction(
          icon: Icons.videocam_outlined,
          label: 'Record New Video',
          key: ImageSource.camera,
        ),
      ],
    );
    if (source == null || !mounted) return;

    final XFile? picked = await _picker.pickVideo(
      source: source,
      maxDuration: const Duration(seconds: 90),
    );
    if (picked == null || !mounted) return;

    final file = File(picked.path);
    setState(() {
      _uploading = true;
      _progress = 0.05;
      _stage = 'Preparing upload...';
    });

    try {
      final uploaded = await MediaPipelineService.uploadVideo(
        file: file,
        entityType: widget.entityType,
        entityId: widget.entityId,
        onStage: (s) {
          if (mounted) setState(() => _stage = s);
        },
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _assets = [uploaded, ..._assets];
      });
      context.showSnackBar('Video uploaded and synced!');
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Video upload failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _progress = 0;
          _stage = '';
        });
      }
    }
  }

  Future<void> _toggleFeatured(PlatformMediaAsset asset) async {
    setState(() => _busyId = asset.id);
    try {
      final updated = await MediaPipelineService.updateVideo(
        asset.id,
        isFeatured: !asset.isFeatured,
      );
      if (updated != null && mounted) {
        await _load();
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Could not update video: $e');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _deleteVideo(PlatformMediaAsset asset) async {
    final confirm = await showOkCancelAlertDialog(
      context: context,
      title: 'Delete video?',
      message:
          'This removes "${asset.title ?? asset.originalFilename ?? 'video'}" from storage and the customer storefront.',
      okLabel: 'Delete',
      isDestructiveAction: true,
    );
    if (confirm != OkCancelResult.ok || !mounted) return;

    setState(() => _busyId = asset.id);
    try {
      final ok = await MediaPipelineService.deleteVideo(asset.id);
      if (ok && mounted) {
        setState(() => _assets.removeWhere((x) => x.id == asset.id));
        context.showSnackBar('Video deleted.');
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Delete failed: $e');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openPreview(PlatformMediaAsset asset) async {
    final url = asset.bestPlayableUrl;
    if (url == null || url.isEmpty) {
      context.showSnackBar('Video is still processing.');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final smallTextStyle = context.bodySmall;
    const manatee = ColorManager.manatee;

    return FlexExpansionTile(
      maintainState: true,
      initiallyExpanded: widget.initiallyExpanded,
      controlAffinity: ListTileControlAffinity.leading,
      title: Row(
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.bodyLarge),
          if (_assets.isNotEmpty) ...[
            const Gap(8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_assets.length}/${widget.maxVideos}',
                style: smallTextStyle?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
      trailing: TextButton.icon(
        onPressed: _uploading ? null : _pickAndUpload,
        icon: const Icon(LucideIcons.video, size: 16),
        label: Text(_uploading ? 'Uploading...' : 'Upload'),
      ),
      childPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.subtitle,
            style: smallTextStyle?.copyWith(color: manatee),
          ),
          const Gap(10),
          if (_uploading) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _stage,
                          style: smallTextStyle?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${(_progress * 100).round()}%',
                        style: smallTextStyle?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const Gap(8),
                  LinearProgressIndicator(value: _progress > 0 ? _progress : null),
                ],
              ),
            ),
            const Gap(10),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_assets.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(LucideIcons.film, size: 28, color: manatee),
                  const Gap(6),
                  Text(
                    'No videos uploaded yet',
                    style: smallTextStyle?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const Gap(2),
                  Text(
                    'Tap Upload to add a short MP4/MOV video.',
                    style: smallTextStyle?.copyWith(color: manatee),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            Column(
              children: _assets.map((asset) {
                final isBusy = _busyId == asset.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: asset.isFeatured
                          ? Colors.amber.withValues(alpha: 0.6)
                          : Theme.of(context).dividerColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openPreview(asset),
                        child: Container(
                          width: 68,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (asset.thumbnailUrl != null &&
                                  asset.thumbnailUrl!.isNotEmpty)
                                CachedNetworkImage(
                                  imageUrl: asset.thumbnailUrl!,
                                  fit: BoxFit.cover,
                                ),
                              const Center(
                                child: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: Colors.white,
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    size: 18,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asset.title?.isNotEmpty == true
                                  ? asset.title!
                                  : (asset.originalFilename ?? 'Uploaded Video'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Gap(2),
                            Text(
                              [
                                MediaPipelineService.formatProvider(asset.provider),
                                asset.status.toUpperCase(),
                                if (asset.sizeBytes != null)
                                  MediaPipelineService.formatBytes(asset.sizeBytes),
                              ].where((s) => s.isNotEmpty).join(' · '),
                              style: smallTextStyle?.copyWith(
                                color: manatee,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: asset.isFeatured ? 'Featured video' : 'Set as featured',
                        onPressed: isBusy ? null : () => _toggleFeatured(asset),
                        icon: Icon(
                          asset.isFeatured ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: asset.isFeatured ? Colors.amber : manatee,
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete video',
                        onPressed: isBusy ? null : () => _deleteVideo(asset),
                        icon: isBusy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
