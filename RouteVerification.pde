// Native renderer + actual result-file round trip; only runs with verify.flag.
boolean routeVerifyDone=false;
int routeVerifyStage=0,routeVerifyFrame=0;
double routeVerifyTime,routeVerifyScore,routeVerifyRms;
void verifyRouteGoal(){
  if(routeVerifyDone)return;
  if(routeVerifyStage==0){
    EvoCore.BodyPlan routeBody=new EvoCore.BodyPlan();routeBody.design=BodyDesign.standard(routeBody);
    trainingGoal=5;autoRepeat=false;
    startLabTraining(new LabCore.Config(routeBody,0,20261118L,true,true,false,EvoCore.ROUTE_OBJECTIVE,5),null,"","직선 · 빠른 골인");
    paused=true;int ticks=0;while(!evolution.goalReached&&ticks++<20000)evolution.step();
    verifyCheck(evolution.goalReached&&evolution.goalWinner.routeQualified(),"native route training reaches a valid five metre finish");
    routeVerifyTime=evolution.elapsed;routeVerifyScore=evolution.bestScore;routeVerifyRms=evolution.goalWinner.routeRms();
    finishGoalTraining();
    verifyCheck(new File(lastSavedPath).isFile(),"route finish creates a real result file");
    routeVerifyStage=1;routeVerifyFrame=frameCount;
  }else if(routeVerifyStage==1&&frameCount>routeVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-route-native.png"));
    loadResult(new File(lastSavedPath));paused=true;
    verifyCheck(importedResult&&objective==EvoCore.ROUTE_OBJECTIVE&&importedGoalReached,"route objective imports from actual result file");
    for(int i=0;i<Math.round(routeVerifyTime/EvoCore.DT);i++)replay.step();
    replayElapsed=routeVerifyTime;
    verifyCheck(replay.arrived&&replay.score()==routeVerifyScore&&replay.time==routeVerifyTime,"route result replays identical finish time and score");
    verifyCheck(replay.routeRms()==routeVerifyRms,"route replay preserves whole-path error");
    routeVerifyStage=2;routeVerifyFrame=frameCount;
  }else if(routeVerifyStage==2&&frameCount>routeVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-route-replay-native.png"));
    autoRepeat=true;routeVerifyDone=true;
  }
}
