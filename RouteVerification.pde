// Native renderer + actual result-file round trip; only runs with verify.flag.
boolean routeVerifyDone=false;
int routeVerifyStage=0,routeVerifyFrame=0;
double routeVerifyTime,routeVerifyScore,routeVerifyRms;
ComparisonLayout routeVerifyLayout;
double routeVerifyPhysicalZ,routeVerifyDisplayZ;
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
    restartReplay();
    for(int i=0;i<1485;i++){replay.step();reference.step();} // 12.375s, before the recorded jump.
    replayElapsed=1485*EvoCore.DT;world.prepareComparison(replay,reference,episodeDuration());world.resetCamera();
    routeVerifyLayout=world.comparisonLayout;
    routeVerifyStage=3;routeVerifyFrame=frameCount;
  }else if(routeVerifyStage==3&&frameCount>routeVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-comparison-fixed-before.png"));
    routeVerifyPhysicalZ=reference.center().z;routeVerifyDisplayZ=routeVerifyPhysicalZ+world.comparisonLane;
    for(int i=0;i<6;i++){replay.step();reference.step();}
    replayElapsed+=6*EvoCore.DT;world.prepareComparison(replay,reference,episodeDuration());
    verifyCheck(world.comparisonLayout==routeVerifyLayout,"comparison layout remains cached across the recorded jump");
    verifyCheck(world.comparisonLane==routeVerifyLayout.offset,"comparison lane stays fixed as feet cross mesh boundaries");
    verifyCheck(Math.abs((reference.center().z+world.comparisonLane-routeVerifyDisplayZ)-(reference.center().z-routeVerifyPhysicalZ))<1e-9,"rendered reference displacement equals physical displacement");
    routeVerifyStage=4;routeVerifyFrame=frameCount;
  }else if(routeVerifyStage==4&&frameCount>routeVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-comparison-fixed-after.png"));
    restartReplay();world.prepareComparison(replay,reference,episodeDuration());
    verifyCheck(world.comparisonLayout==routeVerifyLayout,"repeated replay reuses fixed comparison placement");
    autoRepeat=true;routeVerifyDone=true;
  }
}
