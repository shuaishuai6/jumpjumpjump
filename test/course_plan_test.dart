import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jumping_rhythm/course_plan.dart';
import 'package:jumping_rhythm/training_media.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'monthly membership keeps its product id and trial offer id separate',
    () {
      expect(ThirtyDayCourse.monthlyProductId, 'jumping_one_month');
      expect(ThirtyDayCourse.monthlyTrialOfferId, 'jump_free_trial');
      expect(ThirtyDayCourse.productIds, contains('jumping_one_month'));
      expect(ThirtyDayCourse.productIds, isNot(contains('jump_free_trial')));
    },
  );

  test('course access is only newly granted once', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();

    expect(await store.grantCourseAccess(ThirtyDayCourse.id), isTrue);
    expect(await store.grantCourseAccess(ThirtyDayCourse.id), isFalse);
    expect(await store.hasCourseAccess(ThirtyDayCourse.id), isTrue);
  });

  test('course access returns to locked after membership expires', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();

    await store.grantCourseAccess(ThirtyDayCourse.id);
    expect(await store.revokeCourseAccess(ThirtyDayCourse.id), isTrue);
    expect(await store.revokeCourseAccess(ThirtyDayCourse.id), isFalse);
    expect(await store.hasCourseAccess(ThirtyDayCourse.id), isFalse);
  });

  test(
    'custom plan duration persists and can switch back to official',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = CourseProgressStore();

      expect(await store.loadCustomPlanDuration(), isNull);

      for (final duration in CourseProgressStore.customPlanDurations) {
        await store.saveCustomPlanDuration(duration);
        expect(await store.loadCustomPlanDuration(), duration);
      }

      await store.saveCustomPlanDuration(null);
      expect(await store.loadCustomPlanDuration(), isNull);
    },
  );

  test('custom plans keep progress and edited days isolated', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();
    const first = CustomCoursePlan(
      id: 'custom_first',
      name: '晨练计划',
      duration: 7,
    );
    const second = CustomCoursePlan(
      id: 'custom_second',
      name: '晚间计划',
      duration: 14,
    );

    await store.saveCustomPlan(first);
    await store.saveCustomPlan(second);
    await store.completeDay(1, courseId: first.id);
    await store.saveCustomDay(
      ThirtyDayCourse.days.first.copyWith(rounds: 5),
      courseId: first.id,
    );

    expect(await store.loadCustomPlans(), hasLength(2));
    expect(await store.loadCompletedDays(courseId: first.id), {1});
    expect(await store.loadCompletedDays(courseId: second.id), isEmpty);
    expect((await store.loadCustomDays(courseId: first.id))[1]?.rounds, 5);
    expect(await store.loadCustomDays(courseId: second.id), isEmpty);

    await store.saveSelectedCourseId(second.id);
    expect(await store.loadSelectedCourseId(), second.id);

    await store.deleteCustomPlan(first.id);
    expect((await store.loadCustomPlans()).map((plan) => plan.id), [second.id]);
    expect(await store.loadCompletedDays(courseId: first.id), isEmpty);
    expect(await store.loadCustomDays(courseId: first.id), isEmpty);
  });

  test('workout targets normalize to values with recorded audio', () {
    expect(normalizeWorkoutValue(WorkoutBlockType.jumpCount, 35), 30);
    expect(
      normalizeWorkoutValue(WorkoutBlockType.timedExercise, 40),
      workoutSecondOptions.first,
    );
    expect(
      ThirtyDayCourse.days
          .expand((day) => day.blocks)
          .where((block) => block.type == WorkoutBlockType.jumpCount)
          .every((block) => workoutCountOptions.contains(block.value)),
      isTrue,
    );
    expect(
      ThirtyDayCourse.days
          .expand((day) => day.blocks)
          .where((block) => block.type != WorkoutBlockType.jumpCount)
          .every((block) => workoutSecondOptions.contains(block.value)),
      isTrue,
    );
    expect(
      ThirtyDayCourse.days.every(
        (day) => workoutSecondOptions.contains(day.restSeconds),
      ),
      isTrue,
    );
  });

  test('course action cues use the fixed action, value, and unit audio', () {
    const block = WorkoutBlock(
      title: '跳绳',
      type: WorkoutBlockType.jumpCount,
      value: 200,
    );

    expect(courseBlockAudioAssets(block), [
      TrainingAudioAssets.nextAction,
      TrainingAudioAssets.skip,
      'audio/training/mp3/200.mp3',
      TrainingAudioAssets.countUnit,
    ]);
  });

  test('short count options map to the newly recorded number audio', () {
    expect(workoutCountOptions, containsAll([10, 20, 30, 50]));

    for (final count in [10, 20, 30, 50]) {
      final assets = courseBlockAudioAssets(
        WorkoutBlock(
          title: '跳绳',
          type: WorkoutBlockType.jumpCount,
          value: count,
        ),
      );
      expect(assets, contains('audio/training/mp3/$count.mp3'));
    }
  });

  test('all selectable count and second values have number audio', () {
    expect(
      workoutCountOptions.every(
        TrainingAudioAssets.numberAudioByValue.containsKey,
      ),
      isTrue,
    );
    expect(
      workoutSecondOptions.every(
        TrainingAudioAssets.numberAudioByValue.containsKey,
      ),
      isTrue,
    );
    expect(
      TrainingAudioAssets.restSecondValues.every(
        TrainingAudioAssets.numberAudioByValue.containsKey,
      ),
      isTrue,
    );
    expect(workoutPaceOptions, [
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
    ]);
    expect(
      workoutPaceOptions.every(
        TrainingAudioAssets.numberAudioByValue.containsKey,
      ),
      isTrue,
    );
  });

  test('training media catalogs cover all current MP3 and MP4 assets', () {
    expect(TrainingAudioAssets.audioByKey, hasLength(59));
    expect(TrainingAudioAssets.audioByKey.values.toSet(), hasLength(59));
    expect(
      TrainingAudioAssets.countdownByValue.keys,
      containsAll(<int>[1, 2, 3, 4, 5]),
    );
    expect(
      TrainingAudioAssets.audioByKey['background_music'],
      TrainingAudioAssets.backgroundMusic,
    );
    expect(
      TrainingAudioAssets.audioByKey['fruit_next_level'],
      TrainingAudioAssets.fruitNextLevel,
    );
    expect(TrainingVideoAssets.videoByKey, hasLength(5));
    expect(TrainingVideoAssets.videoByKey.values.toSet(), hasLength(5));

    for (final media in trainingActionMediaByTitle.values) {
      expect(TrainingAudioAssets.audioByKey.values, contains(media.audioAsset));
      expect(TrainingVideoAssets.videoByKey.values, contains(media.videoAsset));
    }
  });
}
