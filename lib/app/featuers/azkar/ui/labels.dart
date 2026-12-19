import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';

String sectionTitle(BuildContext context, int id, String arabic) => context.tr(
    arabic,
    switch (id) {
      1 => 'Morning adhkar',
      2 => 'Evening adhkar',
      3 => 'Waking up',
      4 => 'Before wudu',
      5 => 'Call to prayer',
      6 => 'Before sleep',
      7 => 'Meals',
      8 => 'After prayer',
      9 => 'Entering home',
      10 => 'Leaving home',
      11 => 'Restroom',
      _ => 'Adhkar',
    });

String referenceLabel(BuildContext context, String source) => context.tr(
    source,
    switch (source) {
      'مسلم' => 'Muslim',
      'أحمد' => 'Ahmad',
      'آل عمران 190-200' => 'Ali Imran 3:190–200',
      'النسائي' => 'An-Nasa’i',
      'الطبراني' => 'At-Tabarani',
      'أبن السني' => 'Ibn As-Sunni',
      'البخاري' => 'Al-Bukhari',
      'الترمذي' => 'At-Tirmidhi',
      '[آية الكرسى - البقرة 255].' => 'Ayat al-Kursi · Al-Baqarah 2:255',
      'أبو داود' => 'Abu Dawud',
      'ابن ماجة' => 'Ibn Majah',
      _ => source,
    });

String streakLabel(BuildContext context, int days) => context.tr(
      switch (days) {
        1 => 'يوم واحد',
        2 => 'يومان متتاليان',
        >= 3 && <= 10 => '$days أيام متتالية',
        _ => '$days يومًا متتاليًا',
      },
      '$days-day streak',
    );
