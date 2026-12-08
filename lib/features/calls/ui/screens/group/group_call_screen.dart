import 'dart:async';

import 'package:collab_tasks/core/ui/responsive/display_feature_layout.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/calls/data/services/call_picture_in_picture_service.dart';
import 'package:collab_tasks/features/calls/domain/models/call_error_type.dart';
import 'package:collab_tasks/features/calls/domain/models/call_identity.dart';
import 'package:collab_tasks/features/calls/domain/models/call_participant.dart';
import 'package:collab_tasks/features/calls/domain/models/call_type.dart';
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

class GroupCallScreen extends StatefulWidget {
  final String callId;
  final String groupName;
  final CallType callType;

  const GroupCallScreen({
    super.key,
    required this.callId,
    required this.groupName,
    required this.callType,
  });

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> with WidgetsBindingObserver {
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
    if (!_pictureInPictureEntryRequested) {
      _pictureInPictureEntryRequested = true;
      _pictureInPictureEntry = _pictureInPictureService.enterPictureInPicture(
        _pictureInPictureConfiguration(bloc.state),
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

  CallPictureInPictureConfiguration _pictureInPictureConfiguration(CallsState state) {
    String? remoteParticipantId;
    var displayName = widget.groupName;
    var localParticipantId = state.currentUserId ?? '';
    for (final mediaState in state.participantMediaStates) {
      if (mediaState.isLocal) {
        localParticipantId = mediaState.participantId;
      } else {
        remoteParticipantId ??= mediaState.participantId;
      }
    }
    for (final participant in state.activeCall?.participants ?? const <CallParticipant>[]) {
      if (participant.status == CallParticipantStatus.connected &&
          normalizeCallIdentity(participant.userId) != normalizeCallIdentity(localParticipantId)) {
        remoteParticipantId = participant.userId;
        displayName = participant.displayName;
        break;
      }
    }
    return CallPictureInPictureConfiguration(
      callId: state.activeCall?.id ?? widget.callId,
      displayName: displayName,
      remoteParticipantId: remoteParticipantId,
      isVideo: widget.callType == CallType.video,
      isGroup: true,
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
        _onLeaveCallPressed();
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
      unawaited(_pictureInPictureService.prepare(_pictureInPictureConfiguration(state)));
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

  void _onLeaveCallPressed() {
    context.read<CallsBloc>().add(const LeaveCallRequested());
  }

  void _onEndCallPressed() {
    final activeCallId = context.read<CallsBloc>().state.activeCall?.id ?? widget.callId;
    context.read<CallsBloc>().add(EndCallRequested(callId: activeCallId));
  }

  String _formatRtcConnectionState(
    RtcConnectionState connectionState,
    AppLocalizations localization,
  ) {
    switch (connectionState) {
      case RtcConnectionState.connecting:
        return localization.callStatusConnecting;
      case RtcConnectionState.connected:
        return localization.callStatusConnected;
      case RtcConnectionState.reconnecting:
        return localization.callStatusReconnecting;
      case RtcConnectionState.failed:
        return localization.callStatusConnectionFailed;
      case RtcConnectionState.disconnected:
        return localization.callStatusDisconnected;
    }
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

  void _showInviteDialog(BuildContext context, AppLocalizations localization) {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(localization.callInviteParticipant),
        content: TextField(
          controller: textController,
          decoration: InputDecoration(
            hintText: localization.callEnterUserIdOrName,
            labelText: localization.callParticipantLabel,
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(localization.cancel)),
          FilledButton(
            onPressed: () {
              final id = textController.text.trim();
              if (id.isNotEmpty) {
                final displayName = id.contains('@') ? id : '${localization.callUserFallback} $id';
                context.read<CallsBloc>().add(
                  InviteParticipantRequested(userId: id, displayName: displayName),
                );
                Navigator.of(ctx).pop();
              }
            },
            child: Text(localization.callActionInvite),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localization = AppLocalizations.of(context)!;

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
              previous.participantMediaStates != current.participantMediaStates) ||
          (current.status == CallsStatus.active &&
              previous.isMicrophoneMuted != current.isMicrophoneMuted),
      listener: (context, state) {
        _syncCallTimer(state);

        if (state.status == CallsStatus.idle || state.status == CallsStatus.error) {
          Navigator.of(context).pop();
        } else if (state.errorType != null && state.status == CallsStatus.active) {
          // Non-fatal error during an active call (e.g. toggle mic/camera failed).
          // Show a SnackBar but do NOT pop the screen — the call continues.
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
        final localMediaStates = state.participantMediaStates.where(
          (mediaState) => mediaState.isLocal,
        );
        final mappedLocalUserId = localMediaStates.isEmpty
            ? localUserId
            : localMediaStates.first.participantId;
        final isHost =
            (state.activeCall != null &&
                (normalizeCallIdentity(state.activeCall!.callerId) ==
                        normalizeCallIdentity(localUserId) ||
                    normalizeCallIdentity(state.activeCall!.callerId) ==
                        normalizeCallIdentity(mappedLocalUserId))) ||
            (state.activeCall?.participants.any(
                  (p) =>
                      (normalizeCallIdentity(p.userId) == normalizeCallIdentity(localUserId) ||
                          normalizeCallIdentity(p.userId) ==
                              normalizeCallIdentity(mappedLocalUserId)) &&
                      p.role == CallParticipantRole.host,
                ) ??
                false);

        // Merge domain participants with RTC media states (excluding participants who left or declined)
        final callParticipants = (state.activeCall?.participants ?? [])
            .where(
              (p) =>
                  p.status != CallParticipantStatus.left &&
                  p.status != CallParticipantStatus.declined &&
                  !state.offlineParticipantIds.contains(normalizeCallIdentity(p.userId)),
            )
            .toList();
        // CallKit can navigate to the group screen before the first Firestore
        // snapshot arrives. RTC may already know about local/remote users, so
        // render those tiles instead of keeping the whole grid on a spinner.
        final participants = callParticipants.isNotEmpty
            ? callParticipants
            : state.participantMediaStates
                  .map(
                    (mediaState) => CallParticipant(
                      userId: mediaState.isLocal ? localUserId : mediaState.participantId,
                      displayName: mediaState.isLocal ? localUserId : mediaState.participantId,
                      role: mediaState.isLocal
                          ? CallParticipantRole.host
                          : CallParticipantRole.participant,
                      status: CallParticipantStatus.connected,
                    ),
                  )
                  .toList();

        CallParticipant? compactParticipant;
        final normalizedLocalUserId = normalizeCallIdentity(mappedLocalUserId);
        for (final participant in participants) {
          if (participant.status == CallParticipantStatus.connected &&
              normalizeCallIdentity(participant.userId) != normalizedLocalUserId) {
            compactParticipant = participant;
            break;
          }
        }

        if (_isInPictureInPicture) {
          return Scaffold(
            body: CallPictureInPicture(
              displayName: compactParticipant?.displayName ?? widget.groupName,
              remoteParticipantId: compactParticipant?.userId,
              isVideo: widget.callType == CallType.video,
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
              _onLeaveCallPressed();
            }
          },
          child: DisplayFeatureLayout.inSubScreen(
            context,
            anchorAlignment: Alignment.topLeft,
            child: Scaffold(
              backgroundColor: const Color(0xFF12121A),
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                automaticallyImplyLeading: false,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.groupName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          state.rtcConnectionState == RtcConnectionState.connected
                              ? _formatDuration(_elapsedSeconds)
                              : _formatRtcConnectionState(state.rtcConnectionState, localization),
                          style: TextStyle(
                            color: state.rtcConnectionState == RtcConnectionState.connected
                                ? Colors.greenAccent
                                : Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            localization.callParticipantsCount(participants.length),
                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
                    tooltip: localization.callActionInvite,
                    onPressed: () => _showInviteDialog(context, localization),
                  ),
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: state.isSpeakerEnabled ? Colors.white54 : Colors.white24,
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
              body: Column(
                children: [
                  // Reconnecting warning banner
                  if (state.rtcConnectionState == RtcConnectionState.reconnecting)
                    Container(
                      width: double.infinity,
                      color: Colors.amber.shade900,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        localization.callStatusReconnecting,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),

                  // Participant Grid
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: _buildParticipantGrid(
                        context,
                        state,
                        participants,
                        localUserId,
                        localization,
                      ),
                    ),
                  ),

                  // Controls Bar
                  _buildControlsBar(context, state, isHost, localization),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildParticipantGrid(
    BuildContext context,
    CallsState state,
    List<CallParticipant> participants,
    String localUserId,
    AppLocalizations localization,
  ) {
    if (participants.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Colors.white54));
    }

    final count = participants.length;
    final crossAxisCount = count <= 2 ? 1 : 2;

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: count == 1 ? 1.4 : 1.0,
      ),
      itemCount: count,
      itemBuilder: (context, index) {
        final participant = participants[index];
        final normalizedParticipantId = normalizeCallIdentity(participant.userId);
        final matchingMediaStates = state.participantMediaStates.where(
          (mediaState) =>
              normalizeCallIdentity(mediaState.participantId) == normalizedParticipantId,
        );
        final localMediaStates = state.participantMediaStates.where((m) => m.isLocal);
        final mappedMediaState = matchingMediaStates.isEmpty ? null : matchingMediaStates.first;
        final localMediaState = localMediaStates.isEmpty ? null : localMediaStates.first;
        final isLocal =
            participant.userId == localUserId ||
            mappedMediaState?.isLocal == true ||
            (mappedMediaState == null &&
                localMediaState != null &&
                normalizeCallIdentity(localMediaState.participantId) == normalizedParticipantId);
        final mediaState =
            mappedMediaState ??
            (isLocal ? localMediaState : null) ??
            RtcParticipantMediaState(
              participantId: participant.userId,
              isLocal: isLocal,
              isAudioMuted: isLocal ? state.isMicrophoneMuted : false,
              isVideoEnabled: isLocal ? state.isCameraEnabled : false,
            );

        final isSpeaking = mediaState.isSpeaking;
        final isVideoEnabled =
            widget.callType == CallType.video &&
            (isLocal ? state.isCameraEnabled : mediaState.isVideoEnabled);

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSpeaking ? Colors.green : Colors.transparent, width: 2.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Video View or Avatar Fallback
              if (isVideoEnabled)
                RtcVideoView(
                  participantId: participant.userId,
                  isLocal: isLocal,
                  fit: BoxFit.cover,
                  mirror: isLocal,
                )
              else
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: crossAxisCount == 2 ? 28 : 36,
                        backgroundColor: Colors.white12,
                        backgroundImage: participant.avatarUrl != null
                            ? NetworkImage(participant.avatarUrl!)
                            : null,
                        child: participant.avatarUrl == null
                            ? Text(
                                participant.displayName.isNotEmpty
                                    ? participant.displayName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  fontSize: crossAxisCount == 2 ? 22 : 28,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      if (participant.status == CallParticipantStatus.ringing) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade900.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: crossAxisCount == 2 ? 8 : 10,
                                height: crossAxisCount == 2 ? 8 : 10,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                localization.callStatusCalling,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: crossAxisCount == 2 ? 10 : 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              // Bottom participant name tag & indicators
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: crossAxisCount == 2 ? 6 : 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isLocal
                                ? '${participant.displayName} ${localization.callParticipantYou}'
                                : (participant.status == CallParticipantStatus.ringing
                                      ? '${participant.displayName} ${localization.callParticipantCalling}'
                                      : participant.displayName),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: crossAxisCount == 2 ? 11 : 12,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    // Mute icon
                    if (isLocal ? state.isMicrophoneMuted : mediaState.isAudioMuted) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.8),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.mic_off,
                          size: crossAxisCount == 2 ? 12 : 14,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControlsBar(
    BuildContext context,
    CallsState state,
    bool isHost,
    AppLocalizations localization,
  ) {
    return Container(
      color: Colors.black87,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Mic mute toggle
            IconButton.filledTonal(
              iconSize: 26,
              padding: const EdgeInsets.all(10),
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

            // Video toggle (if video call)
            if (widget.callType == CallType.video) ...[
              IconButton.filledTonal(
                iconSize: 26,
                padding: const EdgeInsets.all(10),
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
              IconButton.filledTonal(
                iconSize: 26,
                padding: const EdgeInsets.all(10),
                style: IconButton.styleFrom(backgroundColor: Colors.white24),
                icon: const Icon(Icons.cameraswitch, color: Colors.white),
                tooltip: localization.callActionSwitchCamera,
                onPressed: state.isCameraEnabled
                    ? () {
                        context.read<CallsBloc>().add(const SwitchCameraRequested());
                      }
                    : null,
              ),
            ],

            // Leave call button
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.amber.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: _onLeaveCallPressed,
              icon: const Icon(Icons.call_end, size: 20),
              label: Text(localization.callActionLeave),
            ),

            // End call for all (Host only)
            if (isHost)
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.red),
                icon: const Icon(Icons.power_settings_new, color: Colors.white),
                tooltip: localization.callActionEndForAll,
                onPressed: _onEndCallPressed,
              ),
          ],
        ),
      ),
    );
  }
}
