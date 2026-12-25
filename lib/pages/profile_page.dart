// PROFIL — pintu masuk yang ringkas: siapa kamu, sejauh mana, lalu daftar
// menu. Rincian ada di halaman masing-masing dan baru terbuka saat diketuk:
//   Kesehatan  -> profile/kesehatan_page.dart
//   Capaian    -> profile/capaian_page.dart

import 'package:flutter/material.dart';

import '../data.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../widgets/sv_avatar.dart';
import 'notif_settings_sheet.dart';
import 'prayer_notif_sheet.dart';
import 'profile/capaian_page.dart';
import 'profile/data_actions.dart';
import 'profile/kesehatan_page.dart';
import 'workout_reminder_sheet.dart';

class ProfilePage extends StatelessWidget {
  final ValueChanged<String> onNavigate;
  const ProfilePage({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final badges = achievementsOf(st);
      final open = badges.where((b) => b.done).length;
      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          const _Header(),
          const SizedBox(height: 12),
          const _Facts(),
          const SizedBox(height: 20),
          const SectionTitle('Tentang kamu'),
          const SizedBox(height: 4),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                NavRow(
                  key: const Key('profil-kesehatan'),
                  icon: Icons.monitor_heart_outlined,
                  title: 'Kesehatan',
                  subtitle: 'Berat, BMI, dan kebutuhan makan',
                  value: 'BMI ${st.bmi.toStringAsFixed(1).replaceAll('.', ',')}',
                  onTap: () => pushPage(context, const KesehatanPage()),
                ),
                NavRow(
                  key: const Key('profil-capaian'),
                  icon: Icons.emoji_events_outlined,
                  title: 'Capaian',
                  subtitle: 'Aktivitas 7 hari dan lencana',
                  value: '$open dari ${badges.length}',
                  last: true,
                  onTap: () => pushPage(context, const CapaianPage()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Pengingat'),
          const SizedBox(height: 4),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                NavRow(
                  icon: Icons.mosque_outlined,
                  title: 'Sholat',
                  subtitle: 'Waktu sholat dan 10 menit sebelumnya',
                  onTap: () => showPrayerNotifSheet(context),
                ),
                NavRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Tugas dan alarm',
                  subtitle: TodoNotif.ready && !TodoNotif.granted
                      ? 'Notifikasi belum diizinkan'
                      : 'Nada: ${st.notifSoundLabel}',
                  onTap: () => showNotifSettingsSheet(context),
                ),
                NavRow(
                  icon: Icons.fitness_center_rounded,
                  title: 'Latihan',
                  subtitle: st.workoutReminderOn
                      ? '${st.workoutReminderDaysLabel.replaceAll(' · ', ', ')} pukul ${st.workoutReminderTimeLabel}'
                      : 'Mati',
                  last: true,
                  onTap: () => showWorkoutReminderSheet(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Data'),
          const SizedBox(height: 4),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                NavRow(
                  key: const Key('profil-cadangkan'),
                  icon: Icons.save_alt_rounded,
                  title: 'Cadangkan data',
                  subtitle: 'Simpan semua catatan ke satu file',
                  onTap: () => exportBackup(context),
                ),
                NavRow(
                  key: const Key('profil-pulihkan'),
                  icon: Icons.restore_rounded,
                  title: 'Pulihkan data',
                  subtitle: 'Dari file cadangan',
                  onTap: () => importBackup(context),
                ),
                NavRow(
                  key: const Key('profil-hapus'),
                  icon: Icons.delete_outline_rounded,
                  title: 'Hapus semua data',
                  subtitle: 'Mulai lagi dari awal',
                  color: Star.error,
                  last: true,
                  onTap: () => confirmResetAll(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AppMark(size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'SELF VOLTA $APP_VERSION',
                  style: sv(12.5, w: FontWeight.w600, c: Star.mut),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _Header extends StatelessWidget {
  const _Header();

  void _rename(BuildContext context) {
    iosTapBuzz();
    final c = TextEditingController(text: AppState.I.profileName);
    void save(BuildContext ctx) {
      AppState.I.setProfileName(c.text);
      Navigator.pop(ctx);
    }

    showSvSheet<void>(
      context,
      (ctx) => SheetFrame(
        title: 'Nama kamu',
        footer: FilledButton(
          onPressed: () => save(ctx),
          child: const Text('Simpan'),
        ),
        children: [
          TextField(
            key: const Key('profil-nama'),
            controller: c,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Volta Warrior',
              counterText: '',
            ),
            onSubmitted: (_) => save(ctx),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return Panel(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Column(
        children: [
          // Sampul berbukit; foto menindih tepi bawahnya.
          SizedBox(
            height: 158,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: HillPanel(
                    radius: 0,
                    padding: EdgeInsets.zero,
                    horizon: .5,
                    child: SizedBox(height: 104, width: double.infinity),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  child: Semantics(
                    button: true,
                    label: 'Ganti foto profil',
                    child: GestureDetector(
                      key: const Key('profil-foto'),
                      onTap: () => showAvatarSheet(context),
                      child: Stack(
                        children: [
                          const SvAvatar(size: 104, ring: Star.surface),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Star.star,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Star.surface,
                                  width: 3,
                                ),
                              ),
                              child: const Icon(
                                Icons.photo_camera_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            key: const Key('profil-ubah-nama'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _rename(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 22),
                  Flexible(
                    child: Text(
                      st.displayName,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: sv(23, w: FontWeight.w800, ls: -.7, h: 1.2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded, size: 16, color: Star.faint),
                ],
              ),
            ),
          ),
          Text(st.levelTitle, style: sv(14, c: Star.mut)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Level ${st.level}',
                        style: sv(14, w: FontWeight.w800),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '${st.targetXpInLevel - st.xpInLevel} XP lagi ke level ${st.level + 1}',
                        textAlign: TextAlign.right,
                        style: sv(13, c: Star.mut, tab: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressLine(st.levelProgress, height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts();

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final sesi = st.workoutLogs.where((l) => !l.isStretch).length;
    final tugas = st.todos.where((t) => t.done).length;
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _fact('${st.streak}', 'hari beruntun'),
            const VerticalDivider(width: 1, color: Star.lineSoft),
            _fact('$sesi', 'sesi latihan'),
            const VerticalDivider(width: 1, color: Star.lineSoft),
            _fact('$tugas', 'tugas selesai'),
          ],
        ),
      ),
    );
  }

  Widget _fact(String v, String label) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            v,
            style: sv(22, w: FontWeight.w800, ls: -.6, h: 1.2, tab: true),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: sv(12.5, c: Star.mut, h: 1.3),
        ),
      ],
    ),
  );
}
