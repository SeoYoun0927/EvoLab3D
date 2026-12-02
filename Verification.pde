// Optional integration checks. Inactive unless tools/verify.flag exists at launch.
// Run in the actual Processing renderer, capture real frames, and check UI callbacks
// plus result persistence. Normal users never enter this mode.
ArrayList<String> verificationChecks=new ArrayList<String>();
boolean verificationFailed=false;

void verifyBeforeFrame() {
  if(verificationFailed) return;
  try {
    if(frameCount==2){
      int originalColor=color(100,150,200);
      verifyCheck(muscleActivationColor(-1)!=muscleActivationColor(1),"HSB colors distinguish extension and contraction");
      verifyCheck(originalColor==color(100,150,200),"HSB color helper restores RGB style");
      verifyCheck(groundMaterialColor(2,1)==groundMaterialColor(2,1),"noise ground material remains stable at fixed world coordinates");
      verifyCheck(trainingGoal==5&&evolution.goalDistance==5,"default learning target is five metres");
      verifyCheck(objective==EvoCore.ROUTE_OBJECTIVE&&labGoal==EvoCore.ROUTE_OBJECTIVE,"default objective follows the invisible route quickly");
      objective=0; // Keep historical controller regressions on their saved objective.
      trainingGoal=0; // Existing timed comparison regressions run separately from goal trials.
      verifyCheck(designOpen&&evolution.elapsed==0,"startup enters body design before simulation");
      {
        int muscles=0;for(BodyDesign.Connection c:designBody.design.connections)if(c.muscle)muscles++;
        verifyCheck(muscles==4,"startup default has exactly 4 basic muscles");
        verifyCheck(designBody.design.jointLimits,"startup enables passive joint limits");
        EvoCore.Creature standing=new EvoCore.Creature(EvoCore.Genome.starter(),designBody,new EvoCore.Terrain(0),true,true);
        for(int t=0;t<3600;t++)standing.step();
        verifyCheck(!standing.failed&&standing.fallenSeconds==0,"startup four-muscle body survives 30 second trial");
        verifyCheck(standing.distance>4,"startup four-muscle body actually walks forward for 30 seconds");
        verifyCheck(standing.hingeLimits.size()==4,"startup has four passive knee hinges");
      }
    }
    if(frameCount==3)saveFrame(sketchPath("tools/qa-body-startup.png"));
    if(frameCount==4){
      verifyClick(1200,45);verifyCheck(designOpen,"removed startup shortcut does not discard design");
      verifyClick(1040,775);verifyCheck(!designOpen,"single startup action starts the displayed body");int muscles=0;for(EvoCore.Link link:evolution.population[0].links)if(link.muscle)muscles++;
      verifyCheck(muscles==4,"default start simulates exactly 4 active muscles");
    }
    if(frameCount>=320){if(bodyComparisonVerifyDone)verifyRouteGoal();else if(goalVerifyDone)verifyBodyComparison();else if(bodyVerifyDone)verifyGoalTraining();else if(labVerifyDone)verifyBodyDesigner();else verifyLaboratory();}
    if(frameCount==5) {
      paused=true;
      while(evolution.completedGenerations<12) evolution.step();
      verifyCheck(evolution.bestHistory.get(11)>evolution.bestHistory.get(0),"actual fitness improvement");
      for(int i=0;i<240;i++) evolution.step();
    }
    if(frameCount==25) {
      changeMode(2);
      for(int i=0;i<720;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      verifyCheck(mode==2&&reference!=null,"comparison mode");
      verifyCheck(replay.center().distance(reference.center())>0.05,"distinct real controllers");
      world.resetCamera();
    }
    if(frameCount==50) {
      float previousYaw=world.yaw;
      mouseX=700;mouseY=360;mousePressed();
      pmouseX=700;pmouseY=360;mouseX=770;mouseY=390;mouseDragged();mouseReleased();
      verifyCheck(world.yaw!=previousYaw,"viewport drag callback");
      world.zoomBy(-1);
      verifyCheck(world.zoom>1,"camera zoom");
    }
    if(frameCount==70) {
      double[] expected=currentChampion().genes.clone();
      int historySize=evolution.bestHistory.size();
      boolean savedBalance=balanceEnabled;
      boolean savedNatural=naturalGait;
      saveResult();
      verifyCheck(new File(lastSavedPath).isFile(),"result file written");
      loadResult(new File(lastSavedPath));paused=true;
      verifyCheck(importedResult&&mode==2,"result load enters replay");
      verifyCheck(balanceEnabled==savedBalance&&replay.balanceEnabled==savedBalance,"balance setting round trip");
      verifyCheck(naturalGait==savedNatural&&replay.naturalGait==savedNatural,"gait version round trip");
      verifyCheck(importedBest.size()==historySize,"history round trip");
      for(int i=0;i<expected.length;i++)
        verifyCheck(Math.abs(importedChampion.genes[i]-expected[i])<1e-12,"gene round trip "+i);
      JSONObject invalid=loadJSONObject(lastSavedPath);
      invalid.setString("seed","invalid-seed");
      String invalidPath=sketchPath("tools/invalid-result.json");
      saveJSONObject(invalid,invalidPath);
      EvoCore.BodyPlan beforeBody=body;
      EvoCore.Genome beforeChampion=importedChampion;
      loadResult(new File(invalidPath));
      verifyCheck(body==beforeBody&&importedChampion==beforeChampion,"malformed import is atomic");
      verifyClick(220,236);
      verifyCheck(draftBalance!=balanceEnabled,"balance toggle is staged");
      verifyClick(145,193);
      verifyCheck(draftTerrain==1&&terrain.mode==0&&importedResult,"terrain edit preserves result until apply");
      double originalLength=body.length;verifyClick(205,385);
      verifyCheck(body.length==originalLength,"removed body slider has no hidden click action");
      verifyClick(212,360);
      verifyCheck(!settingsDirty()&&importedResult&&draftBalance==balanceEnabled,"cancel restores settings without losing result");
      verifyClick(145,193);verifyClick(100,360);
      verifyCheck(terrain.mode==1&&!importedResult&&evolution.completedGenerations==0,"apply commits terrain and resets once");
      verifyCheck(body.length==originalLength&&!settingsDirty(),"environment apply preserves body dimensions");
      EvoCore.Evolution kept=evolution;verifyClick(1080,575);verifyCheck(evolution==kept,"removed restart button does not reset training");
      verifyClick(544,575);verifyCheck(speedIndex==1,"speed button");speedIndex=0;
      boolean previousMuscles=showMuscles;
      verifyClick(220,661);verifyCheck(showMuscles!=previousMuscles,"display toggle");showMuscles=previousMuscles;
      boolean wasPaused=paused;
      verifyClick(354,575);verifyCheck(paused!=wasPaused,"pause button");paused=true;
      verifyClick(1200,40);verifyCheck(helpOpen,"help opens");
      verifyClick(354,575);verifyCheck(paused,"help blocks background clicks");
      key=' ';keyPressed();verifyCheck(paused,"help blocks background shortcuts");
      verifyClick(872,224);verifyCheck(!helpOpen,"help closes");
      for(int i=0;i<150;i++) evolution.step();
      paused=true;
    }
    if(frameCount==95) {
      terrain=new EvoCore.Terrain(2);body=new EvoCore.BodyPlan();newExperiment(false);
      while(evolution.completedGenerations<12) evolution.step();
      changeMode(2);
      for(int i=0;i<510;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      paused=true;world.resetCamera();
      verifyCheck(!replay.failed&&!reference.failed,"rolling-terrain comparison stable");
    }
    if(frameCount==135) {
      verifyCheck(!balanceEnabled&&!replay.balanceEnabled,"legacy result retains original open-loop replay");
      verifyClick(760,116);
      verifyCheck(mode==3&&replay.balanceEnabled&&!reference.balanceEnabled,"balance comparison ON versus OFF");
      for(int i=0;i<EvoCore.GENE_COUNT;i++) verifyCheck(replay.genome.genes[i]==reference.genome.genes[i],"comparison same genome "+i);
      for(int i=0;i<240;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      verifyClick(912,116);
      for(int i=0;i<120;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      verifyCheck(!replay.failed&&!reference.failed,"same impulse comparison stable");
      verifyCheck(replay.balanceActivity>0&&reference.balanceActivity==0,"sensor feedback active only on enabled body");
    }
    if(frameCount==160) {helpOpen=true;}
    if(frameCount==170) {helpOpen=false;surface.setSize(1024,720);}
    if(frameCount==190) {
      updateUILayout();
      verifyCheck(width==1024&&height==720,"compact window resize");
      boolean before=showContacts;
      verifyClick(220,699);verifyCheck(showContacts!=before,"scaled pointer hit testing");showContacts=before;
      verifyClick(145,193);verifyCheck(draftTerrain==1,"scaled environment hit testing");verifyClick(212,360);
      float previousYaw=world.yaw;
      mouseX=round(uiOffsetX+700*uiScale);mouseY=round(uiOffsetY+360*uiScale);mousePressed();
      pmouseX=mouseX;pmouseY=mouseY;mouseX+=round(40*uiScale);mouseDragged();mouseReleased();
      verifyCheck(world.yaw!=previousYaw,"scaled camera dragging");world.resetCamera();
    }
    if(frameCount==205) surface.setSize(1440,900);
    if(frameCount==220) {
      updateUILayout();verifyCheck(width==1440&&height==900,"wide window resize");
      verifyClick(460,116);verifyCheck(mode==1,"scaled mode button");changeMode(2);
    }
    if(frameCount==235) {
      surface.setSize(1280,840);
      loadResult(new File(dataPath("example_result.json")));paused=true;
      verifyCheck(naturalGait&&balanceEnabled&&replay.naturalGait,"new four-beat example loaded");
      verifyCheck(replay.hingeLimits.size()==4,"bundled example uses corrected knee hinges");
      changeMode(1);
      for(int i=0;i<240;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
    }
    if(frameCount>=250&&frameCount<=300&&(frameCount-250)%10==0) {
      for(int i=0;i<50;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      verifyCheck(!replay.failed,"four-beat render sequence "+frameCount);
    }
    if(frameCount==125) {
      loadResult(new File(dataPath("legacy_result.json")));paused=true;
      for(int i=0;i<240;i++) {replay.step();reference.step();replayElapsed+=EvoCore.DT;}
      world.resetCamera();
      verifyCheck(importedResult&&importedBest.size()==12,"bundled measured example load");
    }
  } catch(Exception e) {
    verificationFailed=true;paused=true;
    JSONObject report=new JSONObject();report.setBoolean("passed",false);report.setString("error",e.toString());
    saveJSONObject(report,sketchPath("tools/verification-report.json"));
    println("EVO_QA_FAILED "+e);
  }
}

void verifyAfterFrame() {
  if(verificationFailed) return;
  if(frameCount==20) saveFrame(sketchPath("tools/qa-training.png"));
  if(frameCount==45){saveFrame(sketchPath("tools/qa-comparison.png"));saveFrame(sketchPath("tools/qa-course-functions-native.png"));}
  if(frameCount==65) saveFrame(sketchPath("tools/qa-camera.png"));
  if(frameCount==90) saveFrame(sketchPath("tools/qa-ramp.png"));
  if(frameCount==120) saveFrame(sketchPath("tools/qa-rolling.png"));
  if(frameCount==150) saveFrame(sketchPath("tools/qa-balance.png"));
  if(frameCount==165) saveFrame(sketchPath("tools/qa-help.png"));
  if(frameCount==200) saveFrame(sketchPath("tools/qa-compact.png"));
  if(frameCount==230) saveFrame(sketchPath("tools/qa-wide.png"));
  if(frameCount>=250&&frameCount<=300&&(frameCount-250)%10==0)
    saveFrame(sketchPath("tools/qa-walk-"+((frameCount-250)/10+1)+".png"));
  if(frameCount==310) {
    saveFrame(sketchPath("preview.png"));
  }
  if(labVerifyDone&&bodyVerifyDone&&goalVerifyDone&&bodyComparisonVerifyDone&&routeVerifyDone) {
    JSONObject report=new JSONObject();report.setBoolean("passed",true);
    JSONArray checks=new JSONArray();
    for(String check:verificationChecks) checks.append(check);
    report.setJSONArray("checks",checks);
    report.setInt("checkCount",verificationChecks.size());
    saveJSONObject(report,sketchPath("tools/verification-report.json"));
    println("EVO_QA_OK checks="+verificationChecks.size());
    verifyRequested=false;captureRequested=false;paused=false;toastUntil=0;
  }
}

void verifyCheck(boolean condition,String name) {
  if(!condition) throw new RuntimeException(name);
  verificationChecks.add(name);
}

void verifyClick(float x,float y) {
  mouseX=round(uiOffsetX+x*uiScale);mouseY=round(uiOffsetY+y*uiScale);
  mousePressed();mouseReleased();
}
