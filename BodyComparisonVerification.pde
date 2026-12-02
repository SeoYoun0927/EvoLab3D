boolean bodyComparisonVerifyDone=false;
int bodyComparisonVerifyStage=0,bodyComparisonVerifyFrame=0;
void verifyBodyComparison(){
  if(bodyComparisonVerifyDone)return;
  if(bodyComparisonVerifyStage==0){
    paused=true;openDesigner(false);
    for(BodyDesign.Connection c:designBody.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
    EvoCore.BodyPlan original=body.copy();verifyClick(900,775);
    verifyCheck(!designOpen&&labOpen&&labPage==3,"designer sends edited body to comparison page");
    verifyCheck(BodyDesign.same(original.design,body.design)&&!BodyDesign.same(bodyCompareA.design,bodyCompareB.design),"body comparison draft preserves current simulation and contains distinct bodies");
    verifyClick(170,526);verifyClick(1050,528);
    verifyCheck(labBusy()&&labBatch.tasks.size()==6&&labBatch.tasks.get(0).generations==5,"body comparison starts three paired seeds with selected budget");
    verifyCheck(labBatch.tasks.get(0).config.goalDistance==0&&labBatch.tasks.get(0).evaluationConfig.goalDistance==5,"training budget and final goal trial remain separate");
    bodyComparisonVerifyStage=1;bodyComparisonVerifyFrame=frameCount;
  }else if(bodyComparisonVerifyStage==1){
    for(int i=0;i<10&&labBusy();i++)tickLab();
    if(!labBusy()){
      verifyCheck(labBatch.completed.size()==6,"all six body comparison records complete");
      LabCore.BodySummary a=new LabCore.BodySummary(labRecords,bodyComparisonBatch,"body-a"),b=new LabCore.BodySummary(labRecords,bodyComparisonBatch,"body-b");
      verifyCheck(a.count==3&&b.count==3&&b.successes==0&&a.speed>b.speed,"summary uses measured successes and speeds of both designs");
      LabCore.Record first=labBatch.completed.get(0),copy=readRecord(recordJSON(first));
      verifyCheck(copy.config.goalDistance==0&&copy.evaluationConfig.goalDistance==5&&copy.result.outcome.equals(first.result.outcome),"notebook preserves separate training and final evaluation settings");
      showLabRecord(copy,0);paused=true;
      verifyCheck(replay.goalDistance()==0&&episodeDuration()==14,"training generation replay uses timed training conditions");
      showLabRecord(copy,-1);paused=true;
      verifyCheck(replay.goalDistance()==5&&episodeDuration()==copy.result.duration,"final replay uses goal trial and measured duration");
      saveResult();String path=lastSavedPath;loadResult(new File(path));paused=true;
      verifyCheck(replay.goalDistance()==5&&episodeDuration()==copy.result.duration,"body final trial exports and imports its actual evaluation duration");
      for(int i=0;i<Math.round(copy.result.duration/EvoCore.DT);i++)replay.step();
      verifyCheck(Math.abs(replay.score()-copy.result.score)<1e-9,"imported final body trial reproduces recorded score");
      openLab();labPage=3;bodyComparisonVerifyStage=2;bodyComparisonVerifyFrame=frameCount;
    }
  }else if(bodyComparisonVerifyStage==2&&frameCount>bodyComparisonVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-body-comparison-summary.png"));
    verifyClick(280,760);verifyCheck(bodyComparisonSeed==2,"body comparison seed selector");
    verifyClick(450,760);paused=true;
    verifyCheck(mode==4&&!labOpen&&LabCore.bodyComparable(compareA,compareB),"matched distinct bodies replay side by side");
    verifyCheck(!BodyDesign.same(replay.plan.design,reference.plan.design)&&replay.goalDistance()==5&&reference.goalDistance()==5,"each replay retains its own morphology and shared finish distance");
    int ticks=(int)Math.round(episodeDuration()/EvoCore.DT);
    for(int i=0;i<ticks;i++){replay.step();reference.step();}
    replayElapsed=episodeDuration();world.resetCamera();
    verifyCheck(Math.abs(replay.score()-compareA.result.score)<1e-9&&Math.abs(reference.score()-compareB.result.score)<1e-9,"side by side replay reproduces both measured final trials");
    bodyComparisonVerifyStage=3;bodyComparisonVerifyFrame=frameCount;
  }else if(bodyComparisonVerifyStage==3&&frameCount>bodyComparisonVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-body-comparison-replay.png"));
    openLab();labPage=3;verifyClick(1100,760);
    verifyCheck(bodyDetails&&bodyTraceA!=null&&bodyTraceB!=null,"body result detail opens diagnostic traces");
    bodyComparisonVerifyStage=4;bodyComparisonVerifyFrame=frameCount;
  }else if(bodyComparisonVerifyStage==4){
    if(bodyTraceA.done&&bodyTraceB.done){
      verifyCheck(bodyTraceA.matches&&bodyTraceB.matches,"diagnostic reconstruction matches saved final trials");
      verifyClick(660,775);mouseReleased();
      verifyCheck(Math.abs(bodyDiagnosticTime-bodyDiagnosticDuration()*.5)<.01,"diagnostic cursor shares same physical time across bodies");
      bodyComparisonVerifyStage=5;bodyComparisonVerifyFrame=frameCount;
    }
  }else if(bodyComparisonVerifyStage==5&&frameCount>bodyComparisonVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-body-diagnostics-native.png"));
    saveFrame(sketchPath("tools/qa-course-pixels-native.png"));
    PImage measuredRaster=bodyContactRasterA.imageFor(bodyTraceA,bodyDiagnosticDuration(),TEAL);
    verifyCheck(measuredRaster.width==504&&measuredRaster.height==66,"contact timeline uses measured raster image");
    verifyCheck(measuredRaster==bodyContactRasterA.imageFor(bodyTraceA,bodyDiagnosticDuration(),TEAL),"contact image is cached between cursor redraws");
    double expected=bodyDiagnosticTime;verifyClick(450,488);
    verifyCheck(!labOpen&&mode==4&&paused&&Math.abs(replayElapsed-expected)<EvoCore.DT,"diagnostic cursor opens paused side by side replay at selected time");
    EvoCore.Creature expectedA=compareA.evaluationConfig.creature(compareA.champion);
    for(int i=0;i<Math.round(expected/EvoCore.DT);i++)expectedA.step();
    verifyCheck(replay.center().distance(expectedA.center())<1e-9,"selected-time replay matches deterministic reference");
    openLab();labPage=3;bodyDetails=true;bodyComparisonVerifyDone=true;
  }
}
