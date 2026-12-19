part of 'prayer_details_cubit.dart';

sealed class PrayerDetailsCubitState {
  const PrayerDetailsCubitState();
}

final class PrayerDetailsCubitLoading extends PrayerDetailsCubitState {}

final class PrayerLocationNeeded extends PrayerDetailsCubitState {
  const PrayerLocationNeeded(this.issue);
  final LocationIssue issue;
}

final class PrayerCalendarUnavailable extends PrayerDetailsCubitState {}

final class PrayerDetailsCubitSuccess extends PrayerDetailsCubitState {
  final List<PrayEntityModel> prayers;
  const PrayerDetailsCubitSuccess(this.prayers);
}
