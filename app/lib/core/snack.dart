import 'package:flutter/material.dart';

/// A short notice that floats above the bottom bar instead of under it.
void showNotice(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 112),
    ),
  );
