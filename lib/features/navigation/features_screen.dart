import 'package:flutter/material.dart';

import 'package:divefriend/app_services.dart';
import 'package:divefriend/core/app_theme.dart';
import 'package:divefriend/core/widgets/ocean_decor.dart';
import 'package:divefriend/features/booking/booking_list_screen.dart';
import 'package:divefriend/features/converter/converter_screen.dart';
import 'package:divefriend/features/game/game_screen.dart';
import 'package:divefriend/features/map/spot_map_screen.dart';

/// Daftar semua fitur selain Beranda dan Profil.
class FeaturesScreen extends StatelessWidget {
  const FeaturesScreen({super.key, required this.services});

  final AppServices services;

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final items = <({IconData icon, String title, String subtitle, Widget page})>[
      (
        icon: Icons.map_outlined,
        title: 'Peta Spot',
        subtitle: 'Peta OpenStreetMap, pilih spot lalu lihat jarak, detail, dan arah',
        page: SpotMapScreen(services: services),
      ),
      (
        icon: Icons.currency_exchange,
        title: 'Konversi',
        subtitle: 'Kurs mata uang dan konversi waktu WIB, WITA, WIT, London',
        page: ConverterScreen(services: services),
      ),
      (
        icon: Icons.event_available_outlined,
        title: 'Booking',
        subtitle: 'Pesan trip simulasi dengan pengingat jam kumpul',
        page: BookingListScreen(services: services),
      ),
      (
        icon: Icons.sports_esports_outlined,
        title: 'Game',
        subtitle: 'Kuis tebak biota dan goyang untuk biota hari ini',
        page: GameScreen(services: services),
      ),
    ];

    return Scaffold(
      body: Column(
        children: [
          const OceanHeader(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Semua Fitur',
                style: TextStyle(
                  fontFamily: AppFonts.heading,
                  fontSize: 30,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(AppSpace.lg),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpace.lg,
                crossAxisSpacing: AppSpace.lg,
                mainAxisExtent: 196,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return _FeatureCard(
                  icon: item.icon,
                  title: item.title,
                  subtitle: item.subtitle,
                  onTap: () => _open(context, item.page),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(20));
    return Container(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: AppShadows.soft,
      ),
      child: Material(
        color: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: AppColors.mintSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.tealDeep, size: 26),
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
