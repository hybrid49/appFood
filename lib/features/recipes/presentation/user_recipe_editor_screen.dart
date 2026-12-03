import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/data/recipe_image_store.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_image.dart';
import '../../library/presentation/library_screen.dart';

class UserRecipeEditorScreen extends ConsumerStatefulWidget {
  const UserRecipeEditorScreen({super.key, this.recipeId});

  /// null = nouvelle recette
  final int? recipeId;

  @override
  ConsumerState<UserRecipeEditorScreen> createState() =>
      _UserRecipeEditorScreenState();
}

class _UserRecipeEditorScreenState
    extends ConsumerState<UserRecipeEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _timeCtrl = TextEditingController(text: '30');
  final _servingsCtrl = TextEditingController(text: '2');
  final _ingredientCtrls = <TextEditingController>[TextEditingController()];
  final _stepCtrls = <TextEditingController>[TextEditingController()];
  final _stepImages = <String?>[null];

  String? _coverPath;
  String? _sourceUrl;
  RecipeSourceType _sourceType = RecipeSourceType.manual;
  String? _sourceExternalId;
  String? _sourceAuthor;
  String? _videoPath;
  bool _vegetarian = true;
  bool _vegan = false;
  bool _loading = false;
  bool _booting = true;
  int _editId = 0;

  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final id = widget.recipeId;
    if (id != null && UserRecipeIds.isUser(id)) {
      try {
        final detail =
            await ref.read(recipeRepositoryProvider).getRecipeDetail(id);
        _editId = detail.id;
        _titleCtrl.text = detail.title;
        _timeCtrl.text = '${detail.readyInMinutes ?? 30}';
        _servingsCtrl.text = '${detail.servings ?? 2}';
        _coverPath = detail.image;
        _descriptionCtrl.text = detail.summary ?? '';
        _sourceUrl = detail.sourceUrl;
        _sourceType = detail.sourceType;
        _sourceExternalId = detail.sourceExternalId;
        _sourceAuthor = detail.sourceAuthor;
        _videoPath = detail.videoPath;
        _vegetarian = detail.vegetarian || detail.vegan;
        _vegan = detail.vegan;

        for (final c in _ingredientCtrls) {
          c.dispose();
        }
        _ingredientCtrls
          ..clear()
          ..addAll(
            detail.ingredients.isEmpty
                ? [TextEditingController()]
                : detail.ingredients.map(
                    (i) => TextEditingController(
                      text: i.original.isNotEmpty ? i.original : i.name,
                    ),
                  ),
          );

        for (final c in _stepCtrls) {
          c.dispose();
        }
        _stepCtrls
          ..clear()
          ..addAll(
            detail.steps.isEmpty
                ? [TextEditingController()]
                : detail.steps.map((s) => TextEditingController(text: s.step)),
          );
        _stepImages
          ..clear()
          ..addAll(
            detail.steps.isEmpty
                ? [null]
                : detail.steps.map((s) => s.imagePath),
          );
      } catch (_) {}
    }
    if (mounted) setState(() => _booting = false);
  }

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

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Donnez un nom à la recette.')),
      );
      return;
    }

    final ingredients = _ingredientCtrls
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => RecipeIngredient(name: t, original: t))
        .toList();

    final steps = <RecipeStep>[];
    var n = 1;
    for (var i = 0; i < _stepCtrls.length; i++) {
      final text = _stepCtrls[i].text.trim();
      final image = _stepImages[i];
      if (text.isEmpty && image == null) continue;
      steps.add(
        RecipeStep(
          number: n,
          step: text.isEmpty ? 'Étape $n' : text,
          imagePath: image,
        ),
      );
      n++;
    }

    if (steps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez au moins une étape.')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final detail = RecipeDetail(
        id: _editId,
        title: title,
        image: _coverPath,
        readyInMinutes: int.tryParse(_timeCtrl.text.trim()),
        servings: int.tryParse(_servingsCtrl.text.trim()) ?? 2,
        summary: _descriptionCtrl.text.trim().isEmpty
            ? null
            : _descriptionCtrl.text.trim(),
        sourceUrl: _sourceUrl,
        sourceType: _sourceType,
        sourceExternalId: _sourceExternalId,
        sourceAuthor: _sourceAuthor,
        videoPath: _videoPath,
        vegetarian: _vegetarian || _vegan,
        vegan: _vegan,
        ingredients: ingredients,
        steps: steps,
      );
      final saved =
          await ref.read(recipeRepositoryProvider).saveUserRecipe(detail);
      ref.invalidate(libraryRecipesProvider);
      if (!mounted) return;
      context.go('/recipe/${saved.id}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Enregistrement impossible : $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_booting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_editId == 0 ? 'Nouvelle recette' : 'Modifier la recette'),
        actions: [
          TextButton(
            onPressed: _loading ? null : _save,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Enregistrer'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text('Photo de couverture', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Material(
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  final path = await _pickImage();
                  if (path != null) setState(() => _coverPath = path);
                },
                child: _coverPath == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ajouter une photo',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          RecipeImage(source: _coverPath),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton.filledTonal(
                              onPressed: () =>
                                  setState(() => _coverPath = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _titleCtrl,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Titre',
              hintText: 'Ex. Gratin de courgettes de mamie',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionCtrl,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Notes, caption Instagram, contexte…',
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
            'Une photo par étape s’affichera en mode cuisine.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          ...List.generate(_stepCtrls.length, (i) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Étape ${i + 1}',
                          style: theme.textTheme.titleMedium,
                        ),
                        const Spacer(),
                        if (_stepCtrls.length > 1)
                          IconButton(
                            onPressed: () => setState(() {
                              _stepCtrls.removeAt(i).dispose();
                              _stepImages.removeAt(i);
                            }),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                    TextField(
                      controller: _stepCtrls[i],
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Décrivez l’étape…',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_stepImages[i] != null)
                      Stack(
                        children: [
                          RecipeImage(
                            source: _stepImages[i],
                            height: 160,
                            width: double.infinity,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          Positioned(
                            right: 6,
                            top: 6,
                            child: IconButton.filledTonal(
                              onPressed: () =>
                                  setState(() => _stepImages[i] = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () async {
                          final path = await _pickImage();
                          if (path != null) {
                            setState(() => _stepImages[i] = path);
                          }
                        },
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Photo de l’étape'),
                      ),
                  ],
                ),
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _stepCtrls.add(TextEditingController());
              _stepImages.add(null);
            }),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une étape'),
          ),
        ],
      ),
    );
  }
}
