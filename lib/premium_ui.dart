import 'dart:ui';
import 'package:flutter/material.dart';

const champagne = Color(0xffe6c785);

class GlassSurface extends StatelessWidget {
  const GlassSurface(
      {super.key, required this.child, this.radius = 26, this.blur = false});
  final Widget child;
  final double radius;
  final bool blur;
  @override
  Widget build(BuildContext context) {
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(.10),
              Colors.white.withOpacity(.025)
            ]),
        border: Border.all(color: Colors.white.withOpacity(.14)),
      ),
      child: child,
    );
    return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: blur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: surface)
            : surface);
  }
}

class PremiumBackdrop extends StatelessWidget {
  const PremiumBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: RadialGradient(
                center: Alignment(1.2, -.8),
                radius: 1.4,
                colors: [
              Color(0xff25212e),
              Color(0xff10121a),
              Color(0xff080a10)
            ],
                stops: [
              0,
              .5,
              1
            ])),
        child: child,
      );
}

class PageEntrance extends StatelessWidget {
  const PageEntrance({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (_, value, content) => Opacity(
            opacity: value,
            child: Transform.translate(
                offset: Offset(0, 14 * (1 - value)), child: content)),
        child: child,
      );
}

class PremiumHero extends StatelessWidget {
  const PremiumHero({super.key});
  @override
  Widget build(BuildContext context) => GlassSurface(
        radius: 32,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          decoration: const BoxDecoration(
              gradient: RadialGradient(
                  center: Alignment(0, -.5),
                  radius: .85,
                  colors: [
                Color(0xff534536),
                Color(0xff25232a),
                Color(0xff14161f)
              ])),
          child: Column(children: [
            TweenAnimationBuilder<double>(
                tween: Tween(begin: .9, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Image.asset('assaets/runa/rf-emblem.png',
                    height: 155,
                    width: 180,
                    cacheWidth: 600,
                    semanticLabel: 'Emblema RF de Runa Fire')),
            const SizedBox(height: 24),
            const Text('Runa Fire',
                style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.6,
                    color: Color(0xfffaf7f0))),
            const SizedBox(height: 10),
            const Text('Nacidos en la Amazonía.\nUnidos por la competencia.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15, height: 1.55, color: Color(0xffc4c3cf))),
          ]),
        ),
      );
}
