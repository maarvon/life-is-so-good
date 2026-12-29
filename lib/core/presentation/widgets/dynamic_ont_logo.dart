import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The app logo: a pink heart in a gold ring, legible on both canvases.
class DynamicOntLogo extends StatelessWidget {
  const DynamicOntLogo({super.key});

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/icon/lsg_logo.svg');
}
