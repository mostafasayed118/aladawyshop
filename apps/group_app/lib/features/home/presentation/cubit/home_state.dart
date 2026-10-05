import 'package:equatable/equatable.dart';

import '../../../../shared/content/group_content_models.dart';

enum HomeStatus { loading, ready, failure }

class HomeState extends Equatable {
  final HomeStatus status;
  final GroupContent? content;

  const HomeState({this.status = HomeStatus.loading, this.content});

  HomeState copyWith({HomeStatus? status, GroupContent? content}) => HomeState(
    status: status ?? this.status,
    content: content ?? this.content,
  );

  @override
  List<Object?> get props => [status, content];
}
