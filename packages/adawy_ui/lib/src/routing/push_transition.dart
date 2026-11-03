import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shared pushed-route transition (TASK ROUTER-UNIFY): fade + gentle upward
/// slide, one voice for every secondary screen (detail, admin, thread...).
/// Origin: pack phase-6; group adopted it via ROUTER-UNIFY.
///
/// Canonical values (PM decision): forward 250ms / reverse 200ms, a single
/// easeOutCubic curve driving BOTH the fade and the 3% up slide.
///
/// R4-MOTION (reduced motion): when [MediaQuery.disableAnimations] is set,
/// the slide is dropped and only the fade runs  fades aid comprehension,
/// positional motion is what triggers discomfort.
CustomTransitionPage<void> pushTransition(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 250),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        final slide = MediaQuery.of(context).disableAnimations
            ? Offset.zero
            : const Offset(0, 0.03);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: slide,
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
