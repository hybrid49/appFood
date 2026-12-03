import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'features/fridge/presentation/fridge_screen.dart';
import 'features/history/presentation/history_screen.dart';
import 'features/import/presentation/import_recipe_page.dart';
import 'features/import/presentation/incoming_share_listener.dart';
import 'features/library/presentation/library_screen.dart';
import 'features/meal_plan/presentation/batch_cooking_screen.dart';
import 'features/meal_plan/presentation/shopping_list_screen.dart';
import 'features/meal_plan/presentation/week_plan_screen.dart';
import 'features/recipes/presentation/cooking_mode_screen.dart';
import 'features/recipes/presentation/recipe_detail_screen.dart';
import 'features/recipes/presentation/recipe_list_screen.dart';
import 'features/recipes/presentation/user_recipe_editor_screen.dart';
import 'features/settings/presentation/settings_screen.dart';

final _rootKey = GlobalKey<NavigatorState>();

GoRouter createRouter() {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/recipes',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _ScaffoldWithNav(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/recipes',
                builder: (context, state) => const RecipeListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/fridge',
                builder: (context, state) => const FridgeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/menu',
                builder: (context, state) => const WeekPlanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/recipe/:id',
        parentNavigatorKey: _rootKey,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return RecipeDetailScreen(recipeId: id);
        },
      ),
      GoRoute(
        path: '/recipe-edit',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const UserRecipeEditorScreen(),
      ),
      GoRoute(
        path: '/recipe-edit/:id',
        parentNavigatorKey: _rootKey,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return UserRecipeEditorScreen(recipeId: id);
        },
      ),
      GoRoute(
        path: '/import-recipe',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const ImportRecipePage(),
      ),
      GoRoute(
        path: '/cook/:id',
        parentNavigatorKey: _rootKey,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          final servings =
              int.tryParse(state.uri.queryParameters['servings'] ?? '');
          return CookingModeScreen(recipeId: id, servings: servings);
        },
      ),
      GoRoute(
        path: '/shopping-list',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const ShoppingListScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/history',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/batch',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const BatchCookingScreen(),
      ),
    ],
  );
}

class _ScaffoldWithNav extends StatelessWidget {
  const _ScaffoldWithNav({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Découvrir',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Frigo',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Menu',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks),
            label: 'Bibliothèque',
          ),
        ],
      ),
    );
  }
}

class AppFoodApp extends StatelessWidget {
  const AppFoodApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return IncomingShareListener(
      router: router,
      child: MaterialApp.router(
        title: 'AppFood',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    );
  }
}
