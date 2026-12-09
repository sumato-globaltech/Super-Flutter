import 'package:equatable/equatable.dart';

enum DashboardStatus { initial, submitting, success, failure }

class DashboardState extends Equatable {
  const DashboardState({this.status = DashboardStatus.initial});

  /// Signing out.
  final DashboardStatus status;

  bool get isSubmitting => status == DashboardStatus.submitting;

  DashboardState copyWith({DashboardStatus? status}) {
    return DashboardState(status: status ?? this.status);
  }

  @override
  List<Object?> get props => [status];
}
