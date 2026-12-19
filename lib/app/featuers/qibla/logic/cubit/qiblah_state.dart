part of 'qiblah_cubit.dart';

sealed class QiblahState {}

class QiblahInitial extends QiblahState {}

class QiblahLoading extends QiblahState {}

class QiblahLoaded extends QiblahState {
  final double qiblahDirection;
  QiblahLoaded(this.qiblahDirection);
}

class QiblahNorth extends QiblahState {
  QiblahNorth(this.bearing, {this.lastKnown = false});
  final double bearing;
  final bool lastKnown;
}

class QiblahNeedsLocation extends QiblahState {
  QiblahNeedsLocation(this.issue);
  final LocationIssue issue;
}
