import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'training_media.dart';

enum WorkoutBlockType { jumpCount, timedExercise, rest }

const workoutCountOptions = TrainingAudioAssets.countTargetValues;
const workoutSecondOptions = TrainingAudioAssets.secondTargetValues;
const workoutPaceOptions = TrainingAudioAssets.paceTargetValues;

int normalizeWorkoutValue(WorkoutBlockType type, int value) {
  final options = type == WorkoutBlockType.jumpCount
      ? workoutCountOptions
      : workoutSecondOptions;
  return options.reduce(
    (best, option) =>
        (option - value).abs() < (best - value).abs() ? option : best,
  );
}

List<String> courseBlockAudioAssets(
  WorkoutBlock block, {
  bool includeNext = true,
}) {
  final action = trainingActionMediaByTitle[block.title]?.audioAsset;
  final number = TrainingAudioAssets.numberAudioByValue[block.value];
  return [
    if (includeNext) TrainingAudioAssets.nextAction,
    ?action,
    ?number,
    block.type == WorkoutBlockType.jumpCount
        ? TrainingAudioAssets.countUnit
        : TrainingAudioAssets.secondUnit,
  ];
}

class WorkoutBlock {
  const WorkoutBlock({
    required this.title,
    required this.type,
    required this.value,
    this.note,
  });

  final String title;
  final WorkoutBlockType type;
  final int value;
  final String? note;

  WorkoutBlock copyWith({String? title, WorkoutBlockType? type, int? value}) {
    return WorkoutBlock(
      title: title ?? this.title,
      type: type ?? this.type,
      value: value ?? this.value,
      note: note,
    );
  }

  String get targetLabel {
    return switch (type) {
      WorkoutBlockType.jumpCount => '$value 次',
      WorkoutBlockType.timedExercise => '$value秒',
      WorkoutBlockType.rest => value == 0 ? '无需休息' : '休息 $value秒',
    };
  }
}

class CourseDay {
  const CourseDay({
    required this.day,
    required this.stage,
    required this.title,
    required this.subtitle,
    required this.rounds,
    required this.restSeconds,
    required this.blocks,
  });

  final int day;
  final String stage;
  final String title;
  final String subtitle;
  final int rounds;
  final int restSeconds;
  final List<WorkoutBlock> blocks;

  bool get hasFlexibleProgression => day >= 8;

  CourseDay copyWith({
    int? rounds,
    int? restSeconds,
    List<WorkoutBlock>? blocks,
  }) {
    return CourseDay(
      day: day,
      stage: stage,
      title: title,
      subtitle: subtitle,
      rounds: rounds ?? this.rounds,
      restSeconds: restSeconds ?? this.restSeconds,
      blocks: blocks ?? this.blocks,
    );
  }

  Map<String, Object?> toJson() => {
    'day': day,
    'rounds': rounds,
    'restSeconds': restSeconds,
    'blocks': blocks
        .map(
          (block) => {
            'title': block.title,
            'type': block.type.name,
            'value': block.value,
          },
        )
        .toList(),
  };

  factory CourseDay.fromJson(Map<String, dynamic> json) {
    final blocks = (json['blocks'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (block) => WorkoutBlock(
            title: block['title'] as String? ?? '跳绳',
            type: WorkoutBlockType.values.firstWhere(
              (type) => type.name == block['type'],
              orElse: () => WorkoutBlockType.jumpCount,
            ),
            value: normalizeWorkoutValue(
              WorkoutBlockType.values.firstWhere(
                (type) => type.name == block['type'],
                orElse: () => WorkoutBlockType.jumpCount,
              ),
              (block['value'] as num?)?.toInt() ?? 0,
            ),
          ),
        )
        .toList();
    final official = ThirtyDayCourse.days[(json['day'] as num).toInt() - 1];
    return official.copyWith(
      rounds: (json['rounds'] as num?)?.toInt(),
      restSeconds: normalizeWorkoutValue(
        WorkoutBlockType.rest,
        (json['restSeconds'] as num?)?.toInt() ?? official.restSeconds,
      ),
      blocks: blocks.isEmpty ? null : blocks,
    );
  }
}

class ThirtyDayCourse {
  static const id = 'jumping_30_day_progressive_v1';
  static const weeklyProductId = 'jumping_one_week';
  static const monthlyProductId = 'jumping_one_month';
  static const monthlyTrialOfferId = 'jump_free_trial';
  static const yearlyProductId = 'jumping_one_year';
  static const foreverProductId = 'jumping_forever';
  static const subscriptionProductIds = {
    weeklyProductId,
    monthlyProductId,
    yearlyProductId,
  };
  static const productIds = {
    weeklyProductId,
    monthlyProductId,
    yearlyProductId,
    foreverProductId,
  };

  static final List<CourseDay> days = List.unmodifiable([
    for (var day = 1; day <= 7; day++)
      CourseDay(
        day: day,
        stage: '初级适应期',
        title: '建立跳绳节奏',
        subtitle: '小容量、充分休息，先把动作做稳',
        rounds: 3,
        restSeconds: 60,
        blocks: _beginnerBlocks,
      ),
    for (var day = 8; day <= 15; day++)
      CourseDay(
        day: day,
        stage: '中级强化期',
        title: '提升连续能力',
        subtitle: '逐步接近连续 200 次，必要时允许分段完成',
        rounds: 4,
        restSeconds: 30,
        blocks: _intermediateBlocks,
      ),
    for (var day = 16; day <= 23; day++)
      CourseDay(
        day: day,
        stage: '高级提升期',
        title: '无间断串联',
        subtitle: '动作之间尽量连续，轮间保留恢复时间',
        rounds: day <= 18 ? 3 : 4,
        restSeconds: 60,
        blocks: _advancedBlocks,
      ),
    for (var day = 24; day <= 30; day++)
      CourseDay(
        day: day,
        stage: '冲刺塑形期',
        title: '稳定训练密度',
        subtitle: '以 4 轮为标准，状态良好时再挑战更高密度',
        rounds: 4,
        restSeconds: day <= 25 ? 60 : 30,
        blocks: _advancedBlocks,
      ),
  ]);

  static const _beginnerBlocks = [
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '开合跳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '高抬腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '后踢腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '原地跑', type: WorkoutBlockType.timedExercise, value: 30),
  ];

  static const _intermediateBlocks = [
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '开合跳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '高抬腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '后踢腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '原地跑', type: WorkoutBlockType.timedExercise, value: 30),
  ];

  static const _advancedBlocks = [
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '开合跳', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '高抬腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 200),
    WorkoutBlock(title: '后踢腿', type: WorkoutBlockType.jumpCount, value: 100),
    WorkoutBlock(title: '原地跑', type: WorkoutBlockType.timedExercise, value: 30),
  ];
}

class CustomCoursePlan {
  const CustomCoursePlan({
    required this.id,
    required this.name,
    required this.duration,
  });

  final String id;
  final String name;
  final int duration;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'duration': duration,
  };

  factory CustomCoursePlan.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final name = json['name'] as String? ?? '';
    final duration = (json['duration'] as num?)?.toInt() ?? 0;
    if (id.isEmpty ||
        name.trim().isEmpty ||
        !CourseProgressStore.customPlanDurations.contains(duration)) {
      throw const FormatException('Invalid custom course plan');
    }
    return CustomCoursePlan(id: id, name: name.trim(), duration: duration);
  }
}

class CourseProgressStore {
  static const _completedDaysKey = 'course_completed_days_v1';
  static const _entitledCoursesKey = 'course_entitlements_v1';
  static const _customDaysKey = 'course_custom_days_v1';
  static const _customPlanDurationKey = 'course_custom_plan_duration_v1';
  static const _customPlansKey = 'course_custom_plans_v2';
  static const _selectedCourseIdKey = 'course_selected_id_v2';

  static const customPlanDurations = [3, 7, 14, 30];

  String _completedDaysKeyFor(String courseId) => courseId == ThirtyDayCourse.id
      ? _completedDaysKey
      : 'course_completed_days_v2_$courseId';

  String _customDaysKeyFor(String courseId) => courseId == ThirtyDayCourse.id
      ? _customDaysKey
      : 'course_custom_days_v2_$courseId';

  Future<Set<int>> loadCompletedDays({
    String courseId = ThirtyDayCourse.id,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_completedDaysKeyFor(courseId)) ??
            const <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
  }

  Future<void> completeDay(
    int day, {
    String courseId = ThirtyDayCourse.id,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final days = await loadCompletedDays(courseId: courseId)
      ..add(day);
    await preferences.setStringList(
      _completedDaysKeyFor(courseId),
      days.map((value) => value.toString()).toList()..sort(),
    );
  }

  Future<bool> hasCourseAccess(String courseId) async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_entitledCoursesKey) ?? const <String>[])
        .contains(courseId);
  }

  Future<bool> grantCourseAccess(String courseId) async {
    final preferences = await SharedPreferences.getInstance();
    final courses = preferences.getStringList(_entitledCoursesKey) ?? [];
    if (courses.contains(courseId)) return false;
    courses.add(courseId);
    await preferences.setStringList(_entitledCoursesKey, courses);
    return true;
  }

  Future<bool> revokeCourseAccess(String courseId) async {
    final preferences = await SharedPreferences.getInstance();
    final courses = preferences.getStringList(_entitledCoursesKey) ?? [];
    if (!courses.remove(courseId)) return false;
    await preferences.setStringList(_entitledCoursesKey, courses);
    return true;
  }

  Future<void> markDayCompleted(String courseId, int day) async {
    await completeDay(day, courseId: courseId);
  }

  Future<Map<int, CourseDay>> loadCustomDays({
    String courseId = ThirtyDayCourse.id,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final raw =
        preferences.getStringList(_customDaysKeyFor(courseId)) ??
        const <String>[];
    final customDays = <int, CourseDay>{};
    for (final item in raw) {
      try {
        final day = CourseDay.fromJson(
          Map<String, dynamic>.from(jsonDecode(item) as Map),
        );
        customDays[day.day] = day;
      } on FormatException {
        // Ignore one damaged custom day.
      } on TypeError {
        // Ignore an incompatible older custom day.
      }
    }
    return customDays;
  }

  Future<void> saveCustomDay(
    CourseDay day, {
    String courseId = ThirtyDayCourse.id,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final customDays = await loadCustomDays(courseId: courseId)
      ..[day.day] = day;
    await preferences.setStringList(
      _customDaysKeyFor(courseId),
      customDays.values.map((value) => jsonEncode(value.toJson())).toList(),
    );
  }

  Future<List<CustomCoursePlan>> loadCustomPlans() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getStringList(_customPlansKey) ?? const <String>[];
    final plans = <CustomCoursePlan>[];
    for (final item in raw) {
      try {
        plans.add(
          CustomCoursePlan.fromJson(
            Map<String, dynamic>.from(jsonDecode(item) as Map),
          ),
        );
      } on FormatException {
        // Ignore one damaged custom plan.
      } on TypeError {
        // Ignore an incompatible custom plan.
      }
    }
    return plans;
  }

  Future<void> saveCustomPlan(CustomCoursePlan plan) async {
    final preferences = await SharedPreferences.getInstance();
    final plans = await loadCustomPlans();
    final index = plans.indexWhere((item) => item.id == plan.id);
    if (index == -1) {
      plans.add(plan);
    } else {
      plans[index] = plan;
    }
    await preferences.setStringList(
      _customPlansKey,
      plans.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }

  Future<void> deleteCustomPlan(String courseId) async {
    if (courseId == ThirtyDayCourse.id) return;
    final preferences = await SharedPreferences.getInstance();
    final plans = await loadCustomPlans()
      ..removeWhere((plan) => plan.id == courseId);
    await preferences.setStringList(
      _customPlansKey,
      plans.map((item) => jsonEncode(item.toJson())).toList(),
    );
    await preferences.remove(_completedDaysKeyFor(courseId));
    await preferences.remove(_customDaysKeyFor(courseId));
    if (await loadSelectedCourseId() == courseId) {
      await saveSelectedCourseId(ThirtyDayCourse.id);
    }
  }

  Future<String> loadSelectedCourseId() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_selectedCourseIdKey) ?? ThirtyDayCourse.id;
  }

  Future<void> saveSelectedCourseId(String courseId) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_selectedCourseIdKey, courseId);
  }

  Future<int?> loadCustomPlanDuration() async {
    final preferences = await SharedPreferences.getInstance();
    final duration = preferences.getInt(_customPlanDurationKey);
    return customPlanDurations.contains(duration) ? duration : null;
  }

  Future<void> saveCustomPlanDuration(int? duration) async {
    final preferences = await SharedPreferences.getInstance();
    if (duration == null) {
      await preferences.remove(_customPlanDurationKey);
      return;
    }
    if (!customPlanDurations.contains(duration)) {
      throw ArgumentError.value(duration, 'duration', 'Unsupported duration');
    }
    await preferences.setInt(_customPlanDurationKey, duration);
  }
}
