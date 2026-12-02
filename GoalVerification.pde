boolean goalVerifyDone=false;
int goalVerifyStage=0,goalVerifyFrame=0;
String goalVerifyPath;
double goalVerifyScore,goalVerifyDuration;
void verifyGoalTraining(){
  if(goalVerifyDone)return;
  if(goalVerifyStage==0){
    autoRepeat=false;closeDesigner();trainingGoal=5;newExperiment(false);paused=true;
    verifyClick(220,264);verifyCheck(draftFinish==6&&settingsDirty()&&evolution.goalDistance==5,"goal draft does not alter running finish line");
    verifyClick(210,360);verifyCheck(draftFinish==5&&!settingsDirty(),"goal draft cancel");
    EvoCore.Creature watched=visibleCreature();boolean continuous=true;
    int steps=0;while(!evolution.goalReached&&steps++<16000){evolution.step();if(!evolution.goalReached&&visibleCreature()!=watched)continuous=false;}
    verifyCheck(continuous,"training viewport keeps the same creature until arrival");
    verifyCheck(visibleCreature()==evolution.goalWinner,"arrival viewport shows the actual winner");
    verifyCheck(evolution.goalReached&&evolution.goalWinner.arrived,"real five metre arrival completes learning");
    goalVerifyScore=evolution.bestScore;goalVerifyDuration=evolution.elapsed;finishGoalTraining();goalVerifyPath=lastSavedPath;
    verifyCheck(paused&&goalNotified&&new File(goalVerifyPath).isFile(),"arrival pauses and automatically saves result");
    int count=labRecords.size();finishGoalTraining();verifyCheck(count==labRecords.size()&&goalVerifyPath.equals(lastSavedPath),"completion is handled once");
    LabCore.Record saved=readRecord(recordJSON(labRecords.get(labRecords.size()-1)));
    verifyCheck(saved.kind.equals("goal")&&saved.config.goalDistance==5&&saved.result.duration==goalVerifyDuration,"notebook goal and arrival duration round trip");
    world.resetCamera();goalVerifyStage=1;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==1&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-goal-finished.png"));
    verifyClick(350,576);verifyCheck(mode==1&&!paused,"completed learning offers arrival replay");
    loadResult(new File(goalVerifyPath));paused=true;
    verifyCheck(importedFinish==5&&importedGoalReached&&episodeDuration()==goalVerifyDuration,"saved goal result restores duration");
    for(int i=0;i<Math.round(goalVerifyDuration/EvoCore.DT);i++){replay.step();reference.step();replayElapsed+=EvoCore.DT;}
    verifyCheck(replay.arrived&&Math.abs(replay.score()-goalVerifyScore)<1e-9,"saved arrival replay is exact");
    goalVerifyStage=2;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==2&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-goal-replay.png"));
    designOpen=false;labOpen=false;body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);terrain=new EvoCore.Terrain(0);trainingGoal=5;newExperiment(false);openDesigner(true);
    goalVerifyStage=3;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==3&&frameCount>goalVerifyFrame+8){
    closeDesigner();paused=true;
    int ticks=0;while(!evolution.goalReached&&ticks++<16000)evolution.step();finishGoalTraining();
    int done=evolution.completedGenerations;EvoCore.Genome winner=evolution.champion.copy();
    verifyClick(930,116);verifyCheck(autoRepeat&&!paused,"repeat toggle enables automatic next attempt");
    paused=true;tickGoalRepeat(3);verifyCheck(evolution.goalReached,"manual pause prevents repeat");
    paused=false;tickGoalRepeat(1);verifyCheck(evolution.goalReached,"arrival remains visible before repeat");
    tickGoalRepeat(1.1f);verifyCheck(!evolution.goalReached&&evolution.elapsed==0&&evolution.generation==done+1,"arrival automatically starts next generation");
    verifyCheck(evolution.completedGenerations==done&&java.util.Arrays.equals(winner.genes,evolution.population[0].genome.genes),"repeat keeps learned winner and history");
    verifyCheck(visibleCreature()==evolution.population[0],"repeat viewport follows the newly inherited elite");
    goalVerifyStage=4;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==4&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-goal-repeat.png"));
    for(int attempt=0;attempt<2;attempt++){
      paused=true;int ticks=0;while(!evolution.goalReached&&ticks++<16000)evolution.step();finishGoalTraining();
      if(attempt==0){paused=false;tickGoalRepeat(2.1f);}
    }
    verifyCheck(evolution.stableGoalCompletions()==3&&evolution.goalDistance==5&&evolution.nextGoalDistance()==6,"third stable arrival schedules six metre target");
    String priorRun=currentRunId;EvoCore.Genome learned=evolution.champion.copy();
    JSONObject priorResult=loadJSONObject(lastSavedPath);
    verifyCheck(priorResult.getDouble("finishDistance")==5&&priorResult.getBoolean("goalReached"),"completed result keeps original target before promotion");
    paused=true;tickGoalRepeat(3);verifyCheck(evolution.goalDistance==5,"pause holds pending target promotion");
    paused=false;autoRepeat=false;tickGoalRepeat(3);verifyCheck(evolution.goalDistance==5,"repeat off holds pending target promotion");
    autoRepeat=true;tickGoalRepeat(2.1f);
    verifyCheck(trainingGoal==6&&draftFinish==6&&evolution.goalDistance==6&&evolution.elapsed==0,"automatic target promotion updates simulation and controls");
    verifyCheck(evolution.generation==4,"new target starts at fourth generation instead of resetting to first");
    verifyCheck(currentRecentStats().count==3&&currentRecentStats().successes==3,"recent success metrics survive target promotion");
    verifyClick(1170,727);verifyCheck(!recentStatsVisible,"recent metrics switch to score graph");
    verifyClick(360,727);verifyCheck(recentStatsVisible,"score graph switches back to recent metrics");
    verifyCheck(evolution.stableGoalCompletions()==0&&java.util.Arrays.equals(learned.genes,evolution.population[0].genome.genes),"new target preserves learned gait and resets stability count");
    boolean priorSaved=false;for(LabCore.Record r:labRecords)if(r.id.equals(priorRun))priorSaved=r.config.goalDistance==5&&r.timeline.size()==3;
    verifyCheck(priorSaved&&currentSourceId.equals(priorRun)&&!currentRunId.equals(priorRun),"each target retains separate linked experiment history");
    goalVerifyStage=5;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==5&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-progressive-goal.png"));
    paused=true;int steps=0;while(!evolution.goalReached&&steps++<20000)evolution.step();finishGoalTraining();
    verifyCheck(evolution.generation==4&&historyGenerationAt(0)==4,"chart and completed snapshot retain fourth generation");
    JSONObject numbered=loadJSONObject(lastSavedPath);
    verifyCheck(readSnapshots(numbered.getJSONArray("snapshots")).get(0).generation==4,"saved result retains continuous generation");
    paused=false;tickGoalRepeat(2.1f);
    verifyCheck(evolution.generation==5,"next repeat advances from fourth to fifth generation");
    trainingGoal=5;body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);
    for(BodyDesign.Connection c:body.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
    newExperiment(false);paused=true;int guard=0;while(evolution.completedGenerations==0&&guard++<4000)evolution.step();
    verifyCheck(evolution.generation==2&&evolution.lastTermination.equals("stalled"),"stalled training actually advances to next generation");
    archiveCurrent();saveResult();String earlyPath=lastSavedPath;double measured=evolution.snapshots.get(0).duration;
    verifyCheck(currentRecentStats().count==1&&currentRecentStats().successes==0,"early termination counts as an unsuccessful completed attempt");
    loadResult(new File(earlyPath));paused=true;
    verifyCheck(importedAttempts.size()==1&&importedAttempts.get(0).outcome.equals("stalled")&&episodeDuration()==measured,"early outcome and actual duration round trip through result file");
    for(int i=0;i<Math.round(measured/EvoCore.DT);i++)replay.step();
    verifyCheck(Math.abs(replay.score()-importedScore)<1e-9,"saved early ending replays measured score exactly");
    goalVerifyStage=6;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==6&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-early-stop-metrics.png"));
    trainingGoal=5;body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);newExperiment(false);openDesigner(true);
    goalVerifyStage=7;goalVerifyFrame=frameCount;
  }else if(goalVerifyStage==7&&frameCount>goalVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-goal-startup.png"));saveFrame(sketchPath("preview.png"));closeDesigner();goalVerifyDone=true;
  }
}
