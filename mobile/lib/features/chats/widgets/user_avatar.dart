import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';

class UserAvatar extends StatelessWidget {
  final UserModel? user;
  final String     name;
  final double     size;

  const UserAvatar({super.key, this.user, required this.name, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final letter   = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final avatarUrl = user?.avatarUrl;

    return Container(
      width:  size,
      height: size,
      decoration: BoxDecoration(
        color:  AppColors.primary,
        shape:  BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarUrl != null && avatarUrl.isNotEmpty
          ? CachedNetworkImage(
              imageUrl:   avatarUrl,
              fit:        BoxFit.cover,
              placeholder: (_, __) => _Initials(letter: letter, size: size),
              errorWidget: (_, __, ___) => _Initials(letter: letter, size: size),
            )
          : _Initials(letter: letter, size: size),
    );
  }
}

class _Initials extends StatelessWidget {
  final String letter;
  final double size;
  const _Initials({required this.letter, required this.size});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      letter,
      style: TextStyle(
        color:      Colors.white,
        fontSize:   size * 0.42,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
