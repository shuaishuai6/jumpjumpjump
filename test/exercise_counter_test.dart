import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/exercise_counter.dart';
import 'package:jumping_rhythm/jump_counter.dart';

JumpPoseSample sample(
  int milliseconds, {
  double hipY = .45,
  double leftKneeY = .65,
  double rightKneeY = .65,
  double leftAnkleY = .86,
  double rightAnkleY = .86,
  double leftAnkleX = .43,
  double rightAnkleX = .57,
}) => JumpPoseSample(
  timestamp: Duration(milliseconds: milliseconds),
  centerY: .5,
  confidence: .9,
  bodySpan: .6,
  visibleLandmarkCount: 12,
  hipY: hipY,
  leftKneeY: leftKneeY,
  rightKneeY: rightKneeY,
  leftAnkleY: leftAnkleY,
  rightAnkleY: rightAnkleY,
  leftShoulderX: .4,
  rightShoulderX: .6,
  leftAnkleX: leftAnkleX,
  rightAnkleX: rightAnkleX,
  torsoVisible: true,
  kneesVisible: true,
  feetVisible: true,
);

void main() {
  test('jumping jack counts an open and close cycle', () {
    final counter = ExerciseCounter(ExerciseMotion.jumpingJack);
    counter.update(sample(0));
    counter.update(sample(300, leftAnkleX: .3, rightAnkleX: .7));
    counter.update(sample(600));
    expect(counter.state.totalJumps, 1);
  });

  test('high knees count alternating raises after neutral', () {
    final counter = ExerciseCounter(ExerciseMotion.highKnees);
    counter.update(sample(0));
    counter.update(sample(300, leftKneeY: .48));
    counter.update(sample(600));
    counter.update(sample(900, rightKneeY: .48));
    expect(counter.state.totalJumps, 2);
  });

  test('kickback counts alternating heel raises after neutral', () {
    final counter = ExerciseCounter(ExerciseMotion.kickback);
    counter.update(sample(0));
    counter.update(sample(300, leftAnkleY: .55));
    counter.update(sample(600));
    counter.update(sample(900, rightAnkleY: .55));
    expect(counter.state.totalJumps, 2);
  });
}
