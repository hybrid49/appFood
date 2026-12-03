import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/data/recipe_image_store.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/local_video_player.dart';
import '../../../shared/widgets/provenance_hint.dart';
import '../../../shared/widgets/recipe_image.dart';
import '../data/analyzed_recipe.dart';
import '../data/imported_recipe_draft.dart';
import '../data/recipe_analysis_client.dart';
import '../data/recipe_form_mapping.dart';
import '../data/source_launcher.dart';
import '../data/video_file_guard.dart';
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
  final _ingredientQty = <TextEditingController>[TextEditingController()];
  final _ingredientUnit = <TextEditingController>[TextEditingController()];
  final _ingredientMeta = <RecipeIngredient?>[null];
  final _stepCtrls = <TextEditingController>[TextEditingController()];
  final _stepDuration = <TextEditingController>[TextEditingController()];
  final _stepTemperature = <TextEditingController>[TextEditingController()];
  final _stepMeta = <RecipeStep?>[null];
  final _prepCtrl = TextEditingController();
  final _cookCtrl = TextEditingController();

  String? _coverPath;
  String? _videoPath;
  bool _vegetarian = true;
  bool _vegan = false;
  bool _hydrated = false;
  bool _pickingVideo = false;
  AnalysisPhase _analysis = AnalysisPhase.idle;
  String? _analysisMessage;
  List<String> _warnings = const [];
  String? _servingsConfidence;
  String? _prepConfidence;
  String? _cookConfidence;
  final _picker = ImagePicker();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _timeCtrl.dispose();
    _servingsCtrl.dispose();
    _prepCtrl.dispose();
    _cookCtrl.dispose();
    for (final c in _ingredientCtrls) {
      c.dispose();
    }
    for (final c in _ingredientQty) {
      c.dispose();
    }
    for (final c in _ingredientUnit) {
      c.dispose();
    }
    for (final c in _stepCtrls) {
      c.dispose();
    }
    for (final c in _stepDuration) {
      c.dispose();
    }
    for (final c in _stepTemperature) {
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

  bool get _analysisBusy =>
      _analysis == AnalysisPhase.preparing ||
      _analysis == AnalysisPhase.uploading ||
      _analysis == AnalysisPhase.analyzing;

  Future<void> _pickVideo() async {
    if (_pickingVideo || _analysisBusy) return;
    setState(() => _pickingVideo = true);
    try {
      final file = await _picker.pickVideo(source: ImageSource.gallery);
      if (file == null) return;
      final check = await VideoFileGuard.inspect(file.path);
      if (!mounted) return;
      if (!check.isValid) {
        _showAnalysisError(check.message ?? 'Vidéo inutilisable.');
        return;
      }
      setState(() {
        _videoPath = file.path;
        if (_analysis == AnalysisPhase.error) {
          _analysis = AnalysisPhase.idle;
          _analysisMessage = null;
        }
      });
      ref.read(importRecipeProvider.notifier).attachLocalVideo(file.path);
    } catch (_) {
      if (mounted) {
        _showAnalysisError('Impossible de lire cette vidéo.');
      }
    } finally {
      if (mounted) setState(() => _pickingVideo = false);
    }
  }

  Future<void> _analyze() async {
    final draft = ref.read(importRecipeProvider).draft;
    final path = _videoPath;
    if (draft == null || _analysisBusy) return;
    if (path == null || path.isEmpty) {
      _showAnalysisError(
        'L’analyse a besoin du fichier vidéo. Importez-le depuis la galerie si Instagram ne l’a pas transmis.',
      );
      return;
    }

    setState(() {
      _analysis = AnalysisPhase.preparing;
      _analysisMessage = 'Préparation de la vidéo…';
    });

    final check = await VideoFileGuard.inspect(path);
    if (!mounted) return;
    if (!check.isValid) {
      _showAnalysisError(check.message ?? 'Vidéo inutilisable.');
      return;
    }

    setState(() {
      _analysis = AnalysisPhase.uploading;
      _analysisMessage = 'Envoi au serveur…';
    });

    try {
      final result = await ref.read(recipeAnalysisClientProvider).analyze(
            videoPath: path,
            description: _descriptionCtrl.text.trim().isEmpty
                ? draft.description
                : _descriptionCtrl.text.trim(),
            sourceUrl: draft.sourceUrl,
            onPhase: (phase) {
              if (!mounted) return;
              setState(() {
                _analysis = phase;
                _analysisMessage = switch (phase) {
                  AnalysisPhase.uploading => 'Envoi au serveur…',
                  AnalysisPhase.analyzing =>
                    'Analyse en cours. Le serveur transcrit l’audio, examine les images, puis rédige la recette.',
                  _ => _analysisMessage,
                };
              });
            },
          );
      if (!mounted) return;
      _applyAnalysis(result);
    } on RecipeAnalysisException catch (error) {
      if (mounted) _showAnalysisError(error.message);
    } catch (_) {
      if (mounted) {
        _showAnalysisError('L’analyse a échoué. Vous pouvez relancer.');
      }
    }
  }

  void _showAnalysisError(String message) {
    setState(() {
      _analysis = AnalysisPhase.error;
      _analysisMessage = message;
    });
  }

  void _applyAnalysis(AnalyzedRecipe result) {
    _titleCtrl.text = result.title;
    if ((result.description ?? '').trim().isNotEmpty) {
      _descriptionCtrl.text = result.description!;
    }
    if (result.servings.value != null) {
      _servingsCtrl.text = '${result.servings.value}';
    }
    _servingsConfidence = result.servings.confidence;
    _prepCtrl.text = result.preparationTime.minutes?.toString() ?? '';
    _prepConfidence = result.preparationTime.confidence;
    _cookCtrl.text = result.cookingTime.minutes?.toString() ?? '';
    _cookConfidence = result.cookingTime.confidence;
    final prep = result.preparationTime.minutes;
    final cook = result.cookingTime.minutes;
    if (prep != null || cook != null) {
      _timeCtrl.text = '${(prep ?? 0) + (cook ?? 0)}';
    }
    _warnings = result.warnings;
    _replaceIngredients(result.ingredients);
    _replaceSteps(result.steps);
    setState(() {
      _analysis = AnalysisPhase.done;
      _analysisMessage =
          'Analyse terminée. Vérifiez les informations, surtout celles marquées comme incertaines, puis enregistrez.';
    });
  }

  void _replaceIngredients(List<RecipeIngredient> ingredients) {
    for (final c in _ingredientCtrls) {
      c.dispose();
    }
    for (final c in _ingredientQty) {
      c.dispose();
    }
    for (final c in _ingredientUnit) {
      c.dispose();
    }
    _ingredientCtrls.clear();
    _ingredientQty.clear();
    _ingredientUnit.clear();
    _ingredientMeta.clear();
    final source = ingredients.isEmpty
        ? [const RecipeIngredient(name: '', original: '')]
        : ingredients;
    for (final ingredient in source) {
      _ingredientCtrls.add(TextEditingController(text: ingredient.name));
      _ingredientQty.add(
        TextEditingController(
          text: ingredient.amount == null
              ? ''
              : RecipeFormMapping.formatAmount(ingredient.amount!),
        ),
      );
      _ingredientUnit.add(TextEditingController(text: ingredient.unit ?? ''));
      _ingredientMeta.add(ingredient.name.isEmpty ? null : ingredient);
    }
  }

  void _replaceSteps(List<RecipeStep> steps) {
    for (final c in _stepCtrls) {
      c.dispose();
    }
    for (final c in _stepDuration) {
      c.dispose();
    }
    for (final c in _stepTemperature) {
      c.dispose();
    }
    _stepCtrls.clear();
    _stepDuration.clear();
    _stepTemperature.clear();
    _stepMeta.clear();
    final source = steps.isEmpty ? [const RecipeStep(number: 1, step: '')] : steps;
    for (final step in source) {
      _stepCtrls.add(TextEditingController(text: step.step));
      _stepDuration.add(
        TextEditingController(text: step.durationMinutes?.toString() ?? ''),
      );
      _stepTemperature.add(TextEditingController(text: step.temperature ?? ''));
      _stepMeta.add(step.step.isEmpty ? null : step);
    }
  }

  void _addIngredient() {
    setState(() {
      _ingredientCtrls.add(TextEditingController());
      _ingredientQty.add(TextEditingController());
      _ingredientUnit.add(TextEditingController());
      _ingredientMeta.add(null);
    });
  }

  void _removeIngredient(int index) {
    setState(() {
      _ingredientCtrls.removeAt(index).dispose();
      _ingredientQty.removeAt(index).dispose();
      _ingredientUnit.removeAt(index).dispose();
      _ingredientMeta.removeAt(index);
    });
  }

  void _addStep() {
    setState(() {
      _stepCtrls.add(TextEditingController());
      _stepDuration.add(TextEditingController());
      _stepTemperature.add(TextEditingController());
      _stepMeta.add(null);
    });
  }

  void _removeStep(int index) {
    setState(() {
      _stepCtrls.removeAt(index).dispose();
      _stepDuration.removeAt(index).dispose();
      _stepTemperature.removeAt(index).dispose();
      _stepMeta.removeAt(index);
    });
  }

  void _moveStep(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _stepCtrls.length) return;
    setState(() {
      final ctrl = _stepCtrls.removeAt(index);
      final duration = _stepDuration.removeAt(index);
      final temperature = _stepTemperature.removeAt(index);
      final meta = _stepMeta.removeAt(index);
      _stepCtrls.insert(target, ctrl);
      _stepDuration.insert(target, duration);
      _stepTemperature.insert(target, temperature);
      _stepMeta.insert(target, meta);
    });
  }

  Future<void> _openSource(String url) async {
    final opened = await SourceLauncher.open(url);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la publication.')),
      );
    }
  }

  Future<void> _save({bool forceDuplicate = false}) async {
    final importState = ref.read(importRecipeProvider);
    final draft = importState.draft;
    if (draft == null) return;

    final title = _titleCtrl.text.trim().isEmpty
        ? 'Recette Instagram'
        : _titleCtrl.text.trim();

    final ingredients = <RecipeIngredient>[];
    for (var i = 0; i < _ingredientCtrls.length; i++) {
      final name = _ingredientCtrls[i].text.trim();
      final quantity = _ingredientQty[i].text.trim();
      if (name.isEmpty && quantity.isEmpty) continue;
      ingredients.add(
        RecipeFormMapping.ingredientFromParts(
          name: name,
          quantityText: quantity,
          unit: _ingredientUnit[i].text,
          previous: _ingredientMeta[i],
        ),
      );
    }

    final steps = <RecipeStep>[];
    var n = 1;
    for (var i = 0; i < _stepCtrls.length; i++) {
      final text = _stepCtrls[i].text.trim();
      if (text.isEmpty) continue;
      steps.add(
        RecipeFormMapping.stepFromEdit(
          number: n,
          text: text,
          durationText: _stepDuration[i].text,
          temperature: _stepTemperature[i].text,
          previous: _stepMeta[i],
        ),
      );
      n++;
    }

    final prep = int.tryParse(_prepCtrl.text.trim());
    final cook = int.tryParse(_cookCtrl.text.trim());
    final typedTotal = int.tryParse(_timeCtrl.text.trim());
    final ready = typedTotal ??
        ((prep != null || cook != null) ? (prep ?? 0) + (cook ?? 0) : null);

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
          readyInMinutes: ready,
          servings: int.tryParse(_servingsCtrl.text.trim()) ?? 2,
          preparationMinutes: prep,
          cookingMinutes: cook,
          servingsConfidence: _servingsConfidence,
          preparationConfidence: _prepConfidence,
          cookingConfidence: _cookConfidence,
          analysisWarnings: _warnings,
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
              onPressed: importState.status == ImportRecipeStatus.saving ||
                      _analysisBusy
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
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _openSource(draft.sourceUrl!),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Ouvrir la publication'),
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
        if (_videoPath != null && _videoPath!.isNotEmpty)
          LocalVideoPlayer(key: ValueKey(_videoPath), path: _videoPath!)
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
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickingVideo || _analysisBusy ? null : _pickVideo,
          icon: const Icon(Icons.video_library_outlined),
          label: Text(
            _videoPath == null
                ? 'Importer une vidéo depuis la galerie'
                : 'Remplacer la vidéo',
          ),
        ),
        const SizedBox(height: 16),
        _AnalysisPanel(
          phase: _analysis,
          message: _analysisMessage,
          hasVideo: _videoPath != null && _videoPath!.isNotEmpty,
          busy: _analysisBusy,
          onAnalyze: _analyze,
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
        ProvenanceHint(confidence: _servingsConfidence, provenance: null),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _prepCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Préparation (min)'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _cookCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Cuisson (min)'),
              ),
            ),
          ],
        ),
        ProvenanceHint(
          confidence: _prepConfidence ?? _cookConfidence,
        ),
        if (_warnings.isNotEmpty) ...[
          const SizedBox(height: 12),
          _MessageBanner(
            text: _warnings.join('\n'),
            warning: true,
          ),
        ],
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
          'Les quantités ne sont remplies que si l’analyse les a trouvées. Rien n’est inventé.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ...List.generate(_ingredientCtrls.length, (i) {
          final meta = _ingredientMeta[i];
          final unchanged = meta != null &&
              RecipeFormMapping.ingredientPartsMatch(
                ingredient: meta,
                name: _ingredientCtrls[i].text,
                quantityText: _ingredientQty[i].text,
                unit: _ingredientUnit[i].text,
              );
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: _ingredientQty[i],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(hintText: 'Qté'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: _ingredientUnit[i],
                        decoration: const InputDecoration(hintText: 'Unité'),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                          : () => _removeIngredient(i),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
                ProvenanceHint(
                  confidence: unchanged ? meta.confidence : null,
                  provenance: unchanged ? meta.provenance : null,
                  timestampSeconds: unchanged ? meta.timestampSeconds : null,
                ),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: _addIngredient,
          icon: const Icon(Icons.add),
          label: const Text('Ajouter un ingrédient'),
        ),
        const SizedBox(height: 28),
        Text('Étapes', style: theme.textTheme.headlineSmall),
        Text(
          'Réorganisez et corrigez avant d’enregistrer.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        ...List.generate(_stepCtrls.length, (i) {
          final meta = _stepMeta[i];
          final unchanged = meta != null &&
              RecipeFormMapping.stepFieldsMatch(
                step: meta,
                text: _stepCtrls[i].text,
                durationText: _stepDuration[i].text,
                temperature: _stepTemperature[i].text,
              );
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    Column(
                      children: [
                        IconButton(
                          tooltip: 'Monter',
                          onPressed: i == 0 ? null : () => _moveStep(i, -1),
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          tooltip: 'Descendre',
                          onPressed: i == _stepCtrls.length - 1
                              ? null
                              : () => _moveStep(i, 1),
                          icon: const Icon(Icons.arrow_downward),
                        ),
                        IconButton(
                          onPressed: _stepCtrls.length <= 1
                              ? null
                              : () => _removeStep(i),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _stepDuration[i],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Durée (min)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _stepTemperature[i],
                        decoration: const InputDecoration(
                          hintText: 'Température',
                        ),
                      ),
                    ),
                  ],
                ),
                ProvenanceHint(
                  confidence: unchanged ? meta.confidence : null,
                  provenance: unchanged ? meta.provenance : null,
                  timestampSeconds: unchanged ? meta.timestampSeconds : null,
                ),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: _addStep,
          icon: const Icon(Icons.add),
          label: const Text('Ajouter une étape'),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: importState.status == ImportRecipeStatus.saving ||
                  _analysisBusy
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

class _AnalysisPanel extends StatelessWidget {
  const _AnalysisPanel({
    required this.phase,
    required this.message,
    required this.hasVideo,
    required this.busy,
    required this.onAnalyze,
  });

  final AnalysisPhase phase;
  final String? message;
  final bool hasVideo;
  final bool busy;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failed = phase == AnalysisPhase.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Analyse IA', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(
              hasVideo
                  ? 'L’analyse est facultative. Elle ne démarre que lorsque vous appuyez sur le bouton.'
                  : 'L’analyse nécessite le fichier vidéo. Instagram ne l’a pas transmis : importez-le depuis la galerie.',
              style: theme.textTheme.bodySmall,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: failed ? theme.colorScheme.error : null,
                ),
              ),
            ],
            if (busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: canLaunchAnalysis(phase: phase, hasVideo: hasVideo)
                  ? onAnalyze
                  : null,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Analyser avec l’IA'),
            ),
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
