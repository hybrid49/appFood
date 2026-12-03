import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'import_recipe_controller.dart';

class IncomingShareListener extends ConsumerStatefulWidget {
  const IncomingShareListener({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<IncomingShareListener> createState() =>
      _IncomingShareListenerState();
}

class _IncomingShareListenerState extends ConsumerState<IncomingShareListener> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(importRecipeProvider.notifier).start(widget.router);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
