import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/analytics/analytics_service.dart';

/// Estado imutável do player.
class AudioState {
  final bool isPlaying;
  final bool isLoading;
  final bool hasError;
  final bool isAvailable; // false quando salmo.audio está vazio ou arquivo ausente
  final Duration position;
  final Duration duration;
  /// Asset carregado (ex.: "audios/salmo_023.mp3"). Permite à tela saber de
  /// qual salmo é o áudio global.
  final String? path;

  /// Número do salmo do áudio carregado, ou null.
  int? get numero {
    final m = RegExp(r'salmo_(\d+)').firstMatch(path ?? '');
    return m == null ? null : int.parse(m.group(1)!);
  }

  const AudioState({
    this.isPlaying = false,
    this.isLoading = false,
    this.hasError = false,
    this.isAvailable = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.path,
  });

  AudioState copyWith({
    bool? isPlaying,
    bool? isLoading,
    bool? hasError,
    bool? isAvailable,
    Duration? position,
    Duration? duration,
  }) =>
      AudioState(
        isPlaying: isPlaying ?? this.isPlaying,
        isLoading: isLoading ?? this.isLoading,
        hasError: hasError ?? this.hasError,
        isAvailable: isAvailable ?? this.isAvailable,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        path: path,
      );
}

class AudioPlayerNotifier extends Notifier<AudioState> {
  late final AudioPlayer _player;
  String? _currentPath;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<ProcessingState>? _processingSub;

  @override
  AudioState build() {
    _player = AudioPlayer();

    // Foco de áudio: permite continuar em background e pausa em chamadas
    AudioSession.instance.then((session) => session.configure(
          const AudioSessionConfiguration(
            avAudioSessionCategory: AVAudioSessionCategory.playback,
            androidAudioAttributes: AndroidAudioAttributes(
              contentType: AndroidAudioContentType.music,
              usage: AndroidAudioUsage.media,
            ),
            androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
            androidWillPauseWhenDucked: true,
          ),
        ));

    // Sincroniza posição em tempo real
    _positionSub = _player.positionStream.listen((pos) {
      if (state.isAvailable) {
        state = state.copyWith(position: pos);
      }
    });

    // Sincroniza estado playing/paused
    _playingSub = _player.playingStream.listen((playing) {
      state = state.copyWith(isPlaying: playing);
    });

    // Fim do áudio: just_audio mantém playing=true em "completed". Emite a
    // posição final (a tela de leitura detecta o fim por ela) e volta ao início.
    _processingSub = _player.processingStateStream.listen((ps) async {
      if (ps != ProcessingState.completed) return;
      state = state.copyWith(isPlaying: false, position: state.duration);
      await _player.pause();
      await _player.seek(Duration.zero);
      state = state.copyWith(position: Duration.zero);
    });

    // Limpa player quando o provider é descartado (navegação sai da tela).
    // Cancela as subscriptions primeiro — sem isso, um evento de posição que
    // chegue bem na hora do dispose tentaria atualizar state depois do
    // provider morto.
    ref.onDispose(() {
      _positionSub?.cancel();
      _playingSub?.cancel();
      _processingSub?.cancel();
      _player.dispose();
    });

    return const AudioState();
  }

  /// Carrega o áudio de um salmo. Chame ao abrir a tela de leitura.
  /// [audioPath] é o valor de Salmo.audio (ex.: "audios/salmo_023.mp3").
  /// Se vazio, o player fica desabilitado silenciosamente.
  Future<void> load(String audioPath) async {
    if (audioPath == _currentPath) return; // já carregado
    _currentPath = audioPath;

    if (audioPath.isEmpty) {
      state = const AudioState(isAvailable: false);
      return;
    }

    state = AudioState(isLoading: true, path: audioPath);
    try {
      // Para o áudio anterior: setAudioSource mantém playing=true e a faixa
      // nova começaria sozinha, com o estado do app dizendo "parado".
      await _player.stop();
      // Timeout evita spinner eterno no botão play se um MP3 travar o decoder.
      final dur = await _player
          .setAudioSource(
            AudioSource.uri(Uri.parse('asset:///assets/$audioPath')),
          )
          .timeout(const Duration(seconds: 15));
      state = AudioState(
        isAvailable: true,
        duration: dur ?? Duration.zero,
        path: audioPath,
      );
    } catch (_) {
      // Arquivo ausente no bundle — degradação silenciosa até os MP3 chegarem
      state = const AudioState(isAvailable: false);
      _currentPath = null;
    }
  }

  Future<void> playPause() async {
    if (!state.isAvailable) return;
    if (state.isPlaying) {
      await _player.pause();
    } else {
      // Se chegou ao fim, reinicia
      if (state.position >= state.duration && state.duration > Duration.zero) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
      // Extrai número do salmo do path (ex: audios/salmo_023.mp3 → 23)
      if (_currentPath != null) {
        final match = RegExp(r'salmo_(\d+)').firstMatch(_currentPath!);
        if (match != null) {
          AnalyticsService.instance.logAudioPlayed(int.parse(match.group(1)!));
        }
      }
    }
  }

  Future<void> seek(Duration position) async {
    if (!state.isAvailable) return;
    await _player.seek(position);
  }

  Future<void> stop() async {
    await _player.stop();
    _currentPath = null;
    state = const AudioState();
  }
}

final audioPlayerProvider =
    NotifierProvider<AudioPlayerNotifier, AudioState>(AudioPlayerNotifier.new);
