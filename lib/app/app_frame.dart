import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Design size the `.sp` / `.w` / `.h` helpers (G4 screens) scale from.
const Size kDesignSize = Size(400, 850);

/// Widest the app's content gets (tablets, landscape phones).
const double kMaxContentWidth = 500;

/// System text size is honoured within this range, so huge settings don't
/// break layouts and tiny ones stay readable.
const double kMinTextScale = 0.9;
const double kMaxTextScale = 1.15;

/// UI-2.5: wraps every route (MaterialApp.builder).
///
/// * Text scale clamped to [kMinTextScale]–[kMaxTextScale].
/// * On screens wider than [kMaxContentWidth] the app is a centred
///   500 px column on the page colour. Screens inside see a 500 px wide
///   [MediaQuery], and ScreenUtil is told the same, so phone layouts and
///   `.sp` sizes stay as on a phone.
class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final data = mq.copyWith(
      textScaler: mq.textScaler.clamp(
        minScaleFactor: kMinTextScale,
        maxScaleFactor: kMaxTextScale,
      ),
    );

    if (mq.size.width <= kMaxContentWidth) {
      return MediaQuery(data: data, child: child);
    }

    // The column is far from the side edges: no side insets inside it.
    EdgeInsets noSides(EdgeInsets e) => e.copyWith(left: 0, right: 0);
    final inner = data.copyWith(
      size: Size(kMaxContentWidth, mq.size.height),
      padding: noSides(data.padding),
      viewPadding: noSides(data.viewPadding),
      viewInsets: noSides(data.viewInsets),
    );
    // ScreenUtilInit configured itself from the full window just before
    // this builder ran; re-point it at the column so `.sp` matches a phone.
    ScreenUtil.configure(
      data: inner,
      designSize: kDesignSize,
      minTextAdapt: true,
    );

    return MediaQuery(
      data: data,
      child: ColoredBox(
        color: context.tokens.page,
        child: Center(
          child: SizedBox(
            key: const ValueKey('app-frame-column'),
            width: math.min(kMaxContentWidth, mq.size.width),
            child: MediaQuery(data: inner, child: child),
          ),
        ),
      ),
    );
  }
}
