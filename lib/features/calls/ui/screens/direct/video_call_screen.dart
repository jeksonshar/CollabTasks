import 'dart:async';

import 'package:collab_tasks/core/ui/responsive/display_feature_layout.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/calls/data/services/call_picture_in_picture_service.dart';
import 'package:collab_tasks/features/calls/domain/models/call_error_type.dart';
import 'package:collab_tasks/features/calls/domain/models/rtc_connection_state.dart';
import 'package:collab_tasks/features/calls/domain/models/rtc_participant_media_state.dart';
import 'package:collab_tasks/features/calls/ui/blocs/calls_bloc.dart';
import 'package:collab_tasks/features/calls/ui/blocs/calls_event.dart';
import 'package:collab_tasks/features/calls/ui/blocs/calls_state.dart';
import 'package:collab_tasks/features/calls/ui/utils/call_wakelock_manager.dart';
import 'package:collab_tasks/features/calls/ui/widgets/call_picture_in_picture.dart';
import 'package:collab_tasks/features/calls/ui/widgets/rtc_video_view.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class VideoCallScreen extends StatefulWidget {
  final String callId;
  final String? opponentName;
  final String? opponentAvatarUrl;
  final String? opponentId;

  const VideoCallScreen({
    super.key,
    required this.callId,
    this.opponentName,
    this.opponentAvatarUrl,
    this.opponentId,
  });

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> with WidgetsBindingObserver {
  Timer? _durationTimer;
  int _elapsedSeconds = 0;
  late final CallPictureInPictureService _pictureInPictureService;
  StreamSubscription<CallPictureInPictureEvent>? _pictureInPictureSubscription;
  Future<bool>? _pictureInPictureEntry;
  bool _pictureInPictureEntryRequested = false;
  bool _isInPictureInPicture = false;

  @override
  void initState() {
    super.initState();
    _pictureInPictureService = getIt<CallPictureInPictureService>();
    WidgetsBinding.instance.addObserver(this);
    _pictureInPictureSubscription = _pictureInPictureService.events.listen(
      _onPictureInPictureEvent,
      onError: (Object _) {},
    );
    unawaited(CallWakelockManager.acquire());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.inactive) return;
    if (lifecycleState == AppLifecycleState.resumed) {
      _pictureInPictureEntryRequested = false;
      _pictureInPictureEntry = null;
      if (_isInPictureInPicture) setState(() => _isInPictureInPicture = false);
      context.read<CallsBloc>().add(AppLifecycleChanged(lifecycleState));
      return;
    }
    if (lifecycleState != AppLifecycleState.hidden && lifecycleState != AppLifecycleState.paused) {
      context.read<CallsBloc>().add(AppLifecycleChanged(lifecycleState));
      return;
    }
    unawaited(_enterPictureInPictureOrForwardLifecycle(lifecycleState));
  }

  Future<void> _enterPictureInPictureOrForwardLifecycle(AppLifecycleState lifecycleState) async {
    final bloc = context.read<CallsBloc>();
    final call = bloc.state.activeCall;
    if (bloc.state.status != CallsStatus.active || call == null) {
      bloc.add(AppLifecycleChanged(lifecycleState));
      return;
    }
    final localUserId = bloc.state.currentUserId ?? '';
    final remoteParticipantId =
        widget.opponentId ?? call.calleeIds.firstWhere((id) => id != localUserId, orElse: () => '');
    if (!_pictureInPictureEntryRequested) {
      _pictureInPictureEntryRequested = true;
      _pictureInPictureEntry = _pictureInPictureService.enterPictureInPicture(
        _pictureInPictureConfiguration(bloc.state, remoteParticipantId),
      );
    }
    final entered = await _pictureInPictureEntry;
    final isNativePiP =
        entered == true || await _pictureInPictureService.isInPictureInPictureMode();
    if (!mounted) return;
    if (isNativePiP || _isInPictureInPicture) {
      if (!_isInPictureInPicture) setState(() => _isInPictureInPicture = true);
    } else {
      bloc.add(AppLifecycleChanged(lifecycleState));
    }
  }

  CallPictureInPictureConfiguration _pictureInPictureConfiguration(
    CallsState state,
    String? remoteParticipantId,
  ) {
    final localization = AppLocalizations.of(context)!;
    return CallPictureInPictureConfiguration(
      callId: state.activeCall?.id ?? widget.callId,
      displayName: widget.opponentName ?? localization.callUserFallback,
      remoteParticipantId: remoteParticipantId,
      isVideo: true,
      isGroup: false,
      isMicrophoneMuted: state.isMicrophoneMuted,
      session: state.session,
    );
  }

  void _onPictureInPictureEvent(CallPictureInPictureEvent event) {
    if (!mounted) return;
    if (event.type == CallPictureInPictureEventType.modeChanged) {
      setState(() => _isInPictureInPicture = event.isInPictureInPicture ?? false);
      return;
    }
    switch (event.action) {
      case CallPictureInPictureAction.toggleMicrophone:
        context.read<CallsBloc>().add(const ToggleMicrophoneRequested());
        break;
      case CallPictureInPictureAction.endCall:
      case CallPictureInPictureAction.leaveCall:
        _onEndCallPressed();
        break;
      case null:
        break;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncCallTimer(context.read<CallsBloc>().state);
  }

  void _syncCallTimer(CallsState state) {
    if (state.status == CallsStatus.active && state.activeCall != null) {
      final localUserId = state.currentUserId ?? '';
      final remoteParticipantId =
          widget.opponentId ??
          state.activeCall!.calleeIds.firstWhere((id) => id != localUserId, orElse: () => '');
      unawaited(
        _pictureInPictureService.prepare(
          _pictureInPictureConfiguration(state, remoteParticipantId),
        ),
      );
    }
    if (state.status == CallsStatus.active &&
        state.rtcConnectionState == RtcConnectionState.connected) {
      _startTimerIfNeeded();
    } else if (state.status != CallsStatus.active) {
      _stopTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _durationTimer?.cancel();
    unawaited(_pictureInPictureSubscription?.cancel());
    unawaited(_pictureInPictureService.close());
    unawaited(CallWakelockManager.release());
    super.dispose();
  }

  void _startTimerIfNeeded() {
    if (_durationTimer != null && _durationTimer!.isActive) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  void _stopTimer() {
    _durationTimer?.cancel();
    _durationTimer = null;
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _onEndCallPressed() {
    final activeCallId = context.read<CallsBloc>().state.activeCall?.id ?? widget.callId;
    context.read<CallsBloc>().add(EndCallRequested(callId: activeCallId));
  }

  String _resolveCallError(CallsState state, AppLocalizations l) {
    return switch (state.errorType) {
      CallErrorType.permissionDeniedVideo => l.callErrorPermissionDeniedVideo,
      CallErrorType.permissionDeniedAudio => l.callErrorPermissionDeniedAudio,
      CallErrorType.userUnavailable => l.callErrorUserUnavailable,
      CallErrorType.callTimeout => l.callErrorTimeout,
      CallErrorType.inviteFailed => l.callErrorInviteFailed,
      CallErrorType.rtcConnectionFailed => l.callErrorRtcFailed,
      CallErrorType.networkError => l.callErrorNetwork,
      CallErrorType.callNotFound => l.callErrorCallNotFound,
      CallErrorType.unknown || null => state.errorMessage ?? l.callErrorUnknown,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localization = AppLocalizations.of(context)!;
    final displayName = widget.opponentName ?? localization.callUserFallback;

    return BlocConsumer<CallsBloc, CallsState>(
      listenWhen: (previous, current) =>
          (previous.status != current.status &&
              (current.status == CallsStatus.idle || current.status == CallsStatus.error)) ||
          (current.status == CallsStatus.active &&
              (previous.status != CallsStatus.active ||
                  previous.rtcConnectionState != current.rtcConnectionState)) ||
          (current.status == CallsStatus.active &&
              current.errorType != null &&
              previous.errorType != current.errorType) ||
          (current.status == CallsStatus.active &&
              previous.isMicrophoneMuted != current.isMicrophoneMuted),
      listener: (context, state) {
        _syncCallTimer(state);

        if (state.status == CallsStatus.idle || state.status == CallsStatus.error) {
          Navigator.of(context).pop();
        } else if (state.errorType != null && state.status == CallsStatus.active) {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(_resolveCallError(state, localization)),
                backgroundColor: theme.colorScheme.error,
                duration: const Duration(seconds: 3),
              ),
            );
        }
      },
      builder: (context, state) {
        final localUserId = state.currentUserId ?? '';
        final opponentId =
            widget.opponentId ??
            state.activeCall?.calleeIds.firstWhere((id) => id != localUserId, orElse: () => '') ??
            '';

        final remoteMediaState = state.participantMediaStates.firstWhere(
          (p) => !p.isLocal,
          orElse: () => const RtcParticipantMediaState(
            participantId: '',
            isLocal: false,
            isVideoEnabled: false,
          ),
        );

        final isRemoteVideoActive =
            remoteMediaState.isVideoEnabled &&
            state.rtcConnectionState == RtcConnectionState.connected;

        if (_isInPictureInPicture) {
          return Scaffold(
            body: CallPictureInPicture(
              displayName: displayName,
              avatarUrl: widget.opponentAvatarUrl,
              remoteParticipantId: opponentId,
              isVideo: true,
            ),
          );
        }

        final canAutoPop = state.status == CallsStatus.idle || state.status == CallsStatus.error;

        return PopScope(
          canPop: canAutoPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop &&
                (state.status == CallsStatus.active ||
                    state.status == CallsStatus.ringingOutgoing)) {
              _onEndCallPressed();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                // 1. Remote Video / Fullscreen placeholder
                Positioned.fill(
                  child: isRemoteVideoActive
                      ? RtcVideoView(participantId: opponentId, isLocal: false, fit: BoxFit.cover)
                      : _buildRemoteFallback(context, displayName, state, localization),
                ),

                // 2. Top Header with Call Info & Status
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: DisplayFeatureLayout.inSubScreen(
                    context,
                    anchorAlignment: Alignment.topLeft,
                    child: SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.black87, Colors.transparent],
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        displayName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      _buildStatusHeader(context, state, localization),
                                    ],
                                  ),
                                ),
                                IconButton.filledTonal(
                                  style: IconButton.styleFrom(
                                    backgroundColor: state.isSpeakerEnabled
                                        ? Colors.white54
                                        : Colors.white24,
                                  ),
                                  icon: Icon(
                                    state.isSpeakerEnabled ? Icons.volume_up : Icons.phone,
                                    color: Colors.white,
                                  ),
                                  tooltip: localization.callActionSpeaker,
                                  onPressed: () {
                                    context.read<CallsBloc>().add(const ToggleSpeakerRequested());
                                  },
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8, right: 16),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: SizedBox(
                                width: 112,
                                height: 160,
                                child: _buildLocalPip(context, state, localUserId, localization),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 4. Reconnecting banner overlay
                if (state.rtcConnectionState == RtcConnectionState.reconnecting)
                  Positioned(
                    top: 80,
                    left: 24,
                    right: 24,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade900.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            localization.callStatusConnectionUnstable,
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 5. Bottom Control Bar
                Positioned.fill(
                  child: DisplayFeatureLayout.inSubScreen(
                    context,
                    anchorAlignment: Alignment.bottomCenter,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SafeArea(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Colors.black87, Colors.transparent],
                            ),
                          ),
                          child: _buildControlsBar(context, state, localization),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRemoteFallback(
    BuildContext context,
    String displayName,
    CallsState state,
    AppLocalizations localization,
  ) {
    return Container(
      color: const Color(0xFF14141E),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 54,
              backgroundColor: Colors.white12,
              backgroundImage: widget.opponentAvatarUrl != null
                  ? NetworkImage(widget.opponentAvatarUrl!)
                  : null,
              child: widget.opponentAvatarUrl == null
                  ? Text(
                      displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 16),
            Text(
              displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (state.status == CallsStatus.ringingOutgoing)
              Text(
                localization.callStatusRinging,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              )
            else
              Text(
                localization.callCameraIsTurnedOff,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusHeader(BuildContext context, CallsState state, AppLocalizations localization) {
    if (state.status == CallsStatus.ringingOutgoing) {
      return Text(
        localization.callStatusCalling,
        style: const TextStyle(color: Colors.white70, fontSize: 13),
      );
    }
    if (state.status == CallsStatus.active) {
      if (state.rtcConnectionState == RtcConnectionState.connected) {
        return Text(
          _formatDuration(_elapsedSeconds),
          style: const TextStyle(
            color: Colors.greenAccent,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        );
      } else if (state.rtcConnectionState == RtcConnectionState.connecting) {
        return Text(
          localization.callStatusConnecting,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        );
      } else if (state.rtcConnectionState == RtcConnectionState.reconnecting) {
        return Text(
          localization.callStatusReconnecting,
          style: const TextStyle(color: Colors.amberAccent, fontSize: 13),
        );
      }
    }
    return const SizedBox.shrink();
  }

  Widget _buildLocalPip(
    BuildContext context,
    CallsState state,
    String localUserId,
    AppLocalizations localization,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF222233),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1.5),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: state.isCameraEnabled
          ? RtcVideoView(participantId: localUserId, isLocal: true, mirror: true, fit: BoxFit.cover)
          : Container(
              color: Colors.black87,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off, color: Colors.white54, size: 28),
                    const SizedBox(height: 4),
                    Text(
                      localization.callCameraOff,
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildControlsBar(BuildContext context, CallsState state, AppLocalizations localization) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Mic toggle
        IconButton.filledTonal(
          iconSize: 28,
          padding: const EdgeInsets.all(14),
          style: IconButton.styleFrom(
            backgroundColor: state.isMicrophoneMuted
                ? Colors.red.withValues(alpha: 0.3)
                : Colors.white24,
          ),
          icon: Icon(
            state.isMicrophoneMuted ? Icons.mic_off : Icons.mic,
            color: state.isMicrophoneMuted ? Colors.redAccent : Colors.white,
          ),
          tooltip: state.isMicrophoneMuted
              ? localization.callActionUnmuteMic
              : localization.callActionMuteMic,
          onPressed: () {
            context.read<CallsBloc>().add(const ToggleMicrophoneRequested());
          },
        ),

        // Camera toggle
        IconButton.filledTonal(
          iconSize: 28,
          padding: const EdgeInsets.all(14),
          style: IconButton.styleFrom(
            backgroundColor: !state.isCameraEnabled
                ? Colors.red.withValues(alpha: 0.3)
                : Colors.white24,
          ),
          icon: Icon(
            state.isCameraEnabled ? Icons.videocam : Icons.videocam_off,
            color: !state.isCameraEnabled ? Colors.redAccent : Colors.white,
          ),
          tooltip: state.isCameraEnabled
              ? localization.callActionDisableCamera
              : localization.callActionEnableCamera,
          onPressed: () {
            context.read<CallsBloc>().add(const ToggleCameraRequested());
          },
        ),

        // Switch camera
        IconButton.filledTonal(
          iconSize: 28,
          padding: const EdgeInsets.all(14),
          style: IconButton.styleFrom(backgroundColor: Colors.white24),
          icon: const Icon(Icons.cameraswitch, color: Colors.white),
          tooltip: localization.callActionSwitchCamera,
          onPressed: state.isCameraEnabled
              ? () {
                  context.read<CallsBloc>().add(const SwitchCameraRequested());
                }
              : null,
        ),

        // End Call FAB
        FloatingActionButton(
          heroTag: 'video_call_end_btn',
          backgroundColor: Colors.redAccent,
          elevation: 4,
          onPressed: _onEndCallPressed,
          child: const Icon(Icons.call_end, color: Colors.white, size: 28),
        ),
      ],
    );
  }
}
