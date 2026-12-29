import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/feeding_completion_model.dart';

class FeedingCompletionForm extends StatefulWidget {
  const FeedingCompletionForm({super.key, required this.onSubmit});

  final Future<Result<FeedingCompletionView>> Function(
    String notes,
    List<FeedingCompletionPhoto> photos,
  )
  onSubmit;

  @override
  State<FeedingCompletionForm> createState() => _FeedingCompletionFormState();
}

class _FeedingCompletionFormState extends State<FeedingCompletionForm> {
  static const int _maximumPhotoCount = 5;
  static const int _maximumPhotoBytes = 4 * 1024 * 1024;
  final TextEditingController _notesController = TextEditingController();
  final List<FeedingCompletionPhoto> _photos = [];
  bool _isSelectingPhotos = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.spacingMd,
        AppConstants.spacingMd,
        AppConstants.spacingMd,
        MediaQuery.viewInsetsOf(context).bottom + AppConstants.spacingMd,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Complete feeding activity',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              'The completion time is recorded when you submit this report.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppConstants.spacingMd),
            TextField(
              controller: _notesController,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Feeding notes (optional)',
                hintText: 'Record food provided or anything to follow up on.',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton.icon(
              onPressed:
                  _isSelectingPhotos ||
                      _isSubmitting ||
                      _photos.length >= _maximumPhotoCount
                  ? null
                  : _selectPhotos,
              icon: _isSelectingPhotos
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_a_photo_outlined),
              label: Text('Add photos (${_photos.length}/$_maximumPhotoCount)'),
            ),
            if (_photos.isNotEmpty) ...[
              const SizedBox(height: AppConstants.spacingSm),
              Wrap(
                spacing: AppConstants.spacingSm,
                runSpacing: AppConstants.spacingSm,
                children: [
                  for (var index = 0; index < _photos.length; index++)
                    _PhotoPreview(
                      photo: _photos[index],
                      onRemove: () => setState(() => _photos.removeAt(index)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton.icon(
              onPressed: _isSubmitting || _isSelectingPhotos ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Submit completion'),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _selectPhotos() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _isSelectingPhotos = true);
    try {
      final picker = ImagePicker();
      final remaining = _maximumPhotoCount - _photos.length;
      final List<XFile> images;
      if (source == ImageSource.gallery) {
        images = await picker.pickMultiImage(
          maxWidth: 1400,
          maxHeight: 1400,
          imageQuality: 80,
        );
      } else {
        final image = await picker.pickImage(
          source: source,
          maxWidth: 1400,
          maxHeight: 1400,
          imageQuality: 80,
        );
        images = image == null ? const [] : [image];
      }
      if (images.length > remaining && mounted) {
        _showMessage('You can attach up to five photos.');
      }
      final selected = images.take(remaining);
      final newPhotos = <FeedingCompletionPhoto>[];
      for (final image in selected) {
        final bytes = await image.readAsBytes();
        if (bytes.isEmpty || bytes.length > _maximumPhotoBytes) {
          _showMessage('${image.name} must be a non-empty image up to 4 MB.');
          continue;
        }
        newPhotos.add(
          FeedingCompletionPhoto(
            fileName: image.name,
            mimeType: _mimeType(image.name),
            bytes: Uint8List.fromList(bytes),
          ),
        );
      }
      if (mounted && newPhotos.isNotEmpty) {
        setState(() => _photos.addAll(newPhotos));
      }
    } on PlatformException {
      _showMessage('Unable to open or read the selected photo.');
    } on Exception {
      _showMessage('Unable to read the selected photo.');
    } finally {
      if (mounted) setState(() => _isSelectingPhotos = false);
    }
  }

  String _mimeType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      _ => 'image/$extension',
    };
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    final result = await widget.onSubmit(
      _notesController.text,
      List.unmodifiable(_photos),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    switch (result) {
      case Success<FeedingCompletionView>():
        Navigator.of(context).pop(true);
      case Failure<FeedingCompletionView>(:final error):
        _showMessage(error.message);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photo, required this.onRemove});

  final FeedingCompletionPhoto photo;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        child: Image.memory(
          photo.bytes,
          width: 82,
          height: 82,
          fit: BoxFit.cover,
          semanticLabel: photo.fileName,
        ),
      ),
      Positioned(
        right: 2,
        top: 2,
        child: IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Remove ${photo.fileName}',
          onPressed: onRemove,
          icon: const Icon(Icons.close_rounded, size: 16),
        ),
      ),
    ],
  );
}
