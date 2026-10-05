import 'package:equatable/equatable.dart';

import '../../../../shared/content/group_content_models.dart';

enum CompaniesStatus { loading, ready, failure }

class CompaniesState extends Equatable {
  final CompaniesStatus status;
  final GroupContent? content;

  const CompaniesState({this.status = CompaniesStatus.loading, this.content});

  CompaniesState copyWith({CompaniesStatus? status, GroupContent? content}) =>
      CompaniesState(
        status: status ?? this.status,
        content: content ?? this.content,
      );

  @override
  List<Object?> get props => [status, content];
}
