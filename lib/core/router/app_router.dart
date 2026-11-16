import 'package:iggys_point/core/router/app_pages.dart';
import 'package:iggys_point/views/screens/main_screen.dart';
import 'package:iggys_point/views/screens/player_detail_screen.dart';
import 'package:iggys_point/views/screens/record_add_screen.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

final recordPlayersProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(playerRepositoryProvider).getPlayers());

@riverpod
GoRouter appRouter(Ref ref) {
  final router = GoRouter(
    initialLocation: AppPage.main.path,
    routes: [
      GoRoute(
        path: '/playerDetail',
        redirect: (context, state) => AppPage.main.path,
      ),
      GoRoute(
        path: AppPage.main.path,
        name: AppPage.main.name,
        builder: (context, state) => const MainScreen(),
      ),
      GoRoute(
        path: AppPage.playerDetail.path,
        name: AppPage.playerDetail.name,
        builder: (context, state) {
          final playerId = state.pathParameters['playerId']!;
          final playerName = state.uri.queryParameters['name'] ?? playerId;
          final season = state.uri.queryParameters['season'];
          if (season != null && !RegExp(r'^\d{4}$').hasMatch(season)) {
            return const MainScreen();
          }
          return PlayerDetailScreen(
              playerId: playerId, playerName: playerName, season: season);
        },
      ),
      GoRoute(
        path: AppPage.recordAdd.path,
        name: AppPage.recordAdd.name,
        redirect: (context, state) =>
            ref.read(isCurrentSeasonProvider) ? null : AppPage.main.path,
        builder: (context, state) => const _RecordAddRoute(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

class _RecordAddRoute extends ConsumerWidget {
  const _RecordAddRoute();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(recordPlayersProvider).when(
          data: (players) => RecordAddScreen(allPlayers: players),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => Scaffold(
            appBar: AppBar(title: const Text('기록 추가')),
            body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('선수 목록을 불러오지 못했습니다.'),
              TextButton(
                  onPressed: () => ref.invalidate(recordPlayersProvider),
                  child: const Text('다시 시도')),
            ])),
          ),
        );
  }
}
