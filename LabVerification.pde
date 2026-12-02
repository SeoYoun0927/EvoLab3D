// Exercises real UI callbacks, real incremental batches, and disk round trips.
boolean labVerifyDone=false;
int labVerifyStage=0,labVerifyFrame=0;
LabCore.Record labVerifySource;
void verifyLaboratory() {
  if(labVerifyStage==0) {
    verifyClick(1050,40);verifyCheck(labOpen,"laboratory header opens");
    verifyClick(400,215);verifyClick(300,330);verifyClick(604,708);
    verifyCheck(labFree&&labGoal==1&&labHeight>1.69,"laboratory draft controls");
    verifyCheck(!freeGait&&objective==0,"draft preserves running experiment");
    verifyClick(850,320);verifyCheck(!labOpen&&freeGait&&objective==1,"start free stability experiment");
    paused=true;while(evolution.completedGenerations<2)evolution.step();archiveCurrent();
    saveResult();loadResult(new File(lastSavedPath));paused=true;
    verifyCheck(freeGait&&objective==1&&importedSnapshots.size()==2,"v4 free goal timeline round trip");
    openLab();labVerifySource=selectedLabRecord();
    LabCore.Record copy=readRecord(recordJSON(labVerifySource));
    verifyCheck(copy.result.score==labVerifySource.result.score&&copy.timeline.size()==2&&copy.config.free,"notebook record round trip");
    labPage=0;labVerifyStage=1;labVerifyFrame=frameCount;
  } else if(labVerifyStage==1&&frameCount>labVerifyFrame+5) {
    saveFrame(sketchPath("tools/qa-lab-design.png"));
    verifyClick(870,241);verifyClick(900,544);
    verifyCheck(labBusy()&&labBatch.tasks.size()==6&&labBatch.tasks.get(0).generations==5,"comparison button uses selected budget");
    verifyClick(1170,570);verifyCheck(labBatch.cancelled,"comparison cancel button");
    verifyClick(250,449);verifyCheck(labBusy()&&labBatch.tasks.get(0).generations==0,"transfer test starts without training");
    labVerifyStage=2;
  } else if(labVerifyStage==2) {
    for(int i=0;i<10&&labBusy();i++)tickLab();
    if(!labBusy()) {
      verifyCheck(labBatch.completed.size()==6,"six transfer results recorded");
      for(LabCore.Record r:labBatch.completed)verifyCheck(java.util.Arrays.equals(r.champion.genes,labVerifySource.champion.genes),"transfer genome unchanged");
      labVerifyStage=3;labVerifyFrame=frameCount;
    }
  } else if(labVerifyStage==3&&frameCount>labVerifyFrame+5) {
    saveFrame(sketchPath("tools/qa-lab-tests.png"));
    verifyClick(1050,422);verifyCheck(labBusy()&&labBatch.tasks.get(1).ancestor!=null&&labBatch.tasks.get(0).ancestor==null,"adapt versus fresh UI initialization");
    verifyClick(1170,570);verifyCheck(labBatch.cancelled,"adaptation cancel");
    verifyClick(100,108);verifyClick(900,544);verifyCheck(labBusy(),"strategy comparison restarted");
    labVerifyStage=4;
  } else if(labVerifyStage==4) {
    for(int i=0;i<20&&labBusy();i++)tickLab();
    if(!labBusy()) {
      verifyCheck(labBatch.completed.size()==6,"incremental strategy batch finishes");
      compareA=labBatch.completed.get(0);compareB=labBatch.completed.get(1);
      verifyCheck(!compareA.config.free&&compareB.config.free&&compareA.config.seed==compareB.config.seed,"paired strategy settings");
      labSelected=labRecords.indexOf(compareB);labListOffset=max(0,labRecords.size()-7);labPage=2;
      verifyClick(520,696);verifyCheck(labTimeline>0&&labTimeline<5,"timeline slider");
      verifyClick(1180,107);verifyCheck(new File(labLastExport).isFile()&&loadStrings(labLastExport).length==labRecords.size()+1,"CSV contains all measured records");
      int records=labRecords.size();persistLab();loadLab();verifyCheck(labLoaded&&labRecords.size()==records,"notebook disk reload");
      labVerifyStage=5;labVerifyFrame=frameCount;
    }
  } else if(labVerifyStage==5&&frameCount>labVerifyFrame+5) {
    saveFrame(sketchPath("tools/qa-lab-records.png"));
    verifyClick(1110,680);verifyCheck(!labOpen&&timelineOverride!=null&&mode==1,"generation replay UI");
    EvoCore.Snapshot s=timelineOverride;
    for(int i=0;i<1680;i++)replay.step();
    verifyCheck(Math.abs(replay.score()-s.score)<1e-9,"generation replay measured score");
    openLab();labPage=2;verifyClick(420,753);paused=true;
    verifyCheck(mode==4&&!labOpen&&replay.freeGait!=reference.freeGait,"A B side by side configured controllers");
    for(int i=0;i<360;i++){replay.step();reference.step();replayElapsed+=EvoCore.DT;}
    labVerifyStage=6;labVerifyFrame=frameCount;
  } else if(labVerifyStage==6&&frameCount>labVerifyFrame+5) {
    saveFrame(sketchPath("tools/qa-lab-comparison.png"));
    openLab();labPage=0;surface.setSize(1024,720);labVerifyStage=7;labVerifyFrame=frameCount;
  } else if(labVerifyStage==7&&frameCount>labVerifyFrame+8) {
    updateUILayout();verifyClick(100,217);verifyCheck(!labFree,"scaled lab controls");
    saveFrame(sketchPath("tools/qa-lab-compact.png"));surface.setSize(1280,840);
    labVerifyDone=true;
  }
}
