import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/content/group_content_repository.dart';

enum HomeStatus { loading, ready, failure }

class HomeState extends Equatable {
  final HomeStatus status;
  final GroupContent? content;

  const HomeState({this.status = HomeStatus.loading, this.content});

  HomeState copyWith({HomeStatus? status, GroupContent? content}) =>
      HomeState(
        status: status ?? this.status,
        content: content ?? this.content,
      );

  @override
  List<Object?> get props => [status, content];
}

/// Loads the bundled portfolio content once for the Home tab (hero tagline,
/// stats grid, companies preview, timeline, plants, contact footer).
class HomeCubit extends Cubit<HomeState> {
  final GroupContentRepository _repo;

  HomeCubit(this._repo) : super(const HomeState());

  Future<void> load() async {
    if (state.status == HomeStatus.ready) return;
    emit(state.copyWith(status: HomeStatus.loading));
    try {
      final content = await _repo.load();
      emit(state.copyWith(status: HomeStatus.ready, content: content));
    } on Object {
      emit(state.copyWith(status: HomeStatus.failure));
    }
  }
}
