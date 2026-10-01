import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/content/group_content_repository.dart';

enum CompaniesStatus { loading, ready, failure }

class CompaniesState extends Equatable {
  final CompaniesStatus status;
  final GroupContent? content;

  const CompaniesState({this.status = CompaniesStatus.loading, this.content});

  CompaniesState copyWith({
    CompaniesStatus? status,
    GroupContent? content,
  }) =>
      CompaniesState(
        status: status ?? this.status,
        content: content ?? this.content,
      );

  @override
  List<Object?> get props => [status, content];
}

/// Loads the bundled content for the Companies tab grid and for the pushed
/// company-detail route (story, offerings, locations, contact, share).
class CompaniesCubit extends Cubit<CompaniesState> {
  final GroupContentRepository _repo;

  CompaniesCubit(this._repo) : super(const CompaniesState());

  Future<void> load() async {
    if (state.status == CompaniesStatus.ready) return;
    emit(state.copyWith(status: CompaniesStatus.loading));
    try {
      emit(
        state.copyWith(
          status: CompaniesStatus.ready,
          content: await _repo.load(),
        ),
      );
    } on Object {
      emit(state.copyWith(status: CompaniesStatus.failure));
    }
  }
}
