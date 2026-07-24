import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ServingProfile { solo, couple, family }

extension ServingProfileX on ServingProfile {
  String get label {
    switch (this) {
      case ServingProfile.solo:
        return 'Solo';
      case ServingProfile.couple:
        return 'Couple';
      case ServingProfile.family:
        return 'Famille';
    }
  }

  int get servings {
    switch (this) {
      case ServingProfile.solo:
        return 1;
      case ServingProfile.couple:
        return 2;
      case ServingProfile.family:
        return 4;
    }
  }

  static ServingProfile fromName(String? name) {
    return ServingProfile.values.firstWhere(
      (e) => e.name == name,
      orElse: () => ServingProfile.couple,
    );
  }
}

/// Temps max de préparation : null = aucun filtre, 20 ou 30 minutes.
enum QuickTimeFilter { none, under20, under30 }

extension QuickTimeFilterX on QuickTimeFilter {
  String get label {
    switch (this) {
      case QuickTimeFilter.none:
        return 'Tous';
      case QuickTimeFilter.under20:
        return '≤ 20 min';
      case QuickTimeFilter.under30:
        return '≤ 30 min';
    }
  }

  int? get maxMinutes {
    switch (this) {
      case QuickTimeFilter.none:
        return null;
      case QuickTimeFilter.under20:
        return 20;
      case QuickTimeFilter.under30:
        return 30;
    }
  }
}

class UserPreferences {
  UserPreferences(this._prefs);

  final SharedPreferences _prefs;

  static const _kExclusions = 'excluded_ingredients';
  static const _kIntolerances = 'intolerances';
  static const _kServingProfile = 'serving_profile';
  static const _kHideRecentlyCooked = 'hide_recently_cooked';
  static const _kRecentCookedDays = 'recent_cooked_days';

  List<String> get excludedIngredients {
    return _prefs.getStringList(_kExclusions) ?? [];
  }

  Future<void> setExcludedIngredients(List<String> value) async {
    await _prefs.setStringList(_kExclusions, value);
  }

  Future<void> addExclusion(String name) async {
    final cleaned = name.trim().toLowerCase();
    if (cleaned.isEmpty) return;
    final list = [...excludedIngredients];
    if (!list.contains(cleaned)) {
      list.add(cleaned);
      await setExcludedIngredients(list);
    }
  }

  Future<void> removeExclusion(String name) async {
    final list = [...excludedIngredients]..remove(name.toLowerCase());
    await setExcludedIngredients(list);
  }

  /// Spoonacular intolerances: dairy, egg, gluten, grain, peanut, seafood, sesame, shellfish, soy, sulfite, tree nut, wheat
  List<String> get intolerances {
    return _prefs.getStringList(_kIntolerances) ?? [];
  }

  Future<void> setIntolerances(List<String> value) async {
    await _prefs.setStringList(_kIntolerances, value);
  }

  Future<void> toggleIntolerance(String value) async {
    final list = [...intolerances];
    if (list.contains(value)) {
      list.remove(value);
    } else {
      list.add(value);
    }
    await setIntolerances(list);
  }

  ServingProfile get servingProfile =>
      ServingProfileX.fromName(_prefs.getString(_kServingProfile));

  Future<void> setServingProfile(ServingProfile profile) async {
    await _prefs.setString(_kServingProfile, profile.name);
  }

  bool get hideRecentlyCooked => _prefs.getBool(_kHideRecentlyCooked) ?? true;

  Future<void> setHideRecentlyCooked(bool value) async {
    await _prefs.setBool(_kHideRecentlyCooked, value);
  }

  int get recentCookedDays => _prefs.getInt(_kRecentCookedDays) ?? 14;

  Future<void> setRecentCookedDays(int days) async {
    await _prefs.setInt(_kRecentCookedDays, days);
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

final userPreferencesProvider = Provider<UserPreferences>((ref) {
  return UserPreferences(ref.watch(sharedPreferencesProvider));
});

final exclusionsProvider = StateProvider<List<String>>((ref) {
  return ref.watch(userPreferencesProvider).excludedIngredients;
});

final intolerancesProvider = StateProvider<List<String>>((ref) {
  return ref.watch(userPreferencesProvider).intolerances;
});

final servingProfileProvider = StateProvider<ServingProfile>((ref) {
  return ref.watch(userPreferencesProvider).servingProfile;
});

final quickTimeFilterProvider = StateProvider<QuickTimeFilter>((ref) => QuickTimeFilter.none);

final hideRecentlyCookedProvider = StateProvider<bool>((ref) {
  return ref.watch(userPreferencesProvider).hideRecentlyCooked;
});
