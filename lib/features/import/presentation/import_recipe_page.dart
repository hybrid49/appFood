import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/data/recipe_image_store.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/local_video_player.dart';
import '../../../shared/widgets/recipe_image.dart';
import '../data/imported_recipe_draft.dart';
import 'import_recipe_controller.dart';

class ImportRecipePage extends ConsumerStatefulWidget {
  const ImportRecipePage({super.key});

  @override
  ConsumerState<ImportRecipePage> createState() => _ImportRecipePageState();
}

class _ImportRecipePageState extends ConsumerState<ImportRecipePage> {
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _timeCtrl = TextEditingController(text: '30');
  final _servingsCtrl = TextEditingController(text: '2');
  final _ingredientCtrls = <TextEditingController>[TextEditingController()];
  final _stepCtrls = <TextEditingController>[TextEditingController()];

  String? _coverPath;
  String? _videoPath;
  bool _vegetarian = true;
  bool _vegan = false;
  bool _hydrated = false;
  final _picker = ImagePicker();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _timeCtrl.dispose();
    _servingsCtrl.dispose();
    for (final c in _ingredientCtrls) {
      c.dispose();
    }
    for (final c in _stepCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrate(ImportedRecipeDraft draft) {
    _titleCtrl.text = draft.title;
    _descriptionCtrl.text = draft.description ?? '';
    _coverPath = draft.imagePath;
    _videoPath = draft.videoPath;
    _hydrated = true;
  }

  Future<String?> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return null;
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    return RecipeImageStore.instance.persist(file.path);
  }

  Future<void> _save({bool forceDuplicate = false}) async {
    final importState = ref.read(importRecipeProvider);
    final draft = importState.draft;
    if (draft == null) return;

    final title = _titleCtrl.text.trim().isEmpty
        ? 'Recette Instagram'
        : _titleCtrl.text.trim();

    final ingredients = _ingredientCtrls
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => RecipeIngredient(name: t, original: t))
        .toList();

    final steps = <RecipeStep>[];
    var n = 1;
    for (final ctrl in _stepCtrls) {
      final text = ctrl.text.trim();
      if (text.isEmpty) continue;
      steps.add(RecipeStep(number: n, step: text));
      n++;
    }

    final saved = await ref.read(importRecipeProvider.notifier).save(
          draft: draft,
          title: title,
          description: _descriptionCtrl.text.trim().isEmpty
              ? null
              : _descriptionCtrl.text.trim(),
          imagePath: _coverPath,
          videoPath: _videoPath,
          ingredients: ingredients,
          steps: steps,
          vegetarian: _vegetarian,
          vegan: _vegan,
          readyInMinutes: int.tryParse(_timeCtrl.text.trim()),
          servings: int.tryParse(_servingsCtrl.text.trim()) ?? 2,
          forceDuplicate: forceDuplicate,
        );

    if (!mounted) return;

    final duplicate = ref.read(importRecipeProvider).duplicate;
    if (saved == null && duplicate != null) {
      await _showDuplicateDialog(duplicate);
      return;
    }

    if (saved != null) {
      context.go('/recipe/${saved.id}');
    }
  }

  Future<void> _showDuplicateDialog(
    RecipeSummary existing,
  ) async {
    final action = await showDialog<_DuplicateAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cette recette a déjà été importée.'),
        content: Text(
          existing.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DuplicateAction.cancel),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DuplicateAction.importAnyway),
            child: const Text('Importer quand même'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _DuplicateAction.open),
            child: const Text('Ouvrir la recette'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    ref.read(importRecipeProvider.notifier).clearDuplicate();

    switch (action) {
      case _DuplicateAction.open:
        context.go('/recipe/${existing.id}');
      case _DuplicateAction.importAnyway:
        await _save(forceDuplicate: true);
      case _DuplicateAction.cancel:
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final importState = ref.watch(importRecipeProvider);
    final theme = Theme.of(context);
    final draft = importState.draft;

    if (draft != null) {
      if (!_hydrated) {
        _hydrate(draft);
      } else if (_descriptionCtrl.text.trim().isEmpty &&
          (draft.description ?? '').trim().isNotEmpty) {
        _descriptionCtrl.text = draft.description!;
        if (draft.title.isNotEmpty) _titleCtrl.text = draft.title;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Importer une recette'),
        actions: [
          if (importState.status == ImportRecipeStatus.ready ||
              importState.status == ImportRecipeStatus.saving)
            TextButton(
              onPressed: importState.status == ImportRecipeStatus.saving
                  ? null
                  : () => _save(),
              child: importState.status == ImportRecipeStatus.saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enregistrer'),
            ),
        ],
      ),
      body: _buildBody(theme, importState),
    );
  }

  Widget _buildBody(ThemeData theme, ImportRecipeState importState) {
    switch (importState.status) {
      case ImportRecipeStatus.idle:
      case ImportRecipeStatus.receiving:
      case ImportRecipeStatus.processing:
        return _StatusPane(
          message: importState.message ?? 'Réception du Reel...',
        );
      case ImportRecipeStatus.error:
        return _StatusPane(
          message: importState.errorMessage ??
              'Le contenu partagé ne semble pas être un Reel Instagram.',
          isError: true,
          onClose: () => context.pop(),
        );
      case ImportRecipeStatus.success:
      case ImportRecipeStatus.saving:
      case ImportRecipeStatus.ready:
        final draft = importState.draft;
        if (draft == null) {
          return _StatusPane(
            message: importState.errorMessage ??
                'Le contenu partagé ne semble pas être un Reel Instagram.',
            isError: true,
            onClose: () => context.pop(),
          );
        }
        return _buildForm(theme, importState, draft);
    }
  }

  Widget _buildForm(
    ThemeData theme,
    ImportRecipeState importState,
    ImportedRecipeDraft draft,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        if (importState.message != null) ...[
          _MessageBanner(
            text: importState.message!,
            warning: !draft.hasVideo,
          ),
          const SizedBox(height: 16),
        ],
        _MediaPreview(
          imagePath: _coverPath,
          videoPath: _videoPath,
          onPickImage: () async {
            final path = await _pickImage();
            if (path != null) setState(() => _coverPath = path);
          },
          onClearImage: () => setState(() => _coverPath = null),
        ),
        const SizedBox(height: 20),
        Text('Source', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  draft.sourceType.label,
                  style: theme.textTheme.titleMedium,
                ),
                if (draft.sourceUrl != null) ...[
                  const SizedBox(height: 6),
                  SelectableText(
                    draft.sourceUrl!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (draft.sourceAuthor != null &&
                    draft.sourceAuthor!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '@${draft.sourceAuthor}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (!draft.isReel) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Ce lien n’est pas identifié comme un Reel.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Vidéo', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        if (draft.hasVideo && _videoPath != null)
          LocalVideoPlayer(path: _videoPath!)
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                draft.videoCopyFailed
                    ? 'Impossible de récupérer la vidéo, mais le lien Instagram a bien été récupéré.'
                    : 'Vidéo non disponible depuis le partage Instagram',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        const SizedBox(height: 20),
        TextField(
          controller: _titleCtrl,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Titre',
            hintText: 'Recette Instagram',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descriptionCtrl,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Description',
            hintText: 'Caption du Reel, si elle a pu être récupérée',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _timeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Minutes',
                  prefixIcon: Icon(Icons.schedule),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _servingsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Portions',
                  prefixIcon: Icon(Icons.restaurant),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Végétarien'),
              selected: _vegetarian && !_vegan,
              onSelected: (_) => setState(() {
                _vegetarian = true;
                _vegan = false;
              }),
            ),
            FilterChip(
              label: const Text('Végan'),
              selected: _vegan,
              onSelected: (v) => setState(() {
                _vegan = v;
                if (v) _vegetarian = true;
              }),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text('Ingrédients', style: theme.textTheme.headlineSmall),
        Text(
          'Aucun ingrédient n’est extrait automatiquement.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ...List.generate(_ingredientCtrls.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ingredientCtrls[i],
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Ingrédient ${i + 1}',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _ingredientCtrls.length <= 1
                      ? null
                      : () => setState(() {
                            _ingredientCtrls.removeAt(i).dispose();
                          }),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: () => setState(
            () => _ingredientCtrls.add(TextEditingController()),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Ajouter un ingrédient'),
        ),
        const SizedBox(height: 28),
        Text('Étapes', style: theme.textTheme.headlineSmall),
        Text(
          'Aucune étape n’est extraite automatiquement.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        ...List.generate(_stepCtrls.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stepCtrls[i],
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Étape ${i + 1}',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _stepCtrls.length <= 1
                      ? null
                      : () => setState(() {
                            _stepCtrls.removeAt(i).dispose();
                          }),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: () => setState(
            () => _stepCtrls.add(TextEditingController()),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Ajouter une étape'),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: importState.status == ImportRecipeStatus.saving
              ? null
              : () => _save(),
          child: const Text('Enregistrer'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () {
            ref.read(importRecipeProvider.notifier).reset();
            context.pop();
          },
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}

enum _DuplicateAction { open, importAnyway, cancel }

class _StatusPane extends StatelessWidget {
  const _StatusPane({
    required this.message,
    this.isError = false,
    this.onClose,
  });

  final String message;
  final bool isError;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isError) const CircularProgressIndicator(),
            if (isError)
              Icon(
                Icons.link_off,
                size: 48,
                color: theme.colorScheme.error,
              ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (onClose != null) ...[
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: onClose,
                child: const Text('Annuler'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.text, required this.warning});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: warning
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}

class _MediaPreview extends StatelessWidget {
  const _MediaPreview({
    required this.imagePath,
    required this.videoPath,
    required this.onPickImage,
    required this.onClearImage,
  });

  final String? imagePath;
  final String? videoPath;
  final VoidCallback onPickImage;
  final VoidCallback onClearImage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPickImage,
          child: imagePath == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      videoPath != null
                          ? Icons.videocam_outlined
                          : Icons.add_a_photo_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      videoPath != null
                          ? 'Ajouter une image de couverture'
                          : 'Aucune image reçue — placeholder de l’app',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    RecipeImage(source: imagePath),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IconButton.filledTonal(
                        onPressed: onClearImage,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
