/// Rule constants. Must equal docs/prototype/pipe_sim.py.
abstract final class Rules {
  static const grace = 0.09;
  static const dotCore = 0.06;
  static const perfectCov = 0.90;
  static const goodCov = 0.60;
  static const smearOk = 0.06;
  static const star3 = 0.94;
  static const star2 = 0.80;
  static const star1 = 0.62;
  static const slumpShare = 0.22;
  static const slumpMin = 4;
  static const sugarRushStreak = 8;
  static const sugarRushSeconds = 6.0;
  static const leadIn = 1.6;
  static const bellRest = 1.0;
  static const dotLength = 0.16;
  static const finishDelay = 0.6;
  static const sampleRate = 120.0; // Hz, recording and internal substep

  // Points
  static const neatPoints = 100;
  static const finePoints = 50;
  static const smudgePoints = -25;
  static const goldenBonus = 150;
  static const flowStep = 0.05;
  static const flowCap = 20;

  // Lunch Rush
  static const rushStartClock = 30.0;
  static const rushHandOff = 0.8;
  static const rushBaseSeconds = 1.75;
  static const rushAccSeconds = 9.0;
  static const rushMilestones = [5, 10, 15, 20, 30, 40, 50];
  static const rushMilestoneTips = [10, 15, 20, 25, 35, 45, 60];
  static const slumpAnim = 0.9;
  static const rushSpeedStep = 0.045;
  static const rushSpeedCap = 1.9;
  static const rushGapMinFloor = 0.22;
  static const rushGapMaxFloor = 0.3;

  // Seeds
  static const seedBumpStep = 104729;

  // Visual
  static const scrollDpPerSecond = 200.0;
}
