// Booster Berat Badan & Kalori Surplus Page
// Self Volta - Advanced Athletic & Kost Economy Edition

import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';

class BoosterPage extends StatelessWidget {
  const BoosterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final st = AppState.I;
        final now = DateTime.now();
        final currentDay = now.day;
        final bool hasBoosterLogged = st.hasBoosterDay(currentDay);

        return Scaffold(
          backgroundColor: Star.bg,
          body: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              const PageHead(
                'Booster',
                subtitle: 'Tambahan makan supaya berat badan naik.',
              ),
              Panel(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '+1.110 kkal',
                      style: sv(34, w: FontWeight.w800, ls: -1.4, h: 1.15, tab: true),
                    ),
                    Text(
                      '33 g protein, sekitar Rp10.900 sehari',
                      style: sv(14, w: FontWeight.w600, c: Star.mut, h: 1.4),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Makan pokok kos biasanya hanya sekitar 1.260 kkal. Kebutuhanmu ${st.dailyCalories} kkal, jadi sisanya perlu ditambah dari sini.',
                      style: sv(14, h: 1.5),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      key: const Key('booster-catat'),
                      onPressed: () {
                        st.toggleBoosterDay(currentDay);
                        if (!hasBoosterLogged) {
                          st.claimXp('booster', 20);
                          triumphBuzz();
                          svToast(context, 'Booster tercatat, Rp10.900 masuk ke Uang');
                        } else {
                          iosTapBuzz();
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: hasBoosterLogged
                            ? Star.sunken
                            : Star.ink,
                        foregroundColor: hasBoosterLogged
                            ? Star.ink
                            : Colors.white,
                      ),
                      icon: Icon(
                        hasBoosterLogged
                            ? Icons.check_circle_rounded
                            : Icons.bolt_rounded,
                        size: 20,
                      ),
                      label: FittedBox(
                        child: Text(
                          hasBoosterLogged
                              ? 'Sudah dicatat hari ini'
                              : 'Catat booster hari ini',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // --------------------------------------------------------------
              // 2. STREAK BULKING 7 HARI MINGGUAN
              // --------------------------------------------------------------
              Container(
                padding: const EdgeInsets.all(16),
                decoration: Neu.raised(r: 20, d: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                color: Star.star,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Konsistensi Bulking 7 Hari',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Star.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Star.star.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '+50 XP / 3 Hari',
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Star.star,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: List.generate(7, (i) {
                        final d = i + 1;
                        final isDone = st.hasBoosterDay(d);
                        final isTodayDay = currentDay == d;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: i == 6 ? 0 : 4,
                              left: i == 0 ? 0 : 0,
                            ),
                            child: InkWell(
                              onTap: () {
                                iosTapBuzz();
                                st.toggleBoosterDay(d);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isDone
                                      ? Star.star
                                      : isTodayDay
                                      ? Star.star.withValues(alpha: 0.12)
                                      : Star.bg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDone || isTodayDay
                                        ? Star.star
                                        : Star.sunken,
                                    width: isTodayDay ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      [
                                        'Sn',
                                        'Sl',
                                        'Rb',
                                        'Km',
                                        'Jm',
                                        'Sb',
                                        'Mg',
                                      ][i],
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDone
                                            ? Star.onAccent70
                                            : Star.mut,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Icon(
                                      isDone
                                          ? Icons.check_circle_rounded
                                          : Icons
                                                .radio_button_unchecked_rounded,
                                      size: 14,
                                      color: isDone ? Star.onAccent : Star.mut,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // --------------------------------------------------------------
              // 3. 3 RESEP BOOSTER PRAKTIS KOST (DENGAN 1-TAP TAMBAH KE BELANJA)
              // --------------------------------------------------------------
              const Row(
                children: [
                  Icon(Icons.restaurant_rounded, color: Star.star, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '3 Menu Booster Praktis Anak Kost',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Star.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              _boosterRecipeCard(
                context: context,
                st: st,
                title: 'Mass Gainer Smoothie Kost',
                cal: '520 kkal',
                protein: '22g Protein',
                cost: 'Rp 5.500',
                desc: 'Haluskan 2 pisang sunpride dengan garpu. Campur 1 kotak susu kedelai atau UHT dingin dan 2 sdm oatmeal instan. Aduk rata, minum setelah latihan.',
                ingredients: [
                  '2 Pisang Sunpride',
                  'Susu UHT / Kedelai',
                  'Oatmeal Instan',
                ],
                accentColor: Star.star,
                groceryKey: 'gro_booster_shake',
              ),
              const SizedBox(height: 10),

              _boosterRecipeCard(
                context: context,
                st: st,
                title: 'Double Boiled Egg & Banana Power',
                cal: '320 kkal',
                protein: '14g Protein',
                cost: 'Rp 4.500',
                desc: 'Rebus 2 butir telur ayam di panci listrik selama 8 menit. Angkat dan kupas. Makan bersama 2 pisang sebagai camilan sore.',
                ingredients: ['2 Butir Telur Ayam', '2 Buah Pisang'],
                accentColor: Star.star,
                groceryKey: 'gro_booster_egg_banana',
              ),
              const SizedBox(height: 10),

              _boosterRecipeCard(
                context: context,
                st: st,
                title: 'Tempe Kukus Magic Com Extra Rice',
                cal: '450 kkal',
                protein: '18g Protein',
                cost: 'Rp 3.500',
                desc: 'Potong dadu 1 papan tempe (100g). Taruh di atas wadah kukus magic com saat masak nasi. Siram kecap manis saat matang.',
                ingredients: [
                  '1 Papan Tempe',
                  'Kecap Manis',
                  'Nasi Tambahan +150g',
                ],
                accentColor: Star.star,
                groceryKey: 'gro_booster_tempe_rice',
              ),
              const SizedBox(height: 16),

              // --------------------------------------------------------------
              // 4. ATURAN SAINS SURPLUS TANPA BEGAH
              // --------------------------------------------------------------
              Container(
                padding: const EdgeInsets.all(16),
                decoration: Neu.raised(r: 20, d: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.lightbulb_rounded,
                          color: Star.star,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tips Anti-Begah Makan Surplus Kalori',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Star.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _scienceTipItem(
                      '1. Jangan Sekali Makan Porsi Raksasa',
                      'Bagi kalori tambahan ke 4 sesi makan terpisah agar lambung tidak kembung atau begah.',
                    ),
                    _scienceTipItem(
                      '2. Minum Air 30 Menit Setelah Makan',
                      'Hindari minum banyak air dingin bersamaan dengan nasi agar asam lambung bekerja optimal mencerna protein.',
                    ),
                    _scienceTipItem(
                      '3. Manfaatkan Pisang & Telur Murah',
                      'Pisang menyediakan karbohidrat fruktosa padat energi, sedangkan telur memberi asam amino rantai cabang (BCAA) terbaik untuk pemulihan otot.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _boosterRecipeCard({
    required BuildContext context,
    required AppState st,
    required String title,
    required String cal,
    required String protein,
    required String cost,
    required String desc,
    required List<String> ingredients,
    required Color accentColor,
    required String groceryKey,
  }) {
    final bool isAdded = st.bought[groceryKey] ?? false;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Neu.raised(r: 18, d: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Star.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cost,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: Star.star.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  cal,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Paper.amberInk,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  protein,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Resep sebagai langkah bernomor, bukan paragraf kecil.
          RecipeSteps(desc, label: 'Cara buat'),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () {
                iosTapBuzz();
                st.toggleBought(groceryKey);
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAdded
                          ? 'Bahan dilepas dari Belanja.'
                          : 'Bahan "$title" ditambahkan ke Daftar Belanja!',
                    ),
                    backgroundColor: accentColor,
                    duration: const Duration(milliseconds: 1200),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                );
              },
              icon: Icon(
                isAdded
                    ? Icons.check_circle_rounded
                    : Icons.add_shopping_cart_rounded,
                size: 14,
              ),
              label: Text(
                isAdded
                    ? 'Bahan Sudah Ada di Daftar Belanja ✓'
                    : '+ Tambah Bahan Resep ke Belanja',
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: isAdded
                    ? Star.success.withValues(alpha: 0.15)
                    : accentColor.withValues(alpha: 0.12),
                foregroundColor: isAdded ? Star.success : accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(vertical: 7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scienceTipItem(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Star.ink,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            desc,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10,
              color: Star.mut,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
