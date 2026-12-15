import 'dart:async';
import 'package:fog_gen_new/app/router.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fog_gen_new/app/providers/auth_provider.dart';
import 'package:video_player/video_player.dart';

import 'package:fog_gen_new/utils/auth_helper.dart';
import '../../utils/app_info.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';
import 'package:fog_gen_new/core/update/app_update_checker.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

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
    // Start reading the login state & server min_version in parallel.
    unawaited(_isLoggedIn);
    unawaited(AppUpdateChecker.instance.check());

    // 1. Initialize Firebase Listeners and Notification Channels
    // initializeFirebaseAndNotifications(
    //   onForegroundMessage: (title, body) {
    //     // Logic for when a notification arrives while app is open
    //     logger.i("Foreground notification received: $title");
    //     // You could use a global key to show a dialog or snackbar here
    //   },
    // );

    _controller = VideoPlayerController.asset('assets/images/logo_video.mp4')
      ..initialize()
          .then((_) {
            if (!mounted) return;
            setState(() {});
            _controller.play();
          })
          .catchError((Object e) {
            // No video: don't keep a black screen up, move on now.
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

    bool isLoggedIn = await _isLoggedIn;

    // 🆕 NEW: Sync Token if already logged in
    if (isLoggedIn) {
      _syncTokenInBackground();
    }

    if (!mounted) return;

    context.go(isLoggedIn ? AppRoutes.home : AppRoutes.login);
  }

  Future<void> _syncTokenInBackground() async {
    try {
      String? freshToken = await FirebaseMessaging.instance.getToken();
      String? lastSavedToken = await SharedPreferenceHelper.getDeviceToken();
      int? userId = (await SharedPreferenceHelper.getUserData())?.usrId;

      if (freshToken != null &&
          userId != null &&
          freshToken != lastSavedToken) {
        AppLogger.d("🔄 Token changed. Syncing with server...");

        if (mounted) {
          unawaited(
            ref.read(authProvider.notifier).updateUser(
                  userId: userId.toString(),
                  key: "device_id", // Must match the DB column name exactly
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

    return SafeArea(
      child: Scaffold(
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
              ),

            // Version
            Positioned(
              top: 10,
              right: 20,
              child: Text(
                'Version ${AppInfo.instance.version}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            // Loader
            const Positioned(
              bottom: 50,
              left: 0,
              right: 0,
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),

            // Footer
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Text(
                    '2026 © All rights reserved by ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                      color: AppPalette.onInkMuted,
                    ),
                  ),
                  Text(
                    'Securico',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
