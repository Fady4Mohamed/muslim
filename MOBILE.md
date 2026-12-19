# مُسْلِم on Android and iOS

## What changed

**Settings** is the gear on Home. Arabic remains the default. Choose English to switch the app, new prayer alerts and the home-screen widget to English. The interface follows the reading direction. Quran verses and the original adhkar stay in Arabic. System permission dialogs follow the phone’s language.

Choose System, Light or Dark and adjust the app text size. The second slider controls Quran and adhkar text, with a live preview. Use Home settings to change Quran and adhkar text size. Preferences and reading progress are stored on this device.

### Quran and recitation

- Search القرآن by Arabic name, transliteration, English meaning or surah number. The daily reading is Al-Kahf on Fridays.
- In verse-by-verse mode, tap the bookmark beside an ayah. In continuous reading, tap its verse number. Tap the same bookmark or verse number again to remove it. The latest bookmark replaces the previous one. In continuous reading, gold marks a saved verse and mint follows recitation. Open **Continue reading** in Quran to resume.
- **Continuous Quran reading** groups verses by page by default. Turn it off in Settings for individual verses. The translation button shows English below each ayah. Hide translation to return to the chosen layout.
- The circular play button streams a full surah recited by Yasser Al-Dosari. The active ayah is highlighted in both layouts. Drag the timeline or skip ten seconds in either direction. Scroll manually to pause following, then tap **Follow recitation** to return to the active ayah. Reading a saved ayah does not seek the recording to that ayah.
- Recitation continues when you leave the reader or lock the phone. Use the lock screen, iOS Control Center or Android media controls to pause, resume, rewind 15 seconds or skip ahead 10 seconds. Rewinding near the beginning returns to the start of the surah and preserves the current play or pause state. Open the Quran tab and tap the current surah to return to the reader. Tap **Pause** to pause playback. Starting another surah replaces the current recording.
- The [Quran package](https://pub.dev/packages/quran) provides Arabic text and the optional English translation offline. Recordings stream from [MP3Quran](https://www.mp3quran.net/). [Ayah timings](https://docs.mp3quran.net/sync-with-timings) for `yasser-dosari/r1` are bundled as [verse number, start time in milliseconds] in audio order, including repeats. The app includes Alexandria for the interface, Scheherazade New for Quranic marks and Amiri Quran for adhkar. Their open font licenses are in [assets/fonts](assets/fonts).

### Adhkar and tasbih

- Open morning or evening adhkar from Home or the Adhkar tab. Use **Next** as you read. Finish the last item to record the day. The two streaks are independent and count once per local day. An unfinished collection resumes until midnight. The seven circles show the past week, with today outlined. The daily goal fills as you complete each reading. A flame appears when your streak grows. Repeat readings show a confirmation without adding another day. Reduce Motion keeps the flame still.
- Tap the bell on the Adhkar tab to manage morning and evening reminders separately. Both start enabled. After you grant notification access and load prayer times, the app schedules reminders 15 minutes after Fajr and Asr. For unfinished readings it also schedules warnings 15 minutes before sunrise and Maghrib. Very short windows use closer spacing or a single reminder.
- Tapping an alert opens the relevant reading. Finishing it cancels its remaining alerts for the day. If a streak from yesterday is still at risk, one combined reminder at 10 PM on the device clock lists the unfinished readings. Completing a reading after the preferred window still counts until local midnight.
- Tap Daily dhikr to open the counter for that phrase. Choose a personal goal, tap to count and use Undo for accidental taps. Reset clears today’s count for the selected phrase after confirmation. Each tap lights a bead. The flower blooms in gold at the end of a round. Reduce Motion disables the pulse. Changing the goal recalculates the flowers from the current count.

### Location, alerts and widgets

Prayer times work with an automatic location or a manually selected city. Tap **Choose city**, search by city and country, review the match and confirm. Tap the next prayer card in Prayer to change it later. The app saves manual selections on this device. Qibla uses device location independently of the prayer city. Without a heading sensor the dial shows the clockwise bearing from true north. In iOS Simulator set a fixed location, then tap **Refresh location** on the dial. With a live heading it switches to turn guidance.

Switching tabs keeps the Qibla bearing in memory. Returning within five minutes rechecks permission and reuses the bearing. After that, the app refreshes the location on return. If a refresh fails temporarily, the dial labels the last known bearing and offers a retry. A bearing more than 30 minutes old is discarded on refresh. Disabling location services or revoking permission clears the bearing on the next check.

The app sends coordinates to [AlAdhan](https://aladhan.com/prayer-times-api) for calendar times. The countdown, notifications and widget use the returned time zone. Pull down in Prayer to update the schedule after travel. Today's times stay visible during a routine refresh. Prayer and Qibla share a pending location request and retry a temporary provider failure once. A failed calendar request has a separate retry message.

The home-screen widget uses an emerald background with a gold highlight for the next prayer. Android requests a fixed 4 × 1 layout. Remove and re-add a previously installed widget if it still takes up two rows. The [launcher grid](https://developer.android.com/develop/ui/views/appwidgets/layouts) determines the actual dimensions. On iOS, choose small for the next prayer or medium for all five times. Both show a countdown. The widgets refresh from the saved calendar at prayer changes and midnight. The phone may delay updates while asleep.

The app schedules up to seven calendar days on Android. On iOS, prayer and adhkar alerts share a queue of 60 upcoming events, about four days when all reminders are enabled. Reopen with internet access to renew the schedule.

1. Open **Prayer → Prayer alerts**. Athan and the five-minute reminder have separate switches.
2. If Prayer alerts shows an access warning, use its settings link. The app rechecks on return.
3. Open the app before the next prayer, return to the Home Screen, then lock the phone. Verify sound at prayer time with notification volume raised, silent mode off and Focus off. Android uses the bundled recording, subject to channel settings. iOS uses a 21.9-second excerpt to meet [Apple’s notification sound limit](https://developer.apple.com/documentation/usernotifications/unnotificationsound).
4. Check a real five-minute reminder and athan, then repeat after an Android reboot. Compare the home-screen widget with the Prayer tab. Check the highlight after a prayer and the date after midnight.
5. Turn off location services, deny access, then restore it in phone settings. Check that each action shows the right recovery option and that the app rechecks on return. Verify Qibla alignment and vibration on a physical device.

## Development and distribution

Run `flutter pub get`, `flutter analyze` and `flutter test`. For screen previews run `flutter test --dart-define=PREVIEWS=true test/mobile_test.dart`. The PNGs in `build/previews` use sample prayer times.

Before physical iPhone deployment, select a signing team for Runner and PrayerWidget and provision a shared App Group. Replace the example bundle IDs in the Xcode project and keep the shared group identical in Runner.entitlements, PrayerWidget.swift and outer_view.dart. Both targets use the same entitlements file. Update the extension’s marketing and build versions alongside Runner. Android release signing still needs a production key before distribution.
