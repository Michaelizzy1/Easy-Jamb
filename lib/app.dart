import 'package:flutter/material.dart';

import 'core/theme/theme.dart';
import 'features/home/home_screen.dart';
import 'features/settings/settings_screen.dart';

class EasyJambApp extends StatelessWidget {
  const EasyJambApp({super.key});

  ThemeData theme(Brightness b) => ThemeData(
        fontFamily: 'Manrope',
        colorScheme: ColorScheme.fromSeed(seedColor: red, brightness: b),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: themeMode,
        builder: (context, mode, _) => MaterialApp(
        themeMode: mode,
        title: 'Easy Jamb',
        debugShowCheckedModeBanner: false,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: const HomeScreen(),
        ),
      );
}

