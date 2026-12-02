#!/usr/bin/env bash
set -euo pipefail
EVO_TEST_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
EVO_TEST_BUILD="$(mktemp -d "${TMPDIR:-/tmp}/evolab-tests.XXXXXX")"
EVO_JAVA_ROOT="${EVO_PROCESSING_APP:-/Applications/Processing.app}/Contents/app/resources/jdk/bin"
if [[ -x "$EVO_JAVA_ROOT/javac" ]]; then
  EVO_JAVAC="$EVO_JAVA_ROOT/javac"
  EVO_JAVA="$EVO_JAVA_ROOT/java"
else
  EVO_JAVAC="javac"
  EVO_JAVA="java"
fi
"$EVO_JAVAC" -encoding UTF-8 -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/EvoCore.java" "$EVO_TEST_ROOT/BodyDesign.java" "$EVO_TEST_ROOT/LabCore.java" "$EVO_TEST_ROOT/tests/CoreTest.java" "$EVO_TEST_ROOT/tests/BalanceTest.java" "$EVO_TEST_ROOT/tests/WalkTest.java" "$EVO_TEST_ROOT/tests/LabTest.java" "$EVO_TEST_ROOT/tests/BodyDesignTest.java" "$EVO_TEST_ROOT/tests/JointLimitTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" CoreTest

"$EVO_JAVA" -cp "$EVO_TEST_BUILD" BalanceTest

"$EVO_JAVA" -cp "$EVO_TEST_BUILD" WalkTest
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" LabTest

"$EVO_JAVA" -cp "$EVO_TEST_BUILD" BodyDesignTest
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" JointLimitTest
"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/FourMuscleWalkTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" FourMuscleWalkTest
"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/HingeTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" HingeTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/GoalTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" GoalTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/RepeatTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" RepeatTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/DisplayContinuityTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" DisplayContinuityTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/ProgressiveGoalTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" ProgressiveGoalTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/EarlyStopMetricsTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" EarlyStopMetricsTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/BodyComparisonTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" BodyComparisonTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/BodyAnalysis.java" "$EVO_TEST_ROOT/tests/BodyAnalysisTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" BodyAnalysisTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/tests/RouteGoalTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" RouteGoalTest

"$EVO_JAVAC" -encoding UTF-8 -cp "$EVO_TEST_BUILD" -d "$EVO_TEST_BUILD" "$EVO_TEST_ROOT/ComparisonLayout.java" "$EVO_TEST_ROOT/tests/ComparisonLayoutTest.java"
"$EVO_JAVA" -cp "$EVO_TEST_BUILD" ComparisonLayoutTest
