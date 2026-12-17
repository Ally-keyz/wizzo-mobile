import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Tells a browsing guest that [message] requires an account and gives them a
/// one-tap route to the sign-in screen. Used for cart, wishlist, chat and
/// follow actions while guest browsing (required alongside guest access).
void showSignInRequired(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(message),
      action: SnackBarAction(
        label: context.tr('common.signIn'),
        onPressed: () {
          if (context.mounted) context.push('/login');
        },
      ),
    ),
  );
}
