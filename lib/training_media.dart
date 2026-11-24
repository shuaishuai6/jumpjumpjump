class TrainingAudioAssets {
  const TrainingAudioAssets._();

  static const countdownOne = 'audio/audio_1.mp3';
  static const countdownTwo = 'audio/audio_2.mp3';
  static const countdownThree = 'audio/audio_3.mp3';
  static const countdownFour = 'audio/audio_4.mp3';
  static const countdownFive = 'audio/audio_5.mp3';
  static const continueTraining = 'audio/audio_continue.mp3';
  static const sessionCompleted = 'audio/audio_done.mp3';
  static const good = 'audio/audio_good.mp3';
  static const goodRhythm = 'audio/audio_goodRhythm.mp3';
  static const enterFrame = 'audio/audio_inTheShot.mp3';
  static const keepStable = 'audio/audio_stable.mp3';
  static const start = 'audio/audio_start.mp3';
  static const veryGood = 'audio/audio_veryGood.mp3';
  static const backgroundMusic = 'audio/bgm.mp3';
  static const jump = 'audio/jump.mp3';
  static const jumping = 'audio/jumping.mp3';
  static const lastTenSeconds = 'audio/last_ten_seconds.mp3';
  static const lastTenTimes = 'audio/last_ten_times.mp3';
  static const nextGroup = 'audio/next_group.mp3';
  static const countUnit = 'audio/num.mp3';
  static const rest = 'audio/rest.mp3';
  static const skip = 'audio/skip.mp3';

  static const actionCompleted = 'audio/training/mp3/action_completed.mp3';
  static const backLeg = 'audio/training/mp3/back_leg.mp3';
  static const breakOver = 'audio/break_over.mp3';
  static const highKnees = 'audio/training/mp3/high_knees.mp3';
  static const jumpingJack = 'audio/training/mp3/jumping_jack.mp3';
  static const nextAction = 'audio/training/mp3/next.mp3';
  static const running = 'audio/training/mp3/running.mp3';
  static const secondUnit = 'audio/training/mp3/second.mp3';
  static const perMinuteUnit = 'audio/training/mp3/per_minute.mp3';
  static const todayGoalCompleted =
      'audio/training/mp3/today_goal_completed.mp3';
  static const oneMinuteChallenge = 'audio/training/mp3/challenge.mp3';
  static const pacDotLevelTick = 'audio/pac_dot_level_tick.mp3';
  static const fruitNextLevel = 'audio/training/mp3/fruit_next_level.mp3';
  static const fruitUpperBodyPrompt =
      'audio/training/mp3/fruit_upper_body_prompt.mp3';

  static const countdownByValue = {
    1: countdownOne,
    2: countdownTwo,
    3: countdownThree,
    4: countdownFour,
    5: countdownFive,
  };

  static const numberAudioByValue = {
    10: 'audio/training/mp3/10.mp3',
    20: 'audio/training/mp3/20.mp3',
    30: 'audio/training/mp3/30.mp3',
    50: 'audio/training/mp3/50.mp3',
    60: 'audio/training/mp3/60.mp3',
    70: 'audio/training/mp3/70.mp3',
    80: 'audio/training/mp3/80.mp3',
    90: 'audio/training/mp3/90.mp3',
    100: 'audio/training/mp3/100.mp3',
    110: 'audio/training/mp3/110.mp3',
    120: 'audio/training/mp3/120.mp3',
    130: 'audio/training/mp3/130.mp3',
    140: 'audio/training/mp3/140.mp3',
    150: 'audio/training/mp3/150.mp3',
    160: 'audio/training/mp3/160.mp3',
    170: 'audio/training/mp3/170.mp3',
    180: 'audio/training/mp3/180.mp3',
    200: 'audio/training/mp3/200.mp3',
    300: 'audio/training/mp3/300.mp3',
    500: 'audio/training/mp3/500.mp3',
    1000: 'audio/training/mp3/1000.mp3',
    2000: 'audio/training/mp3/2000.mp3',
    5000: 'audio/training/mp3/5000.mp3',
  };

  /// Count targets intentionally exclude values recorded for duration only.
  static const countTargetValues = [
    10,
    20,
    30,
    50,
    100,
    200,
    300,
    500,
    1000,
    2000,
    5000,
  ];

  static const secondTargetValues = [30, 60, 120, 300];
  static const paceTargetValues = [
    60,
    70,
    80,
    90,
    100,
    110,
    120,
    130,
    140,
    150,
    160,
    170,
    180,
  ];
  static const restSecondValues = [10, 20, 30, 60, 120, 300];

  /// Complete catalog of every MP3 currently stored below assets/audio.
  static const audioByKey = {
    'countdown_1': countdownOne,
    'countdown_2': countdownTwo,
    'countdown_3': countdownThree,
    'countdown_4': countdownFour,
    'countdown_5': countdownFive,
    'continue': continueTraining,
    'session_completed': sessionCompleted,
    'good': good,
    'good_rhythm': goodRhythm,
    'enter_frame': enterFrame,
    'keep_stable': keepStable,
    'start': start,
    'very_good': veryGood,
    'background_music': backgroundMusic,
    'jump': jump,
    'jumping': jumping,
    'last_ten_seconds': lastTenSeconds,
    'last_ten_times': lastTenTimes,
    'next_group': nextGroup,
    'count_unit': countUnit,
    'rest': rest,
    'skip': skip,
    'number_10': 'audio/training/mp3/10.mp3',
    'number_20': 'audio/training/mp3/20.mp3',
    'number_30': 'audio/training/mp3/30.mp3',
    'number_50': 'audio/training/mp3/50.mp3',
    'number_60': 'audio/training/mp3/60.mp3',
    'number_70': 'audio/training/mp3/70.mp3',
    'number_80': 'audio/training/mp3/80.mp3',
    'number_90': 'audio/training/mp3/90.mp3',
    'number_100': 'audio/training/mp3/100.mp3',
    'number_110': 'audio/training/mp3/110.mp3',
    'number_120': 'audio/training/mp3/120.mp3',
    'number_130': 'audio/training/mp3/130.mp3',
    'number_140': 'audio/training/mp3/140.mp3',
    'number_150': 'audio/training/mp3/150.mp3',
    'number_160': 'audio/training/mp3/160.mp3',
    'number_170': 'audio/training/mp3/170.mp3',
    'number_180': 'audio/training/mp3/180.mp3',
    'number_200': 'audio/training/mp3/200.mp3',
    'number_300': 'audio/training/mp3/300.mp3',
    'number_500': 'audio/training/mp3/500.mp3',
    'number_1000': 'audio/training/mp3/1000.mp3',
    'number_2000': 'audio/training/mp3/2000.mp3',
    'number_5000': 'audio/training/mp3/5000.mp3',
    'action_completed': actionCompleted,
    'back_leg': backLeg,
    'break_over': breakOver,
    'high_knees': highKnees,
    'jumping_jack': jumpingJack,
    'next_action': nextAction,
    'running': running,
    'second_unit': secondUnit,
    'per_minute_unit': perMinuteUnit,
    'today_goal_completed': todayGoalCompleted,
    'one_minute_challenge': oneMinuteChallenge,
    'pac_dot_level_tick': pacDotLevelTick,
    'fruit_next_level': fruitNextLevel,
    'fruit_upper_body_prompt': fruitUpperBodyPrompt,
  };
}

class TrainingVideoAssets {
  const TrainingVideoAssets._();

  static const jump = 'assets/audio/training/skipping_rope.mp4';
  static const jumpingJack = 'assets/audio/training/jumping_jack.mp4';
  static const backLeg = 'assets/audio/training/kickback.mp4';
  static const running = 'assets/audio/training/running.mp4';
  static const highKnees = 'assets/audio/training/jumping.mp4';

  /// Complete catalog of every MP4 currently stored below assets/audio.
  static const videoByKey = {
    'jump': jump,
    'jumping_jack': jumpingJack,
    'back_leg': backLeg,
    'running': running,
    'high_knees': highKnees,
  };
}

class TrainingActionMedia {
  const TrainingActionMedia({
    required this.audioAsset,
    required this.videoAsset,
  });

  final String audioAsset;
  final String videoAsset;
}

const trainingActionMediaByTitle = <String, TrainingActionMedia>{
  '跳绳': TrainingActionMedia(
    audioAsset: TrainingAudioAssets.skip,
    videoAsset: TrainingVideoAssets.jump,
  ),
  '开合跳': TrainingActionMedia(
    audioAsset: TrainingAudioAssets.jumpingJack,
    videoAsset: TrainingVideoAssets.jumpingJack,
  ),
  '后踢腿': TrainingActionMedia(
    audioAsset: TrainingAudioAssets.backLeg,
    videoAsset: TrainingVideoAssets.backLeg,
  ),
  '原地跑': TrainingActionMedia(
    audioAsset: TrainingAudioAssets.running,
    videoAsset: TrainingVideoAssets.running,
  ),
  '高抬腿': TrainingActionMedia(
    audioAsset: TrainingAudioAssets.highKnees,
    videoAsset: TrainingVideoAssets.highKnees,
  ),
};
