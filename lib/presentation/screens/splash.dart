import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/design_tokens.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:fog_gen_new/app/router.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/update/app_update_checker.dart';
import 'package:fog_gen_new/utils/auth_helper.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../utils/app_info.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

/// The splash plays the whole logo video (8 s) and moves on when it ends.
/// This timer is only a safety net for a video that stalls, so the app
/// always starts. A video that can't load at all moves on straight away.
const Duration maxSplashDuration = Duration(seconds: 9);

class _SplashScreenState extends ConsumerState<SplashScreen> {
  late VideoPlayerController _controller;
  bool _navigated = false;
  Timer? _maxTimer;

  /// Read while the video plays, so moving on doesn't wait for it.
  late final Future<bool> _isLoggedIn = SharedPreferenceHelper.getLoginState();

  @override
  void initState() {
    super.initState();
    _maxTimer = Timer(maxSplashDuration, _goNext);
    unawaited(_isLoggedIn);
    unawaited(AppUpdateChecker.instance.check());

    _controller = VideoPlayerController.asset('assets/images/logo_video.mp4')
      ..initialize()
          .then((_) {
            if (!mounted) return;
            setState(() {});
            _controller.play();
          })
          .catchError((Object e) {
            AppLogger.w('Splash video failed to load: $e');
            if (mounted) _goNext();
          });

    _controller.addListener(_videoListener);
  }

  void _videoListener() {
    final v = _controller.value;
    if (v.isInitialized &&
        v.duration > Duration.zero &&
        v.position >= v.duration) {
      _goNext();
    }
  }

  void _goNext() {
    if (_navigated) return;
    _navigated = true;
    _maxTimer?.cancel();
    _navigateNext();
  }

  Future<void> _navigateNext() async {
    if (AppUpdateChecker.instance.isUpdateRequired) {
      if (!mounted) return;
      context.go(AppRoutes.updateRequired);
      return;
    }

    final isLoggedIn = await _isLoggedIn;
    if (isLoggedIn) {
      _syncTokenInBackground();
    }

    if (!mounted) return;
    context.go(isLoggedIn ? AppRoutes.home : AppRoutes.login);
  }

  Future<void> _syncTokenInBackground() async {
    try {
      final freshToken = await FirebaseMessaging.instance.getToken();
      final lastSavedToken = await SharedPreferenceHelper.getDeviceToken();
      final userId = (await SharedPreferenceHelper.getUserData())?.usrId;

      if (freshToken != null &&
          userId != null &&
          freshToken != lastSavedToken) {
        AppLogger.d("🔄 Token changed. Syncing with server...");

        if (mounted) {
          unawaited(
            ref
                .read(authProvider.notifier)
                .updateUser(
                  userId: userId.toString(),
                  key: "device_id",
                  value: freshToken,
                ),
          );
          await SharedPreferenceHelper.saveDeviceToken(freshToken);
        }
      }
    } catch (e) {
      AppLogger.w("Token Sync Failed: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: AppPalette.media,
      body: Stack(
        children: [
          if (_controller.value.isInitialized)
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller.value.size.width,
                  height: _controller.value.size.height,
                  child: VideoPlayer(_controller),
                ),
              ),
            )
          else
            Center(child: Image.asset('assets/images/logo.png', width: 140)),

          // Subtle top & bottom dark vignette for crisp legibility
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppPalette.media.withValues(alpha: 0.55),
                      Colors.transparent,
                      Colors.transparent,
                      AppPalette.media.withValues(alpha: 0.8),
                    ],
                    stops: const [0.0, 0.22, 0.72, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Top bar: version pill + Skip button
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      'v${AppInfo.instance.version}',
                      style: AppText.caption.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _goNext,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Text(
                      'Skip',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    label: const Icon(Icons.arrow_forward_rounded, size: 15),
                  ),
                ],
              ),
            ),
          ),

          // Bottom loader & copyright
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  0,
                  AppSpacing.xl,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          color: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '2026 © All rights reserved by Securico',
                      style: AppText.caption.copyWith(
                        color: AppPalette.onInkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _maxTimer?.cancel();
    _controller.removeListener(_videoListener);
    _controller.dispose();
    super.dispose();
  }
}
