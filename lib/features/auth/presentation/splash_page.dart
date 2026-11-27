import 'package:flutter/material.dart';

import '../../../core/widgets/brand.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BrandMark(size: 96),
            SizedBox(height: 24),
            SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          ]),
        ),
      );
}
