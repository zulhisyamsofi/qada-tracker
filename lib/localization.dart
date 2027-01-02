import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// A count with thousands separators, such as 3,842.
String formatCount(BuildContext context, int count) =>
    NumberFormat.decimalPattern(
      Localizations.localeOf(context).languageCode,
    ).format(count);

String tr(BuildContext context, String text) {
  if (Localizations.localeOf(context).languageCode != 'ms') return text;
  final exact = malay[text];
  if (exact != null) return exact;
  for (final entry in _patterns) {
    final match = entry.$1.firstMatch(text);
    if (match != null) {
      var i = 0;
      return entry.$2.replaceAllMapped(RegExp(r'\{value\}'), (_) {
        final value = match.group(++i) ?? '';
        return malay[value] ?? value;
      });
    }
  }
  if (text.contains('\n')) {
    return text.split('\n').map((line) => tr(context, line)).join('\n');
  }
  return text
      .replaceAll(', today', malay[', today']!)
      .replaceAll(', opens Today', malay[', opens Today']!)
      .replaceAll(
        ', has unrecorded prayers, needs review',
        malay[', has unrecorded prayers, needs review']!,
      )
      .replaceAll(
        ', exempt, no prayers required',
        malay[', exempt, no prayers required']!,
      );
}

final _patterns = malay.entries
    .where((e) => e.key.contains('{value}'))
    .map(
      (e) => (
        RegExp(
          '^${e.key.split('{value}').map(RegExp.escape).join('(.*?)')}\$',
          dotAll: true,
        ),
        e.value,
      ),
    )
    .toList();

const malay = <String, String>{
  "Preferences": "Pilihan",
  "Prayer & tracking": "Solat & rekod",
  "Backups": "Sandaran",
  "Last exported {value}": "Terakhir dieksport pada {value}",
  "Automatic backup": "Sandaran automatik",
  "When phone backup is on, Android saves your records to your Google account and can restore them after a reinstall.":
      "Apabila sandaran telefon dihidupkan, Android menyimpan rekod anda ke akaun Google anda dan boleh memulihkannya selepas pemasangan semula.",
  "Records in this browser": "Rekod dalam pelayar ini",
  "This browser keeps your records until you clear its data.":
      "Pelayar ini menyimpan rekod anda sehingga anda memadamkan datanya.",
  "This browser may clear your records if you do not open the app for a while. Export a backup regularly.":
      "Pelayar ini mungkin memadamkan rekod anda jika anda lama tidak membuka aplikasi. Eksport sandaran secara berkala.",
  "Tools & help": "Alat & bantuan",
  "Privacy & data": "Privasi & data",
  "Learn where records are stored and how to remove them.":
      "Ketahui tempat rekod disimpan dan cara memadamkannya.",
  "Save a copy of your journal and settings.":
      "Simpan salinan jurnal dan tetapan anda.",
  "Replace this journal with a saved backup.":
      "Gantikan jurnal ini dengan sandaran yang disimpan.",
  "Notification status": "Status pemberitahuan",
  "History, {value} missed prayers awaiting qada":
      "Sejarah, {value} solat tertinggal menunggu qada",
  "{value} missed prayers awaiting qada":
      "{value} solat tertinggal menunggu qada",
  "Missed prayers awaiting qada on past dates":
      "Solat tertinggal yang belum diqada pada tarikh terdahulu",
  "{value}: Done": "{value}: Selesai",
  "{value}: Missed": "{value}: Tertinggal",
  "{value} · outstanding qada": "{value} · baki qada",
  "No dated missed prayers for this prayer.":
      "Tiada rekod solat tertinggal bertarikh untuk solat ini.",
  "Earlier unlinked replacements may already cover some dates. Link an existing replacement when recording Done.":
      "Qada terdahulu yang belum dipautkan mungkin meliputi sesetengah tarikh. Pautkan qada sedia ada apabila memilih Selesai.",
  "Open date": "Buka tarikh",
  "Close": "Tutup",
  "Qada & Progress": "Qada & Kemajuan",
  "Review your History": "Semak Sejarah anda",
  "Record your daily prayers, revisit earlier dates in History, and track replacements and progress in Qada.":
      "Rekod solat harian, semak tarikh terdahulu dalam Sejarah, serta jejaki qada dan kemajuan dalam Qada.",
  "Use Today, Qada, History, and Settings at the bottom. The tour never changes your prayer records.":
      "Gunakan Hari Ini, Qada, Sejarah dan Tetapan di bawah. Panduan ini tidak mengubah rekod solat anda.",
  "Choose Done after praying, or Missed if you missed a prayer. Tap the selected button again to leave it Unrecorded. Done on a missed prayer records its qada completion.":
      "Pilih Selesai selepas bersolat, atau Tertinggal jika terlepas solat. Tekan butang yang dipilih sekali lagi untuk kembali ke Belum direkod. Selesai pada solat tertinggal merekod qada yang ditunaikan.",
  "Missed saves immediately. Today’s Done action is available after the prayer time starts. Exempt dates and tracking pauses are managed in Settings.":
      "Tertinggal disimpan serta-merta. Selesai untuk hari ini tersedia selepas masuk waktu solat. Tarikh dikecualikan dan jeda rekod diurus dalam Tetapan.",
  "Open Settings → Prayer times & location to choose a Malaysian place or use your device location. Prayer times appear on Today.":
      "Buka Tetapan → Waktu solat & lokasi untuk memilih tempat di Malaysia atau lokasi peranti. Waktu solat dipaparkan pada Hari Ini.",
  "Language, theme, dark mode, prayer tracking, reminders, backups, and help are grouped in Settings.":
      "Bahasa, tema, mod gelap, rekod solat, peringatan, sandaran dan bantuan dikelompokkan dalam Tetapan.",
  "Past dates show a red badge counting missed prayers awaiting qada. The History badge adds these counts together. Unrecorded prayers do not add a badge. A checkmark means all five prayers are performed or qada completed.":
      "Tarikh terdahulu memaparkan lencana merah yang mengira solat tertinggal menunggu qada. Lencana Sejarah menjumlahkan kiraan ini. Solat belum direkod tidak menambah lencana. Tanda semak bermakna kelima-lima solat telah ditunaikan atau qada selesai.",
  "Select a date to edit its prayers using Done and Missed. Completed qada is excluded from pending counts. Tap today’s calendar date to return to Today.":
      "Pilih tarikh untuk mengemas kini solat menggunakan Selesai dan Tertinggal. Qada selesai tidak termasuk dalam kiraan tertunggak. Tekan tarikh hari ini untuk kembali ke Hari Ini.",
  "Tap a prayer’s outstanding balance to see its missed dates, newest first. Open a date in History and choose Done after completing its qada.":
      "Tekan baki qada solat untuk melihat tarikh tertinggal, yang terbaharu dahulu. Buka tarikh dalam Sejarah dan pilih Selesai selepas menunaikan qada.",
  "Settings contains language, theme, dark mode, location, menstrual-period dates, reminder controls, manual backups, and the app walkthrough.":
      "Tetapan mengandungi bahasa, tema, mod gelap, lokasi, tarikh haid, kawalan peringatan, sandaran manual dan panduan aplikasi.",
  "Backups include your records and settings. Restore asks before replacing the current journal. You can replay this tour from Settings.":
      "Sandaran merangkumi rekod dan tetapan anda. Pemulihan meminta pengesahan sebelum menggantikan jurnal semasa. Anda boleh mengulang panduan ini daripada Tetapan.",

  'Today': 'Hari Ini',
  'History': 'Sejarah',
  'Qada': 'Qada',
  'Progress': 'Kemajuan',
  'Settings': 'Tetapan',
  'Language / Bahasa': 'Bahasa / Language',
  'Cancel': 'Batal',
  'Confirm': 'Sahkan',
  'Save': 'Simpan',
  'Done': 'Selesai',
  'Missed': 'Tertinggal',
  'OK': 'OK',
  'Next': 'Seterusnya',
  'Back': 'Kembali',
  'Retry': 'Cuba lagi',
  'Remove': 'Buang',
  'Resume': 'Sambung',
  'Undo': 'Buat asal',
  'Saving…': 'Menyimpan…',
  'Performed': 'Ditunaikan',
  'Unrecorded': 'Belum direkod',
  'Missed · added to qada': 'Tertinggal · ditambah ke qada',
  'Exempt · no qada': 'Dikecualikan · tiada qada',
  'Exempt': 'Dikecualikan',
  'Unrecorded · needs review': 'Belum direkod · perlu disemak',
  'Mark missed': 'Tandakan tertinggal',
  'Mark performed': 'Tandakan ditunaikan',
  'Leave unrecorded': 'Biarkan belum direkod',
  'Mark required (unrecorded)': 'Tandakan wajib (belum direkod)',
  'Your prayer journal': 'Jurnal solat anda',
  'Your journal, your way': 'Jurnal mengikut cara anda',
  'Stored on this phone. No account or tracking.':
      'Disimpan pada telefon ini. Tiada akaun atau penjejakan.',
  'A small moment to reflect and keep track.':
      'Luangkan masa untuk muhasabah dan merekod solat.',
  'No prayers to record today': 'Tiada solat untuk direkod hari ini',
  'Today is exempt. Your previous records are preserved.':
      'Hari ini dikecualikan. Rekod terdahulu dikekalkan.',
  'Manage exemptions': 'Urus pengecualian',
  '{value} of {value} prayers recorded today':
      '{value} daripada {value} solat direkod hari ini',
  '{value} of {value} required prayers performed':
      '{value} daripada {value} solat wajib ditunaikan',
  '{value} {value} exempt today': '{value} solat dikecualikan hari ini',
  'Tracking since {value}': 'Mula merekod pada {value}',
  '{value} day needs review': '{value} hari perlu disemak',
  '{value} days need review': '{value} hari perlu disemak',
  'Tap today’s date to open Today.':
      'Tekan tarikh hari ini untuk membuka Hari Ini.',
  'Past days with unrecorded prayers':
      'Hari terdahulu dengan solat belum direkod',
  'Shaded dates are exempt': 'Tarikh berlorek dikecualikan',
  'Your prayer history will appear here tomorrow.':
      'Sejarah solat anda akan dipaparkan di sini esok.',
  'Record today’s prayers on Today. You can select an earlier date to add older records.':
      'Rekod solat hari ini di Hari Ini. Pilih tarikh terdahulu untuk menambah rekod lama.',
  'Go to Today': 'Ke Hari Ini',
  'Choose a date': 'Pilih tarikh',
  'A moment to review': 'Masa untuk menyemak',
  'Review unrecorded days': 'Semak hari belum direkod',
  'Only confirmed misses add to your qada balance.':
      'Hanya solat yang disahkan tertinggal ditambah ke baki qada.',
  'Unrecorded prayers are not qada debt.':
      'Solat belum direkod bukan hutang qada.',
  'You’re all caught up. No previous days need review.':
      'Semua sudah disemak. Tiada hari terdahulu perlu disemak.',
  'Remaining missed': 'Baki tertinggal',
  'Remaining performed': 'Baki ditunaikan',
  'Confirm remaining prayers?': 'Sahkan baki solat?',
  'Mark {value} as missed?': 'Tandakan {value} sebagai tertinggal?',
  'This will count toward your outstanding {value} qada.':
      'Ini akan ditambah ke baki qada {value} anda.',
  'Mark every unrecorded prayer on {value} as {value}?':
      'Tandakan semua solat belum direkod pada {value} sebagai {value}?',
  'Make room for progress': 'Langkah menuju kemajuan',
  'Your confirmed replacements, one at a time.':
      'Rekod penggantian solat anda satu demi satu.',
  'Outstanding qada': 'Baki qada',
  'How outstanding qada is calculated': 'Cara baki qada dikira',
  'Starting balances + confirmed misses − replacements. Unrecorded prayers are excluded.':
      'Baki permulaan + solat disahkan tertinggal − penggantian. Solat belum direkod tidak dikira.',
  '{value} outstanding': '{value} baki',
  'Record': 'Rekod',
  'Record {value} qada': 'Rekod qada {value}',
  'Replacements completed': 'Penggantian ditunaikan',
  'Replacement history': 'Sejarah penggantian',
  '1 {value} qada recorded.': '1 qada {value} direkod.',
  'Record one {value} qada completed': 'Rekod satu qada {value} ditunaikan',
  'Undo replacement?': 'Batalkan penggantian?',
  'Return {value} {value} to your outstanding balance?':
      'Kembalikan {value} {value} ke baki qada anda?',
  'No replacements recorded yet. Completing qada keeps the original missed prayer in your journal.':
      'Belum ada penggantian direkod. Qada mengekalkan rekod asal solat tertinggal dalam jurnal.',
  'Every step counts': 'Setiap langkah bermakna',
  'Reflect on your records, without scores or penalties.':
      'Semak rekod anda tanpa markah atau penalti.',
  'This week · Monday onwards': 'Minggu ini · mulai Isnin',
  'Prayers performed': 'Solat ditunaikan',
  'Qada replacements completed': 'Penggantian qada ditunaikan',
  'Unrecorded prayers': 'Solat belum direkod',
  '{value} fully completed days': '{value} hari lengkap',
  'Includes today. These are not counted as missed.':
      'Termasuk hari ini. Ini tidak dikira sebagai tertinggal.',
  'Notifications': 'Pemberitahuan',
  'Prayer-time notifications': 'Pemberitahuan waktu solat',
  'Alerts for your selected prayers.': 'Peringatan untuk solat yang dipilih.',
  'Daily check-in reminder': 'Peringatan rekod harian',
  'Daily check-in time': 'Waktu peringatan harian',
  'Notify me for': 'Ingatkan saya untuk',
  'No prayer alerts selected.': 'Tiada peringatan solat dipilih.',
  'All reminders are off.': 'Semua peringatan dimatikan.',
  'Unmarked prayer reminder': 'Peringatan solat belum ditandakan',
  '15 minutes before a prayer’s time ends, or before midnight for Isyak, if you haven’t marked it.':
      '15 minit sebelum waktu solat tamat, atau sebelum tengah malam bagi Isyak, jika anda belum menandakannya.',
  'Unmarked prayer reminders are blocked in Android settings.':
      'Peringatan solat belum ditandakan disekat dalam tetapan Android.',
  'Get an alert at each of the five prayer times, and a question 15 minutes before a prayer’s time ends if you haven’t marked it. Choose the place whose timetable you want to follow.':
      'Terima peringatan pada setiap lima waktu solat, dan satu soalan 15 minit sebelum waktu solat tamat jika anda belum menandakannya. Pilih tempat yang jadualnya ingin anda ikuti.',
  '{value} · phone local time': '{value} · waktu tempatan telefon',
  '{value} · if any of today’s prayers are still unrecorded.':
      '{value} · jika ada solat hari ini belum direkod.',
  'Choose prayer-time alerts, a daily check-in, or both. Android permission alone does not turn these reminders on.':
      'Pilih peringatan waktu solat, rekod harian, atau kedua-duanya. Kebenaran Android sahaja tidak mengaktifkan peringatan ini.',
  'Allow alarms & reminders': 'Benarkan penggera & peringatan',
  'Android notification settings': 'Tetapan pemberitahuan Android',
  'Android notification permission is blocked.':
      'Kebenaran pemberitahuan Android disekat.',
  'The Prayer times notification channel is blocked.':
      'Saluran pemberitahuan waktu solat disekat.',
  'Daily check-in notifications are blocked in Android settings.':
      'Pemberitahuan rekod harian disekat dalam tetapan Android.',
  'Allow alarms & reminders for on-time delivery. Android may delay or skip inexact alerts.':
      'Benarkan penggera dan peringatan untuk penghantaran tepat waktu. Android mungkin melambatkan peringatan yang tidak tepat.',
  'Notifications are blocked. Enable them in Android notification settings.':
      'Pemberitahuan disekat. Aktifkannya dalam tetapan pemberitahuan Android.',
  'Reminders are available on Android.': 'Peringatan tersedia pada Android.',
  'Unable to update notification settings. Please try again.':
      'Tetapan pemberitahuan tidak dapat dikemas kini. Sila cuba lagi.',
  'Menstrual period & tracking pause': 'Tempoh haid & jeda rekod',
  'Set your menstrual period dates so prayers are excluded from tracking and qada.':
      'Tetapkan tarikh haid supaya solat dikecualikan daripada rekod dan qada.',
  'Set your menstrual period dates to exclude prayers from tracking and qada. Dates are confirmed by you; the app does not predict your cycle. Existing performed and missed records stay unchanged.':
      'Tetapkan tarikh haid untuk mengecualikan solat daripada rekod dan qada. Anda mengesahkan tarikh sendiri; aplikasi tidak meramal kitaran haid. Rekod solat ditunaikan dan tertinggal dikekalkan.',
  'Add period dates': 'Tambah tarikh haid',
  'Choose menstrual period dates': 'Pilih tarikh haid',
  'Confirm exempt dates?': 'Sahkan tarikh pengecualian?',
  'Pause tracking': 'Jeda rekod',
  'Pause tracking from today': 'Jeda rekod mulai hari ini',
  'Resume tracking': 'Sambung rekod',
  'Confirm pause': 'Sahkan jeda',
  'First exempt prayer': 'Solat pertama dikecualikan',
  'First prayer to track': 'Solat pertama untuk direkod',
  'Tomorrow': 'Esok',
  'Ongoing until you resume': 'Berterusan sehingga anda menyambung',
  'No exempt date ranges or ongoing pause.':
      'Tiada julat tarikh pengecualian atau jeda aktif.',
  'Choose the first exempt prayer today. Earlier prayers and existing performed/missed records stay unchanged. The pause continues until you resume.':
      'Pilih solat pertama yang dikecualikan hari ini. Solat sebelumnya serta rekod ditunaikan/tertinggal dikekalkan. Jeda berterusan sehingga anda menyambung.',
  'Choose the first prayer to track today. Earlier prayers remain exempt. Existing confirmations stay unchanged.':
      'Pilih solat pertama untuk direkod hari ini. Solat sebelumnya kekal dikecualikan. Rekod disahkan dikekalkan.',
  'Silence prayer alerts for exempt prayers':
      'Senyapkan peringatan solat dikecualikan',
  'Daily check-ins also ignore exempt prayers. Your reminder preferences are kept for when tracking resumes.':
      'Peringatan harian juga mengabaikan solat dikecualikan. Pilihan peringatan disimpan untuk apabila rekod disambung.',
  'Remove this exempt period?': 'Buang tempoh pengecualian ini?',
  'Unrecorded prayers in this period will need review again. Existing performed, missed, and individually exempt records stay unchanged.':
      'Solat belum direkod dalam tempoh ini perlu disemak semula. Rekod ditunaikan, tertinggal dan pengecualian individu dikekalkan.',
  '{value} · from {value}': '{value} · mulai {value}',
  '{value} · through {value}': '{value} · hingga {value}',
  'App walkthrough': 'Panduan aplikasi',
  'A guided tour of the screens and controls.':
      'Panduan skrin dan kawalan aplikasi.',
  'Dark mode': 'Mod gelap',
  'Softer tones for your evening check-in.':
      'Warna lembut untuk rekod pada waktu malam.',
  'Switch to light mode': 'Tukar ke mod cerah',
  'Switch to dark mode': 'Tukar ke mod gelap',
  'Home-screen widgets': 'Widget skrin utama',
  'Five prayer buttons. Tap to mark done.':
      'Lima butang solat. Tekan untuk menandakan selesai.',
  'Add your prayer widget': 'Tambah widget solat anda',
  'Prayer times & location': 'Waktu solat & lokasi',
  'Choose your prayer-time location': 'Pilih lokasi waktu solat',
  'Place': 'Tempat',
  'Use device location': 'Guna lokasi peranti',
  'Refresh times': 'Muat semula waktu',
  'Prayer-time place': 'Lokasi waktu solat',
  'Loading prayer times…': 'Memuatkan waktu solat…',
  'Prayer times could not load. You can still mark your prayers.':
      'Waktu solat tidak dapat dimuatkan. Anda masih boleh menandakan solat.',
  'Zone {value} · Times shown in {value}':
      'Zon {value} · Waktu dipaparkan dalam {value}',
  'Times appear beside each prayer on Today. Choose a Malaysian place or use your current location.':
      'Waktu dipaparkan di sebelah setiap solat di Hari Ini. Pilih tempat di Malaysia atau gunakan lokasi semasa.',
  'Location is requested only when you tap this button. The selected coordinates are sent to WaktuSolat to find the Malaysian prayer zone.':
      'Lokasi diminta hanya apabila anda menekan butang ini. Koordinat dihantar ke WaktuSolat untuk mendapatkan zon solat Malaysia.',
  'Unable to load prayer times. Check your connection or choose another place.':
      'Waktu solat tidak dapat dimuatkan. Semak sambungan atau pilih tempat lain.',
  'Could not complete this action. Choose a place or try again.':
      'Tindakan tidak dapat diselesaikan. Pilih tempat atau cuba lagi.',
  'Downloaded through {value}.': 'Dimuat turun melalui {value}.',
  'Source: WaktuSolat API · JAKIM zone timetable. Check the selected zone against your local mosque or e-Solat, especially near zone boundaries.':
      'Sumber: API WaktuSolat · Jadual zon JAKIM. Semak zon yang dipilih dengan masjid setempat atau e-Solat, terutamanya berhampiran sempadan zon.',
  'Past qada starting balances': 'Baki permulaan qada terdahulu',
  'Optional counts from before you began tracking.':
      'Bilangan pilihan sebelum anda mula merekod.',
  'Starting qada balances': 'Baki permulaan qada',
  'Only enter prayers owed before tracking began. Daily confirmed misses are added separately.':
      'Masukkan hanya hutang solat sebelum mula merekod. Solat harian disahkan tertinggal ditambah secara berasingan.',
  'Enter a whole number from 0 to 1 billion.':
      'Masukkan nombor bulat dari 0 hingga 1 bilion.',
  'Enter a whole number from 1 to {value}.':
      'Masukkan nombor bulat dari 1 hingga {value}.',
  'Manual backups': 'Sandaran manual',
  'Export backup': 'Eksport sandaran',
  'Restore backup': 'Pulihkan sandaran',
  'Backup exported. Keep it somewhere safe.':
      'Sandaran dieksport. Simpan di tempat yang selamat.',
  'Backup restored.': 'Sandaran dipulihkan.',
  'Replace your journal?': 'Gantikan jurnal anda?',
  'Replace and restore': 'Ganti dan pulihkan',
  'Restore {value} recorded days and {value} replacement entries? All current records and settings will be replaced. You can undo this in Settings.':
      'Pulihkan {value} hari rekod dan {value} entri penggantian? Semua rekod dan tetapan semasa akan diganti. Anda boleh membatalkannya di Tetapan.',
  'Save a copy': 'Simpan salinan',
  'Copy saved. Keep it somewhere safe.':
      'Salinan disimpan. Simpan di tempat yang selamat.',
  'No stored journal was found.': 'Tiada jurnal tersimpan ditemui.',
  'Undo last restore': 'Batalkan pemulihan terakhir',
  'Undo last restore?': 'Batalkan pemulihan terakhir?',
  'Bring back the journal replaced on {value}.':
      'Kembalikan jurnal yang diganti pada {value}.',
  'Bring back {value} recorded days and {value} replacement entries? The current journal is kept, so you can switch back.':
      'Kembalikan {value} hari rekod dan {value} entri penggantian? Jurnal semasa disimpan, jadi anda boleh menukar semula.',
  'Bring back': 'Kembalikan',
  'Previous journal is back.': 'Jurnal sebelumnya telah dikembalikan.',
  'Export a backup regularly and keep it somewhere safe. Backups contain your personal prayer records in plain text. Restore replaces your current journal.':
      'Eksport sandaran secara berkala dan simpan dengan selamat. Sandaran mengandungi rekod solat peribadi dalam teks biasa. Pemulihan menggantikan jurnal semasa.',
  'Balance conflict': 'Konflik baki',
  'Unable to open your journal. Your stored data has not been reset.':
      'Jurnal tidak dapat dibuka. Data tersimpan anda tidak dipadam.',
  'Skip tour': 'Langkau panduan',
  'Get started': 'Mula',
  'Enable & continue': 'Aktifkan & teruskan',
  'Step {value} of {value}': 'Langkah {value} daripada {value}',
  'Welcome to your prayer journal': 'Selamat datang ke jurnal solat anda',
  'Record a prayer on Today': 'Rekod solat di Hari Ini',
  'Prayer-time reminders': 'Peringatan waktu solat',
  'Maintain your History': 'Urus Sejarah anda',
  'Keep your qada balance': 'Urus baki qada anda',
  'See your Progress': 'Lihat Kemajuan anda',
  'Make it yours in Settings': 'Sesuaikan melalui Tetapan',
  'Keep track of your five daily prayers, review earlier days, and record qada replacements. This short tour shows you where to tap.':
      'Rekod lima solat harian, semak hari terdahulu dan rekod penggantian qada. Panduan ringkas ini menunjukkan tempat untuk ditekan.',
  'Use the four tabs at the bottom to move around. The tour never changes your prayer records.':
      'Gunakan empat tab di bawah untuk navigasi. Panduan ini tidak mengubah rekod solat anda.',
  'Tap a prayer’s checkbox after performing it. Tap again to return it to Unrecorded. You can record today’s prayers once their prayer time has started. For a missed prayer, check its box after completing qada; it will show Qada completed.':
      'Tekan kotak solat selepas menunaikannya. Tekan sekali lagi untuk kembali ke Belum direkod. Solat hari ini boleh direkod selepas masuk waktunya. Untuk solat tertinggal, tandakan kotaknya selepas menunaikan qada; label akan berubah kepada Qada selesai.',
  'Get an alert at each of the five prayer times. Choose the place whose timetable you want to follow.':
      'Terima peringatan pada setiap lima waktu solat. Pilih lokasi jadual waktu yang ingin diikuti.',
  'Available on Android.': 'Tersedia pada Android.',
  'Five daily alerts. Turn off anytime in Settings.':
      'Lima peringatan harian. Matikan pada bila-bila masa dalam Tetapan.',
  'For precise timing, also allow alarms & reminders. Android may delay alerts without this access.':
      'Untuk waktu tepat, benarkan juga penggera dan peringatan. Android mungkin melambatkan peringatan tanpa akses ini.',
  'Could not save your tour preference. Please try again.':
      'Pilihan panduan tidak dapat disimpan. Sila cuba lagi.',
  'Could not save reminder settings. Please try again.':
      'Tetapan peringatan tidak dapat disimpan. Sila cuba lagi.',
  "Daily prayer progress": "Kemajuan solat harian",
  "Could not open Android alarm settings. You can try later in Settings.":
      "Tetapan penggera Android tidak dapat dibuka. Cuba lagi melalui Tetapan.",
  "Could not open Android notification settings. You can try later in Settings.":
      "Tetapan pemberitahuan Android tidak dapat dibuka. Cuba lagi melalui Tetapan.",
  "Export a manual backup regularly. Restore replaces your journal after confirmation. You can replay this tour here with App walkthrough.":
      "Eksport sandaran manual secara berkala. Pemulihan menggantikan jurnal selepas pengesahan. Anda boleh mengulang panduan melalui Panduan aplikasi.",
  "History opens on yesterday for reviewing and correcting earlier days. Its red badge counts past days with unrecorded prayers; red rings identify those dates. Tap today’s calendar date to return to Today.":
      "Sejarah dibuka pada tarikh semalam untuk menyemak dan membetulkan hari terdahulu. Lencana merah mengira hari dengan solat belum direkod; bulatan merah menandakan tarikhnya. Tekan tarikh hari ini untuk kembali ke Hari Ini.",
  "Optional history before tracking began. Saving a prayer adds this day only; other earlier dates stay outside your totals.":
      "Sejarah pilihan sebelum mula merekod. Menyimpan solat hanya menambah hari ini; tarikh terdahulu yang lain tidak termasuk dalam jumlah anda.",
  "Prayer times appear beside each prayer. Tap the gear, then Prayer times & location in Settings to choose a Malaysian place or use your device location.":
      "Waktu dipaparkan di sebelah setiap solat. Tekan ikon tetapan, kemudian Waktu solat & lokasi untuk memilih tempat di Malaysia atau lokasi peranti.",
  "Progress shows weekly and monthly prayers performed, fully completed days, qada replacements, and unrecorded prayers.":
      "Kemajuan menunjukkan solat mingguan dan bulanan yang ditunaikan, hari lengkap, penggantian qada dan solat belum direkod.",
  "Qada includes only your starting balances and confirmed misses, minus replacements. Tap Record beside a prayer, enter a quantity, and save it after completing the replacements.":
      "Qada merangkumi baki permulaan dan solat disahkan tertinggal, ditolak penggantian. Tekan Rekod di sebelah solat, masukkan bilangan dan simpan selepas menunaikan penggantian.",
  "Reminders are selected for first-time setup. Enable & continue asks Android for notification permission. Skipping leaves your existing settings unchanged. You can disable reminders anytime in Settings → Notifications.":
      "Peringatan dipilih untuk persediaan kali pertama. Aktifkan & teruskan meminta kebenaran pemberitahuan Android. Melangkau mengekalkan tetapan sedia ada. Matikan pada bila-bila masa dalam Tetapan → Pemberitahuan.",
  "Tap the gear for past qada starting balances, appearance, the home-screen widget, and the Notifications group, including a daily check-in at your chosen time if any required prayer is still unrecorded.":
      "Tekan ikon tetapan untuk baki permulaan qada, paparan, widget dan Pemberitahuan, termasuk peringatan harian pada waktu pilihan jika ada solat wajib belum direkod.",
  "The next step lets you choose prayer-time reminders. You can change the place or use device location in Settings → Prayer times & location. Both reminder switches are together under Settings → Notifications.":
      "Langkah seterusnya membolehkan anda memilih peringatan waktu solat. Tukar tempat atau gunakan lokasi peranti dalam Tetapan → Waktu solat & lokasi. Kedua-dua suis peringatan berada dalam Tetapan → Pemberitahuan.",
  "The review prompt above History’s calendar opens earlier unrecorded prayers. Review one prayer at a time or confirm the remaining prayers together. Untouched dates before tracking began do not create debt.":
      "Pautan semakan di atas kalendar Sejarah membuka solat terdahulu yang belum direkod. Semak satu solat atau sahkan baki solat serentak. Tarikh sebelum mula merekod yang tidak diubah tidak mewujudkan hutang.",
  'Touch and hold an empty space on your home screen, choose Widgets, then find Qada Tracker. Drag the design you want onto your home screen. Tap a prayer to mark it done, and tap it again to undo.':
      'Tekan lama ruang kosong pada skrin utama, pilih Widget, kemudian cari Qada Tracker. Seret reka bentuk pilihan anda ke skrin utama. Tekan solat untuk menandanya selesai, dan tekan sekali lagi untuk buat asal.',
  'Choose a widget': 'Pilih widget',
  'Widgets use your colors from Appearance. You can add more than one.':
      'Widget menggunakan warna anda daripada Paparan. Anda boleh menambah lebih daripada satu.',
  'Tiles': 'Jubin',
  'All five prayers and their times. Tap a prayer to mark it done.':
      'Kelima-lima solat dan waktunya. Tekan solat untuk menandanya selesai.',
  'A slim bar. The current prayer opens wider.':
      'Bar nipis. Solat semasa dipaparkan lebih lebar.',
  'The smallest. Tap to mark the current prayer done.':
      'Paling kecil. Tekan untuk menanda solat semasa selesai.',
  'Now': 'Sekarang',
  'The current prayer large, with the other four below.':
      'Solat semasa dipaparkan besar, dengan empat yang lain di bawah.',
  'Rows': 'Baris',
  'A small Today screen, with Done and Missed for each prayer.':
      'Skrin Hari Ini yang kecil, dengan Selesai dan Tertinggal bagi setiap solat.',
  "Unrecorded totals help you find gaps to review. They are separate from missed prayers and never add to your qada balance.":
      "Jumlah belum direkod membantu mencari rekod untuk disemak. Ia berasingan daripada solat tertinggal dan tidak menambah baki qada.",
  "Use Undo in replacement history to correct an entry. Recording qada keeps the original miss and does not tick today’s prayer. Record becomes available when that prayer has an outstanding balance.":
      "Gunakan Buat asal dalam sejarah penggantian untuk membetulkan entri. Rekod qada mengekalkan rekod tertinggal asal dan tidak menandakan solat hari ini. Rekod tersedia apabila solat mempunyai baki qada.",
  "Use the three-dot menu beside a prayer to confirm a miss. An unticked prayer is unrecorded, never automatically missed. Manage menstrual period dates and tracking pauses in Settings.":
      "Gunakan menu tiga titik di sebelah solat untuk mengesahkan solat tertinggal. Kotak kosong bermaksud belum direkod, bukan tertinggal secara automatik. Urus tarikh haid dan jeda rekod dalam Tetapan.",
  "Invalid backup contents. No data was changed.":
      "Kandungan sandaran tidak sah. Tiada data diubah.",
  "Unsupported backup version.": "Versi sandaran tidak disokong.",
  "Choose a readable backup smaller than 10 MB.":
      "Pilih sandaran yang boleh dibaca dan lebih kecil daripada 10 MB.",
  "This file is not a valid Qada Tracker backup. Your records were not changed.":
      "Fail ini bukan sandaran Qada Tracker yang sah. Rekod anda tidak diubah.",
  "This backup has more entries than the app can open. Your records were not changed.":
      "Sandaran ini mempunyai lebih banyak entri daripada yang boleh dibuka oleh aplikasi. Rekod anda tidak diubah.",
  "Choose a valid daily reminder time.":
      "Pilih waktu peringatan harian yang sah.",
  "Choose the first prayer to track.": "Pilih solat pertama untuk direkod.",
  "Choose a date between 1 January 1900 and today.":
      "Pilih tarikh antara 1 Januari 1900 dan hari ini.",
  "Enter a nonnegative whole count for each prayer (maximum 1 billion).":
      "Masukkan bilangan bulat bukan negatif bagi setiap solat (maksimum 1 bilion).",
  "This change would make {value} negative. Undo the corresponding qada replacement first.":
      "Perubahan ini akan menjadikan baki {value} negatif. Batalkan penggantian qada yang berkenaan dahulu.",
  "The {value} prayer window is still open. {value} starts at {value} ({value}).":
      "Waktu solat {value} masih berlangsung. Waktu {value} bermula pada {value} ({value}).",
  "The Subuh prayer window is still open. Sunrise (Syuruk) is at {value} ({value}).":
      "Waktu solat Subuh masih berlangsung. Syuruk pada {value} ({value}).",
  "The {value} prayer window is still open. You can mark it missed once {value} starts tomorrow.":
      "Waktu solat {value} masih berlangsung. Anda boleh menandakan tertinggal apabila {value} bermula esok.",
  "{value} starts at {value} ({value}). You cannot mark it missed yet.":
      "Waktu {value} bermula pada {value} ({value}). Anda belum boleh menandakan tertinggal.",
  "{value} starts at {value} ({value}). You can mark it performed then.":
      "Waktu {value} bermula pada {value} ({value}). Anda boleh menandakan ditunaikan selepas itu.",
  "Choose a quantity between 1 and {value}.":
      "Pilih bilangan antara 1 hingga {value}.",
  "{value} – {value}\n\nUnrecorded prayers on these dates will be exempt. Existing performed and missed records will stay unchanged. Exempt prayers do not add qada or require review.":
      "{value} – {value}\n\nSolat belum direkod pada tarikh ini akan dikecualikan. Rekod ditunaikan dan tertinggal dikekalkan. Solat dikecualikan tidak menambah qada atau memerlukan semakan.",
  "History · {value} day needs review": "Sejarah · {value} hari perlu disemak",
  "History · {value} days need review": "Sejarah · {value} hari perlu disemak",
  "History, {value} past day with unrecorded prayers":
      "Sejarah, {value} hari terdahulu dengan solat belum direkod",
  "History, {value} past days with unrecorded prayers":
      "Sejarah, {value} hari terdahulu dengan solat belum direkod",
  "{value} performed": "{value} ditunaikan",
  "{value} exempt; no prayer to record":
      "{value} dikecualikan; tiada solat untuk direkod",
  "performed": "ditunaikan",
  "missed": "tertinggal",
  "unrecorded": "belum direkod",
  "Invalid calendar date.": "Tarikh kalendar tidak sah.",
  "Invalid exempt date range.": "Julat tarikh pengecualian tidak sah.",
  "Invalid prayer notification preferences.":
      "Pilihan pemberitahuan solat tidak sah.",
  "Invalid replacement entry.": "Entri penggantian tidak sah.",
  "Invalid replacement timestamp.": "Masa penggantian tidak sah.",
  "Invalid starting balance.": "Baki permulaan tidak sah.",
  "Invalid tracking start date.": "Tarikh mula merekod tidak sah.",
  "Missing starting balances.": "Baki permulaan tidak lengkap.",
  "Record date outside supported period.":
      "Tarikh rekod di luar tempoh yang disokong.",
  "Duplicate replacement entry.": "Entri penggantian berulang.",
  "Duplicate or overlapping ongoing tracking pauses.":
      "Jeda rekod berulang atau bertindih.",
  "This pause has already ended.": "Jeda ini telah tamat.",
  "Reminders are not available in this build.":
      "Peringatan tidak tersedia dalam versi ini.",
  "Prayer-time alerts are unavailable in this build.":
      "Peringatan waktu solat tidak tersedia dalam versi ini.",
  "Android could not schedule prayer-time alerts.":
      "Android tidak dapat menjadualkan peringatan waktu solat.",
  "Android could not schedule the reminder. Try reopening the app.":
      "Android tidak dapat menjadualkan peringatan. Cuba buka semula aplikasi.",
  "Unable to read Android notification settings.":
      "Tetapan pemberitahuan Android tidak dapat dibaca.",
  ", today": ", hari ini",
  ", opens Today": ", buka Hari Ini",
  ", has unrecorded prayers, needs review":
      ", ada solat belum direkod, perlu disemak",
  ", exempt, no prayers required": ", dikecualikan, tiada solat wajib",
  "Records": "Rekod",
  "Review your Records": "Semak Rekod anda",
  "Complete qada": "Tunaikan qada",
  "Qada completed": "Qada ditunaikan",
  "Undo qada": "Batalkan qada",
  "Undo qada?": "Batalkan qada?",
  "Record new completion": "Rekod penggantian baharu",
  "Earlier records": "Rekod terdahulu",
  "Earlier replacement · date not linked":
      "Penggantian terdahulu · tarikh belum dipaut",
  "No replacements recorded yet.": "Belum ada penggantian direkod.",
  "Confirmed misses minus completed replacements. Unrecorded prayers are excluded.":
      "Solat disahkan tertinggal ditolak penggantian ditunaikan. Solat belum direkod tidak dikira.",
  "Correct the original record?": "Betulkan rekod asal?",
  "Mark this prayer performed and remove its linked qada replacement? Your outstanding balance will stay unchanged.":
      "Tandakan solat ditunaikan dan buang penggantian qada yang dipaut? Baki qada kekal sama.",
  "This will reopen the missed prayer and restore one outstanding qada.":
      "Ini membuka semula solat tertinggal dan menambah satu baki qada.",
  "Use existing replacement: {value} × {value}":
      "Guna penggantian sedia ada: {value} × {value}",
  "For {value}": "Untuk {value}",
  "Already recorded this replacement? Use an existing entry to avoid counting it twice.":
      "Sudah merekod penggantian ini? Gunakan entri sedia ada supaya tidak dikira dua kali.",
  "No balance is available for a new completion. Review earlier replacement entries first.":
      "Tiada baki untuk penggantian baharu. Semak entri penggantian terdahulu dahulu.",
  "Choose a missed prayer that has not been replaced.":
      "Pilih solat tertinggal yang belum diganti.",
  "This replacement cannot cover the selected prayer.":
      "Penggantian ini tidak boleh dipaut kepada solat yang dipilih.",
  "Invalid or duplicate linked qada replacement.":
      "Penggantian qada dipaut tidak sah atau berulang.",
  "Records, {value} past day with unrecorded prayers":
      "Rekod, {value} hari terdahulu dengan solat belum direkod",
  "Records, {value} past days with unrecorded prayers":
      "Rekod, {value} hari terdahulu dengan solat belum direkod",
  "Records · {value} day needs review": "Rekod · {value} hari perlu disemak",
  "Records · {value} days need review": "Rekod · {value} hari perlu disemak",
  "Missed prayer records": "Rekod solat tertinggal",
  "Complete a specific prayer below. Earlier unlinked replacements may already cover some records.":
      "Tunaikan qada bagi solat tertentu di bawah. Penggantian terdahulu yang belum dipaut mungkin telah meliputi sesetengah rekod.",
  "Preserved older balances + confirmed misses − completed replacements. Unrecorded prayers are excluded.":
      "Baki terdahulu dikekalkan + solat disahkan tertinggal − penggantian ditunaikan. Solat belum direkod tidak dikira.",
  "Undo qada and change this record?": "Batalkan qada dan ubah rekod ini?",
  "The linked replacement will be removed and this prayer will become unrecorded.":
      "Penggantian dipaut akan dibuang dan solat ini menjadi belum direkod.",
  "Use the three tabs at the bottom to move around. The tour never changes your prayer records.":
      "Gunakan tiga tab di bawah untuk navigasi. Panduan ini tidak mengubah rekod solat anda.",
  "Keep track of your five daily prayers, review earlier days, and complete qada directly from a missed prayer. This short tour shows you where to tap.":
      "Rekod lima solat harian, semak hari terdahulu dan tunaikan qada terus dari solat tertinggal. Panduan ini menunjukkan tempat untuk ditekan.",
  "Records opens on yesterday for reviewing and correcting earlier days. Its red badge counts past days with unrecorded prayers; red rings identify those dates. Tap today’s calendar date to return to Today.":
      "Rekod dibuka pada tarikh semalam untuk menyemak hari terdahulu. Lencana merah mengira hari dengan solat belum direkod; bulatan merah menandakan tarikhnya. Tekan tarikh hari ini untuk kembali ke Hari Ini.",
  "The review prompt above Records’ calendar opens earlier unrecorded prayers. Review one prayer at a time or confirm the remaining prayers together. Untouched dates before tracking began do not create debt.":
      "Pautan semakan di atas kalendar Rekod membuka solat terdahulu yang belum direkod. Semak satu solat atau sahkan baki solat serentak. Tarikh sebelum mula merekod yang tidak diubah tidak mewujudkan hutang.",
  "Tap the gear for language, appearance, the home-screen widget, and the Notifications group, including a daily check-in at your chosen time if any required prayer is still unrecorded.":
      "Tekan ikon tetapan untuk bahasa, paparan, widget dan pemberitahuan, termasuk peringatan harian pada waktu pilihan jika ada solat wajib belum direkod.",
  ', all five prayers completed': ', kelima-lima solat selesai',
  'Appearance': 'Penampilan',
  'Theme': 'Tema',
  'Colors': 'Warna',
  'Mint and forest': 'Pudina dan hijau hutan',
  'Blue and yellow': 'Biru dan kuning',
  'Teal and mango': 'Biru kehijauan dan mangga',
  'Green and lime': 'Hijau dan limau',
  'Navy and pink': 'Biru laut dan merah jambu',
  'Plum and lilac': 'Ungu dan lilac',
  'Charcoal and sand': 'Arang dan pasir',
  'White and mint': 'Putih dan pudina',
  'White and blue': 'Putih dan biru',
  'Mint grid': 'Grid pudina',
  'Grid': 'Grid',
  'Ring': 'Lingkaran',
  'Original': 'Asal',
  'Not yet': 'Belum masuk waktu',
  'Since {value}': 'Sejak {value}',
  'All recorded': 'Semua direkod',
  '{value} is next': '{value} seterusnya',
  'Tap a prayer on the ring to mark it done.':
      'Tekan solat pada lingkaran untuk menandakan selesai.',
  'Nothing left to make up.': 'Tiada solat untuk diqada.',
  '1 prayer to make up': '1 solat perlu diqada',
  '{value} prayers to make up': '{value} solat perlu diqada',
  'prayer to make up': 'solat perlu diqada',
  'prayers to make up': 'solat perlu diqada',
  'to make up': 'perlu diqada',
  '{value} made up': '{value} sudah diqada',
  'Made up': 'Sudah qada',
  'made up': 'diqada',
  'Show all {value}': 'Tunjuk semua {value}',
  'Show fewer': 'Tunjuk kurang',
  'Older qada': 'Qada terdahulu',
  'Add older qada': 'Tambah qada terdahulu',
  'Edit older qada': 'Ubah qada terdahulu',
  'Before {value}': 'Sebelum {value}',
  '{value} left': '{value} lagi',
  'Prayers owed from before {value}, when you started. A rough number is fine.':
      'Solat yang perlu diqada dari sebelum {value}, ketika anda mula merekod. Anggaran kasar sudah memadai.',
  'Not sure? Work it out from dates': 'Tidak pasti? Kira daripada tarikh',
  'From': 'Dari',
  'To': 'Hingga',
  'From month': 'Bulan mula',
  'From year': 'Tahun mula',
  'To month': 'Bulan akhir',
  'To year': 'Tahun akhir',
  'Month': 'Bulan',
  'Year': 'Tahun',
  'Exempt days a month': 'Hari dikecualikan sebulan',
  'Such as menstruation': 'Seperti haid',
  'Fewer exempt days': 'Kurangkan hari dikecualikan',
  'More exempt days': 'Tambah hari dikecualikan',
  'Choose a From month and year': 'Pilih bulan dan tahun mula',
  'Choose an earlier From date': 'Pilih tarikh mula yang lebih awal',
  'No unrecorded prayers in these months':
      'Tiada solat belum direkod dalam bulan ini',
  'Fill in {value} for each prayer': 'Isi {value} bagi setiap solat',
  'Fill in {value} prayers': 'Isi {value} solat',
  'How many do you still owe?': 'Berapa yang masih perlu diqada?',
  'Save {value} prayers': 'Simpan {value} solat',
  'Older qada · {value}': 'Qada terdahulu · {value}',
  'These replacements do not say which missed prayer they were for. When you make up a missed date, you can use one of them so that it is not counted twice.':
      'Qada ini tidak menyatakan solat tertinggal yang mana. Apabila anda mengqada satu tarikh, anda boleh menggunakannya supaya tidak dikira dua kali.',
  'Each date shows its five prayers. Filled marks are performed or made up, and red marks are missed. The History badge counts missed prayers awaiting qada. Unrecorded prayers do not add a badge.':
      'Setiap tarikh menunjukkan lima solat. Tanda berisi bermakna ditunaikan atau diqada, dan tanda merah bermakna tertinggal. Lencana Sejarah mengira solat tertinggal menunggu qada. Solat belum direkod tidak menambah lencana.',
  'Select a date to edit its prayers using Done and Missed. Weekly and monthly progress is below. Tap today’s calendar date to return to Today.':
      'Pilih tarikh untuk mengemas kini solat menggunakan Selesai dan Tertinggal. Kemajuan mingguan dan bulanan ada di bawah. Tekan tarikh hari ini untuk kembali ke Hari Ini.',
  'Choose a prayer to see its missed dates, newest first. Tap Made up after completing its qada.':
      'Pilih solat untuk melihat tarikh tertinggal, yang terbaharu dahulu. Tekan Sudah qada selepas menunaikan qada.',
  'Owe prayers from before you started? Enter them with Add older qada. Qada also shows what you made up, and unrecorded prayers never add to it.':
      'Ada solat yang perlu diqada sebelum anda mula? Masukkannya dengan Tambah qada terdahulu. Qada juga menunjukkan solat yang sudah diqada, dan solat belum direkod tidak menambahnya.',
  'About': 'Perihal',
  'Prayer times': 'Waktu solat',
  'Disclaimer, privacy, and licenses.': 'Penafian, privasi dan lesen.',
  'Please note': 'Sila ambil perhatian',
  'Privacy': 'Privasi',
  'Copyright': 'Hak cipta',
  'View licenses': 'Lihat lesen',
  'Qada Tracker is provided as it is. There is no promise that it is accurate, always available, or free of errors, and you use it at your own risk.':
      'Qada Tracker disediakan seadanya. Tiada jaminan bahawa aplikasi ini tepat, sentiasa tersedia atau bebas daripada ralat, dan anda menggunakannya atas risiko sendiri.',
  'Qada counts depend on what you enter, and counts worked out from dates are estimates. Prayer times can be wrong or out of date, so check them with your local mosque or e-Solat.':
      'Jumlah qada bergantung pada maklumat yang anda masukkan, dan jumlah yang dikira daripada tarikh ialah anggaran. Waktu solat boleh jadi salah atau lapuk, jadi semaklah dengan masjid setempat atau e-Solat.',
  'Records can be lost, so export a backup regularly.':
      'Rekod boleh hilang, jadi eksport sandaran secara berkala.',
  'The app does not give religious or medical advice. For questions about your own prayers, ask a qualified religious teacher.':
      'Aplikasi ini tidak memberikan nasihat agama atau perubatan. Untuk persoalan tentang solat anda, rujuk guru agama yang bertauliah.',
  'As far as the law allows, the developer is not responsible for any loss that comes from using the app. Nothing here takes away rights that the law gives you.':
      'Setakat yang dibenarkan oleh undang-undang, pembangun tidak bertanggungjawab atas sebarang kerugian akibat penggunaan aplikasi ini. Kenyataan ini tidak menjejaskan hak anda di sisi undang-undang.',
  'Prayer times come from the WaktuSolat API, which uses JAKIM timetables. Qada Tracker is an independent app. It is not affiliated with or endorsed by JAKIM or WaktuSolat.':
      'Waktu solat diperoleh daripada API WaktuSolat yang menggunakan jadual JAKIM. Qada Tracker ialah aplikasi bebas. Aplikasi ini tidak bergabung dengan atau disokong oleh JAKIM atau WaktuSolat.',
  'Your prayer records, qada, period dates, settings, and chosen place are kept on this device. The app has no account, ads, or analytics, and the developer cannot see your records.':
      'Rekod solat, qada, tarikh haid, tetapan dan tempat pilihan anda disimpan pada peranti ini. Aplikasi ini tiada akaun, iklan atau analitik, dan pembangun tidak dapat melihat rekod anda.',
  'To find prayer times, the app sends the coordinates of your chosen place to WaktuSolat, which can also see your IP address. Your device location is used only if you ask for it, and is rounded to about 100 metres. Your records are never sent to it.':
      'Untuk mendapatkan waktu solat, aplikasi menghantar koordinat tempat pilihan anda kepada WaktuSolat, yang juga boleh melihat alamat IP anda. Lokasi peranti digunakan hanya jika anda memintanya, dan dibundarkan kepada kira-kira 100 meter. Rekod anda tidak dihantar kepadanya.',
  'GitHub hosts this web app and can see your IP address. Clearing the site data in your browser deletes your records.':
      'GitHub mengehos aplikasi web ini dan boleh melihat alamat IP anda. Memadamkan data laman dalam pelayar akan memadamkan rekod anda.',
  'When phone backup is on, Android also saves your records to your Google account. Uninstalling the app deletes them from this phone, but a copy may stay in that account.':
      'Apabila sandaran telefon dihidupkan, Android turut menyimpan rekod anda ke akaun Google anda. Menyahpasang aplikasi akan memadamkan rekod daripada telefon ini, tetapi satu salinan mungkin kekal dalam akaun itu.',
  'Exported backups are not encrypted. They can include your period dates and place, so keep them private.':
      'Sandaran yang dieksport tidak disulitkan. Failnya mungkin mengandungi tarikh haid dan tempat anda, jadi simpanlah dengan selamat.',
  'For questions about privacy, contact Hisyam Sofi at github.com/zulhisyamsofi. The full privacy notice is at github.com/zulhisyamsofi/qada-tracker, in PRIVACY.md.':
      'Untuk pertanyaan tentang privasi, hubungi Hisyam Sofi di github.com/zulhisyamsofi. Notis privasi penuh terdapat di github.com/zulhisyamsofi/qada-tracker, dalam fail PRIVACY.md.',
  '© 2026 Hisyam Sofi. All rights reserved. Fonts and other parts made by others keep their own licenses.':
      '© 2026 Hisyam Sofi. Hak cipta terpelihara. Fon dan bahagian lain yang dibuat oleh pihak lain kekal di bawah lesen masing-masing.',
};
