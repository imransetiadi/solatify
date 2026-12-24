import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/islamic_tips/data/datasources/islamic_tip_local_data_source.dart';
import 'package:solatify/features/islamic_tips/data/repositories/islamic_tip_repository_impl.dart';
import 'package:solatify/features/islamic_tips/domain/entities/islamic_tip.dart';
import 'package:solatify/features/islamic_tips/domain/repositories/islamic_tip_repository.dart';
import 'package:solatify/features/islamic_tips/domain/usecases/get_islamic_tips.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

// Data Source Provider
final islamicTipLocalDataSourceProvider = Provider<IslamicTipLocalDataSource>((
  ref,
) {
  return const IslamicTipLocalDataSourceImpl();
});

// Repository Provider
final islamicTipRepositoryProvider = Provider<IslamicTipRepository>((ref) {
  final localDataSource = ref.watch(islamicTipLocalDataSourceProvider);
  return IslamicTipRepositoryImpl(localDataSource: localDataSource);
});

// UseCase Provider
final getIslamicTipsUseCaseProvider = Provider<GetIslamicTips>((ref) {
  final repository = ref.watch(islamicTipRepositoryProvider);
  return GetIslamicTips(repository);
});

// Presentation State Provider (Asynchronously fetch Tips)
final tipsProvider = FutureProvider<List<IslamicTip>>((ref) async {
  final getIslamicTips = ref.watch(getIslamicTipsUseCaseProvider);
  return getIslamicTips.execute();
});

// Provider for daily random tip
// Seeded by the full date: seeding by the day of the month alone repeated the
// same tip every month.
final randomTipProvider = FutureProvider.autoDispose<IslamicTip>((ref) async {
  final today = ref.watch(todayProvider);
  final hijri = ref
      .watch(settingsProvider.select((settings) => settings.hijri))
      .dateOf(today);
  final tips = [
    for (final tip in await ref.watch(tipsProvider.future))
      if (tip.season.includes(
        today,
        hijriMonth: hijri.hMonth,
        hijriDay: hijri.hDay,
      ))
        tip,
  ];
  final random = Random(today.year * 10000 + today.month * 100 + today.day);
  return tips[random.nextInt(tips.length)];
});
