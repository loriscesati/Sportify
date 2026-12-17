// ignore_for_file: file_names, deprecated_member_use

import 'package:flutter/material.dart';
import '../config/app_theme.dart';

// Widget generico per le card di navigazione riutilizzabili
class NavigationCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String routeName;
  final VoidCallback? onTap;

  const NavigationCard({
    super.key,
    required this.title,
    required this.icon,
    required this.routeName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0, horizontal: 8.0),
      child: PhysicalModel(
        color: Colors.transparent,
        elevation: 12,
        shadowColor: Colors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(30),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (onTap != null) {
              onTap!();
            } else {
              Navigator.pushNamed(context, routeName);
            }
          },
          borderRadius: BorderRadius.circular(30),
          child: Ink(
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  AppColors.darkBlueVariant,
                  AppColors.darkBlue,
                  AppColors.darkBlueVariant
                ],
                stops: [0.25, 0.25, 0.5],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.yellow.withOpacity(0.15),
                  ),
                  child: Icon(
                    icon,
                    color: AppColors.yellow,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                      fontSize: 18,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.lightGrey,
                  size: 28,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
