int bodyVerifyStage=0,bodyVerifyFrame=0;
boolean bodyVerifyDone=false;
byte[] bodyVerifyPreviousDraft;
EvoCore.BodyPlan bodyVerifyOriginal,bodyVerifyDesigned;
void verifyBodyDesigner() throws Exception {
  if(bodyVerifyDone)return;
  if(bodyVerifyStage==0){
    java.nio.file.Path draft=java.nio.file.Paths.get(sketchPath("results/body-design.json"));
    if(java.nio.file.Files.exists(draft))bodyVerifyPreviousDraft=java.nio.file.Files.readAllBytes(draft);
    verifyClick(1010,46);verifyCheck(designOpen,"lab opens body designer");
    bodyVerifyOriginal=body.copy();
    verifyCheck(designBody.design.jointLimits,"designer retains passive support");
    verifyClick(1000,627);verifyCheck(!designBody.design.jointLimits,"joint limit toggle off");
    verifyClick(850,45);verifyCheck(designBody.design.jointLimits,"joint limit undo");
    JSONObject oldDesign=bodyDesignJSON(designBody.design);oldDesign.setString("format","body-design-v1");
    verifyCheck(!readBodyDesign(oldDesign,designBody).jointLimits,"legacy body physics preserved");
    oldDesign.setString("format","body-design-v2");verifyCheck(readBodyDesign(oldDesign,designBody).mechanicsVersion==1,"previous four-muscle mechanics preserved");
    verifyCheck(readBodyDesign(bodyDesignJSON(designBody.design),designBody).mechanicsVersion==3,"new walking mechanics survive serialization");
    JSONObject previousWalking=bodyDesignJSON(designBody.design);previousWalking.setInt("mechanicsVersion",2);
    verifyCheck(readBodyDesign(previousWalking,designBody).mechanicsVersion==2,"previous walking body version is preserved");
    verifyClick(890,212);double x=designBody.design.joints[4].x;
    verifyClick(1100,369);verifyCheck(designBody.design.joints[4].x!=x&&designBody.design.joints[4].x==designBody.design.joints[5].x,"joint slider and symmetry");
    verifyCheck(BodyDesign.same(body.design,bodyVerifyOriginal.design),"designer edits preserve active experiment");
    verifyClick(850,45);verifyCheck(designBody.design.joints[4].x==x,"designer undo");
    verifyClick(1000,585);verifyClick(990,212);verifyClick(100,181);
    PVector point=designPoint(5);double originalRight=designBody.design.joints[5].x;
    mouseX=round(uiOffsetX+point.x*uiScale);mouseY=round(uiOffsetY+point.y*uiScale);mousePressed();
    pmouseX=mouseX;pmouseY=mouseY;mouseX+=round(12*uiScale);mouseDragged();mouseReleased();
    verifyCheck(designJoint==5&&designBody.design.joints[5].x!=originalRight&&designBody.design.joints[4].x==x,"overlapping projection drags selected joint independently");
    verifyClick(850,45);verifyClick(1000,585);verifyClick(350,181);verifyClick(890,212);
    verifyClick(1100,369);
    bodyVerifyStage=1;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==1&&frameCount>bodyVerifyFrame+6){
    saveFrame(sketchPath("tools/qa-body-joints.png"));
    verifyClick(290,116); // bones
    verifyClick(900,169);verifyClick(890,224); // start 0
    verifyClick(1100,169);verifyClick(890,267); // end 4
    verifyCheck(selectedDesignConnection()!=null&&!selectedDesignConnection().muscle,"bone endpoint selection");
    verifyClick(1120,365);verifyCheck(!designProblem().isEmpty(),"missing required bone explained");
    verifyClick(1020,775);verifyCheck(designOpen&&BodyDesign.same(body.design,bodyVerifyOriginal.design),"invalid design cannot start learning");
    verifyClick(850,45);verifyCheck(designProblem().isEmpty(),"undo restores valid structure");
    verifyClick(900,169);verifyClick(890,267);verifyClick(1100,169);verifyClick(990,267);
    int count=designBody.design.connections.size();verifyClick(925,365);
    verifyCheck(designBody.design.connections.size()==count+1&&!selectedDesignConnection().muscle,"new bone connection");
    verifyClick(850,45);verifyClick(490,116); // muscles
    verifyClick(100,702);verifyCheck(selectedDesignConnection()!=null&&selectedDesignConnection().muscle,"muscle list selection");
    verifyClick(1100,475);verifyClick(1100,615);
    verifyCheck(selectedDesignConnection().contraction<.35&&selectedDesignConnection().strength<1,"muscle parameters editable");
    verifyClick(900,169);verifyClick(890,267);verifyClick(1100,169);verifyClick(990,310);
    count=designBody.design.connections.size();verifyClick(925,365);
    verifyCheck(designBody.design.connections.size()==count+1&&selectedDesignConnection().muscle,"new muscle connection");
    verifyClick(1100,615);bodyVerifyDesigned=designBody.copy();
    verifyClick(1070,45);verifyCheck(new File(sketchPath("results/body-design.json")).isFile(),"body draft saved");
    designBody=new EvoCore.BodyPlan();designBody.design=BodyDesign.standard(designBody);loadBodyDraft();
    verifyCheck(BodyDesign.same(designBody.design,bodyVerifyDesigned.design),"body draft disk round trip");
    bodyVerifyStage=2;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==2&&frameCount>bodyVerifyFrame+6){
    saveFrame(sketchPath("tools/qa-body-muscles.png"));
    verifyClick(690,116);verifyClick(930,176);
    verifyCheck(designTest!=null&&!designTest.musclesEnabled,"passive gravity test starts");
    for(int i=0;i<480;i++){designTest.step();designTestTicks++;}
    verifyCheck(!designTest.failed&&designTest.energy==0,"passive test contains no actuator work");
    bodyVerifyStage=3;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==3&&frameCount>bodyVerifyFrame+6){
    saveFrame(sketchPath("tools/qa-body-standing.png"));
    verifyClick(1130,176);verifyCheck(designTest.musclesEnabled&&designTestTicks==0,"walking test resets pose");
    for(int i=0;i<600;i++){designTest.step();designTestTicks++;}
    verifyCheck(!designTest.failed&&designTest.energy>0,"walking test drives designed muscles");
    bodyVerifyStage=4;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==4&&frameCount>bodyVerifyFrame+6){
    saveFrame(sketchPath("tools/qa-body-walking.png"));
    verifyClick(1040,775);paused=true;
    verifyCheck(!designOpen&&!labOpen&&mode==0&&BodyDesign.same(body.design,bodyVerifyDesigned.design),"start commits designed body to population");
    verifyCheck(evolution.population[0].links.length==body.design.connections.size(),"simulation uses edited links");
    while(evolution.completedGenerations<2)evolution.step();archiveCurrent();
    saveResult();loadResult(new File(lastSavedPath));paused=true;
    verifyCheck(BodyDesign.same(body.design,bodyVerifyDesigned.design)&&importedSnapshots.size()==2,"v5 body and timeline round trip");
    for(int i=0;i<1680;i++)replay.step();verifyCheck(Math.abs(replay.score()-importedScore)<1e-9,"designed saved champion exact replay");
    JSONObject invalid=loadJSONObject(lastSavedPath);JSONObject bad=invalid.getJSONObject("bodyDesign");bad.getJSONArray("connections").getJSONObject(0).setInt("a",99);
    String path=sketchPath("tools/invalid-body-result.json");saveJSONObject(invalid,path);EvoCore.BodyPlan before=body;loadResult(new File(path));
    verifyCheck(body==before,"invalid body import is atomic");
    openLab();LabCore.Record source=selectedLabRecord();
    LabCore.Record restored=readRecord(recordJSON(source));verifyCheck(BodyDesign.same(restored.config.body.design,bodyVerifyDesigned.design),"notebook preserves body design");
    verifyCheck(BodyDesign.same(draftLabConfig().body.design,body.design),"lab drafts retain edited body");
    LabCore.Config plain=new LabCore.Config(new EvoCore.BodyPlan(body.length,body.width,body.height),terrain.mode,runSeed,balanceEnabled,true,freeGait,objective);
    LabCore.Record other=new LabCore.Record("other","other","test","","","",plain,source.champion,source.baseline,source.result,source.timeline,source.best,source.mean,source.generations);
    verifyCheck(!comparable(source,other),"A B rejects different morphology despite same dimensions");
    verifyClick(1010,46);designPage=0;surface.setSize(1024,720);bodyVerifyStage=5;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==5&&frameCount>bodyVerifyFrame+10){
    updateUILayout();verifyClick(890,212);double old=designBody.design.joints[4].x;verifyClick(1090,369);
    verifyCheck(old!=designBody.design.joints[4].x,"scaled designer slider hit testing");
    bodyVerifyStage=6;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==6&&frameCount>bodyVerifyFrame+6){
    saveFrame(sketchPath("tools/qa-body-compact.png"));
    java.nio.file.Path draft=java.nio.file.Paths.get(sketchPath("results/body-design.json"));
    if(bodyVerifyPreviousDraft!=null)java.nio.file.Files.write(draft,bodyVerifyPreviousDraft);else java.nio.file.Files.deleteIfExists(draft);
    surface.setSize(1280,840);designOpen=false;labOpen=false;body=new EvoCore.BodyPlan();terrain=new EvoCore.Terrain(0);freeGait=false;objective=0;balanceEnabled=true;newExperiment(false);openDesigner(true);
    bodyVerifyStage=7;bodyVerifyFrame=frameCount;
  }else if(bodyVerifyStage==7&&frameCount>bodyVerifyFrame+8){
    saveFrame(sketchPath("tools/qa-body-final.png"));saveFrame(sketchPath("preview.png"));bodyVerifyDone=true;
  }
}
