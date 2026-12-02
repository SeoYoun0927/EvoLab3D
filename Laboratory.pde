// Persistent experiment notebook and incremental comparison jobs.
boolean labOpen=false;
int labPage=0, labSelected=-1, labListOffset=0, labTimeline=0, labDrag=-1;
boolean labFree=false, labBalance=true;
int labGoal=EvoCore.ROUTE_OBJECTIVE, labTerrain=0, labTargetTerrain=1, labGenerations=12;
float labLength=1.8, labWidth=1.05, labHeight=1.15;
long labSeed=20261118L;
String labStatus="조건을 정하고 비교할 질문을 선택하세요.", labLastExport="";
ArrayList<LabCore.Record> labRecords=new ArrayList<LabCore.Record>();
LabCore.Batch labBatch=null;
int labCollected=0;
String currentRunId="",currentRunLabel="수동 실험",currentSourceId="",importRecordId="";
long currentRunSeed=20261118L;
int archivedGeneration=-1;
boolean labLoaded=false;
LabCore.Record compareA=null,compareB=null;
EvoCore.Snapshot timelineOverride=null;
ArrayList<EvoCore.Snapshot> importedSnapshots=new ArrayList<EvoCore.Snapshot>();
ArrayList<EvoCore.Snapshot> importedAttempts=new ArrayList<EvoCore.Snapshot>();
String[] terrainNames={"평지","경사","언덕"};
String[] goalNames={"멀리 걷기","안정성","동작 효율","직선 · 빠른 골인"};

String labId() {return "run-"+System.currentTimeMillis()+"-"+System.nanoTime();}
LabCore.Config activeLabConfig() {
  return new LabCore.Config(body,terrain.mode,runSeed,balanceEnabled,naturalGait,freeGait,objective,activeFinishDistance());
}
LabCore.Config draftLabConfig() {
  EvoCore.BodyPlan p=body.copy();p.length=labLength;p.width=labWidth;p.height=labHeight;
  return new LabCore.Config(p,labTerrain,labSeed,labBalance,true,labFree,labGoal);
}
void putLabRecord(LabCore.Record record) {
  for(int i=0;i<labRecords.size();i++) if(labRecords.get(i).id.equals(record.id)) {labRecords.set(i,record);return;}
  labRecords.add(record);
}
void archiveCurrent() {
  if(!labLoaded||importedResult||evolution==null||evolution.completedGenerations<1||archivedGeneration==evolution.completedGenerations) return;
  LabCore.Config config=new LabCore.Config(evolution.plan,evolution.terrain.mode,currentRunSeed,
    evolution.balanceEnabled,evolution.naturalGait,evolution.freeGait,evolution.objective,evolution.goalDistance);
  putLabRecord(LabCore.capture(currentRunId,currentRunLabel,currentSourceId,config,evolution));
  archivedGeneration=evolution.completedGenerations;persistLab();
}
LabCore.Record selectedLabRecord() {
  return labSelected>=0&&labSelected<labRecords.size()?labRecords.get(labSelected):null;
}
void openLab() {
  archiveCurrent();
  String source=currentRunId;
  if(importedResult) {
    if(importRecordId.length()==0) {
      importRecordId=labId();
      LabCore.Config config=activeLabConfig();
      putLabRecord(new LabCore.Record(importRecordId,"불러온 결과",importedGoalReached?"goal":"import","","","",config,
        importedChampion,importedBaseline,LabCore.evaluate(config,importedChampion),importedSnapshots,importedBest,importedMean,importedBest.size()));
      persistLab();
    }
    source=importRecordId;
  }
  for(int i=0;i<labRecords.size();i++) if(labRecords.get(i).id.equals(source)) labSelected=i;
  labLength=(float)body.length;labWidth=(float)body.width;labHeight=(float)body.height;
  labTerrain=terrain.mode;labBalance=balanceEnabled;labFree=freeGait;labGoal=objective;labSeed=runSeed;
  labListOffset=max(0,labRecords.size()-7);labTimeline=0;
  labOpen=true;rotating=false;
}
void startLabTraining(LabCore.Config config,EvoCore.Genome ancestor,String source,String label) {
  startLabTraining(config,ancestor,source,label,null);
}
void startLabTraining(LabCore.Config config,EvoCore.Genome ancestor,String source,String label,EvoCore.Evolution continuation) {
  archiveCurrent();
  body=config.body.copy();terrain=new EvoCore.Terrain(config.terrain);runSeed=config.seed;
  balanceEnabled=config.balance;naturalGait=config.natural;freeGait=config.free;objective=config.objective;
  importedResult=false;importRecordId="";timelineOverride=null;
  config=config.withGoal(trainingGoal);
  evolution=continuation==null?config.evolution(ancestor):continuation;goalNotified=false;
  currentRunId=labId();currentRunSeed=runSeed;currentRunLabel=label;currentSourceId=source;archivedGeneration=-1;
  mode=0;paused=false;accumulator=0;restartReplay();world.resetCamera();syncDraft();labOpen=false;
  message(ancestor==null?"새 실험을 시작했어요 · 세대별 결과는 실험실에 자동 기록됩니다.":"선택한 개체와 주변 변이에서 적응 학습을 시작했어요 · 기존 결과는 보관됩니다.");
}
void startLabBatch(ArrayList<LabCore.Task> tasks) {
  if(labBatch!=null&&!labBatch.done()) {labStatus="진행 중인 비교가 있어요. 완료하거나 중단한 뒤 시작하세요.";return;}
  labBatch=new LabCore.Batch(labId(),tasks);labCollected=0;labPage=1;
  labStatus="실제 물리를 계산하고 있습니다. 완료된 결과부터 기록에 저장됩니다.";
}
void tickLab() {
  if(labBatch==null||labBatch.done()) return;
  long deadline=System.nanoTime()+6000000L;
  do {labBatch.step();} while(!labBatch.done()&&System.nanoTime()<deadline);
  boolean changed=false;
  while(labCollected<labBatch.completed.size()) {putLabRecord(labBatch.completed.get(labCollected++));changed=true;}
  if(changed) {persistLab();labListOffset=max(0,labRecords.size()-7);}
  if(labBatch.done()) labStatus="비교 완료 · "+labBatch.completed.size()+"개 결과를 기록했습니다. 기록 탭에서 재생·세대별 확인이 가능합니다.";
}
void showLabRecord(LabCore.Record record,int generationIndex) {
  if(record==null) return;
  archiveCurrent();
  LabCore.Config c=generationIndex>=0&&generationIndex<record.timeline.size()?record.config:record.evaluationConfig;
  body=c.body.copy();terrain=new EvoCore.Terrain(c.terrain);runSeed=c.seed;
  balanceEnabled=c.balance;naturalGait=c.natural;freeGait=c.free;objective=c.objective;
  importedChampion=record.champion.copy();importedBaseline=record.baseline.copy();
  importedScore=record.result.score;importedBest=new ArrayList<Double>(record.best);importedMean=new ArrayList<Double>(record.mean);
  // A terrain test has one measured episode, not a fictitious training history.
  importedSnapshots=new ArrayList<EvoCore.Snapshot>(record.timeline);importedAttempts=new ArrayList<EvoCore.Snapshot>(record.timeline);
  importedResult=true;importRecordId=record.id;importedFinish=c.goalDistance;importedGoalReached=c.goalDistance>0&&(record.kind.equals("goal")||record.result.outcome.equals("goal"));importedReplayDuration=record.result.duration;
  timelineOverride=generationIndex>=0&&generationIndex<record.timeline.size()?record.timeline.get(generationIndex):null;
  mode=1;paused=false;accumulator=0;restartReplay();world.resetCamera();syncDraft();labOpen=false;
  message(record.label+(timelineOverride==null?" · 기록 재생":" · "+timelineOverride.generation+"세대 재생"));
}
boolean comparable(LabCore.Record a,LabCore.Record b) {
  if(a==null||b==null)return false;
  if(a.kind.equals("body-comparison")||b.kind.equals("body-comparison"))return LabCore.bodyComparable(a,b);
  LabCore.Config x=a.config,y=b.config;
  return x.goalDistance==y.goalDistance&&BodyDesign.same(x.body.design,y.body.design)&&x.terrain==y.terrain&&x.natural==y.natural&&x.objective==y.objective
    &&Math.abs(x.body.length-y.body.length)<1e-7&&Math.abs(x.body.width-y.body.width)<1e-7&&Math.abs(x.body.height-y.body.height)<1e-7;
}
void playPair() {
  if(!comparable(compareA,compareB)) {labStatus="몸 비교는 같은 비교 작업·시드의 A/B를 선택하세요. 일반 기록은 몸·지형·목표가 같아야 합니다.";return;}
  showLabRecord(compareA,-1);mode=4;timelineOverride=null;restartReplay();
  message("선택한 A / B를 같은 시작 조건에서 재생합니다. 조건 차이는 실험실 기록에 표시됩니다.");
}

JSONObject labConfigJSON(LabCore.Config c) {
  JSONObject o=new JSONObject();o.setDouble("length",c.body.length);o.setDouble("width",c.body.width);o.setDouble("height",c.body.height);
  if(c.body.design!=null)o.setJSONObject("bodyDesign",bodyDesignJSON(c.body.design));
  o.setDouble("finishDistance",c.goalDistance);o.setInt("terrain",c.terrain);o.setLong("seed",c.seed);o.setBoolean("balance",c.balance);o.setBoolean("natural",c.natural);o.setBoolean("free",c.free);o.setInt("objective",c.objective);return o;
}
LabCore.Config readLabConfig(JSONObject o) {
  EvoCore.BodyPlan p=new EvoCore.BodyPlan(bounded(o.getDouble("length"),1.3,2.5),bounded(o.getDouble("width"),.7,1.5),bounded(o.getDouble("height"),.8,1.7));
  if(o.hasKey("bodyDesign"))p.design=readBodyDesign(o.getJSONObject("bodyDesign"),p);
  return new LabCore.Config(p,o.getInt("terrain"),o.getLong("seed"),o.getBoolean("balance"),o.getBoolean("natural"),o.getBoolean("free"),o.getInt("objective"),o.getDouble("finishDistance",0));
}
JSONObject snapshotJSON(EvoCore.Snapshot s) {
  JSONObject o=new JSONObject();o.setInt("generation",s.generation);o.setJSONArray("genome",geneJSON(s.genome));
  o.setString("outcome",s.outcome);o.setDouble("finishDistance",s.finishDistance);
  o.setDouble("duration",s.duration);o.setDouble("score",s.score);o.setDouble("distance",s.distance);o.setDouble("tilt",s.tilt);o.setDouble("fallen",s.fallen);o.setDouble("cost",s.cost);o.setDouble("slip",s.slip);return o;
}
EvoCore.Snapshot readSnapshot(JSONObject o) {
  String outcome=o.getString("outcome","");
  if(!java.util.Arrays.asList("","goal","stalled","fallen","failed","timeout","offroute").contains(outcome))throw new RuntimeException("잘못된 시도 종료 사유");
  double finish=o.getDouble("finishDistance",0);EvoCore.validateGoal(finish);
  int g=o.getInt("generation");if(g<0||g>100000)throw new RuntimeException("잘못된 세대 번호");
  return new EvoCore.Snapshot(g,readGenome(o.getJSONArray("genome")),bounded(o.getDouble("score"),-100000,100000),bounded(o.getDouble("distance"),-10000,10000),
    bounded(o.getDouble("tilt"),0,180),bounded(o.getDouble("fallen"),0,10000),bounded(o.getDouble("cost"),0,1e9),bounded(o.getDouble("slip"),0,1e6),bounded(o.getDouble("duration",0),0,180),outcome,finish);
}
JSONArray snapshotsJSON(ArrayList<EvoCore.Snapshot> snapshots) {JSONArray a=new JSONArray();for(EvoCore.Snapshot s:snapshots)a.append(snapshotJSON(s));return a;}
ArrayList<EvoCore.Snapshot> readSnapshots(JSONArray a) {
  ArrayList<EvoCore.Snapshot> result=new ArrayList<EvoCore.Snapshot>();
  if(a==null)return result;if(a.size()>100000)throw new RuntimeException("세대 기록이 너무 큽니다.");
  int last=0;for(int i=0;i<a.size();i++) {EvoCore.Snapshot s=readSnapshot(a.getJSONObject(i));if(s.generation<=last)throw new RuntimeException("세대 순서가 올바르지 않습니다.");result.add(s);last=s.generation;}
  return result;
}
JSONObject recordJSON(LabCore.Record r) {
  JSONObject o=new JSONObject();o.setString("id",r.id);o.setString("label",r.label);o.setString("kind",r.kind);o.setString("sourceId",r.sourceId);
  o.setString("batchId",r.batchId);o.setString("group",r.group);o.setInt("generations",r.generations);o.setJSONObject("config",labConfigJSON(r.config));o.setJSONObject("evaluationConfig",labConfigJSON(r.evaluationConfig));
  o.setJSONArray("champion",geneJSON(r.champion));o.setJSONArray("baseline",geneJSON(r.baseline));o.setJSONObject("result",snapshotJSON(r.result));
  o.setJSONArray("timeline",snapshotsJSON(r.timeline));o.setJSONArray("best",historyJSON(r.best));o.setJSONArray("mean",historyJSON(r.mean));return o;
}
LabCore.Record readRecord(JSONObject o) {
  ArrayList<Double> best=readHistory(o.getJSONArray("best")),mean=readHistory(o.getJSONArray("mean"));
  if(best.size()!=mean.size())throw new RuntimeException("기록 길이가 다릅니다.");
  int generations=o.getInt("generations");if(generations<0||generations>100000)throw new RuntimeException("잘못된 세대 수");
  return new LabCore.Record(o.getString("id"),o.getString("label"),o.getString("kind"),o.getString("sourceId"),o.getString("batchId"),o.getString("group"),
    readLabConfig(o.getJSONObject("config")),readGenome(o.getJSONArray("champion")),readGenome(o.getJSONArray("baseline")),readSnapshot(o.getJSONObject("result")),
    readSnapshots(o.getJSONArray("timeline")),best,mean,generations,o.hasKey("evaluationConfig")?readLabConfig(o.getJSONObject("evaluationConfig")):readLabConfig(o.getJSONObject("config")));
}
void persistLab() {
  if(!labLoaded)return;
  try {
    File directory=new File(sketchPath("results"));if(!directory.exists())directory.mkdirs();
    JSONObject data=new JSONObject();data.setString("format","evolab-notebook-v1");JSONArray records=new JSONArray();
    for(LabCore.Record r:labRecords)records.append(recordJSON(r));data.setJSONArray("records",records);
    String pending=sketchPath("results/laboratory.pending.json"),destination=sketchPath("results/laboratory.json");
    saveJSONObject(data,pending);
    java.nio.file.Files.move(java.nio.file.Paths.get(pending),java.nio.file.Paths.get(destination),java.nio.file.StandardCopyOption.REPLACE_EXISTING,java.nio.file.StandardCopyOption.ATOMIC_MOVE);
  } catch(Exception e) {labStatus="실험 기록 저장 실패 · "+e.getMessage();}
}
void loadLab() {
  labLoaded=true;
  File f=new File(sketchPath("results/laboratory.json"));if(!f.exists())return;
  try {
    JSONObject o=loadJSONObject(f.getAbsolutePath());if(!"evolab-notebook-v1".equals(o.getString("format")))throw new RuntimeException("지원하지 않는 기록 형식");
    JSONArray a=o.getJSONArray("records");if(a.size()>10000)throw new RuntimeException("기록이 너무 많습니다.");
    ArrayList<LabCore.Record> parsed=new ArrayList<LabCore.Record>();for(int i=0;i<a.size();i++)parsed.add(readRecord(a.getJSONObject(i)));
    labRecords=parsed;
  } catch(Exception e) {labStatus="기존 실험 기록을 읽지 못했어요. 원본을 보존하기 위해 자동 저장을 중지합니다. "+e.getMessage();labLoaded=false;}
}
String csvCell(String value) {return "\""+value.replace("\"","\"\"")+"\"";}
void exportLab() {
  try {
    ArrayList<String> lines=new ArrayList<String>();
    lines.add("id,label,kind,source_id,batch_id,group,seed,terrain,strategy,objective,balance,length,width,height,generations,duration_s,score,distance_m,tilt_rms_deg,fallen_s,effort_proxy,slip_m,finish_distance_m,goal_reached,mean_forward_speed_m_s,effort_proxy_per_m");
    for(LabCore.Record r:labRecords) {
      LabCore.Config c=r.config;EvoCore.Snapshot v=r.result;
      lines.add(csvCell(r.id)+","+csvCell(r.label)+","+csvCell(r.kind)+","+csvCell(r.sourceId)+","+csvCell(r.batchId)+","+csvCell(r.group)+","+c.seed+","+terrainNames[c.terrain]+","+strategyName(c)+","+goalNames[c.objective]+","+c.balance+","+c.body.length+","+c.body.width+","+c.body.height+","+r.generations+","+(v.duration>0?v.duration:c.ticks()*EvoCore.DT)+","+v.score+","+v.distance+","+v.tilt+","+v.fallen+","+v.cost+","+v.slip+","+r.evaluationConfig.goalDistance+","+(r.kind.equals("goal")||v.outcome.equals("goal"))+","+csvMetric(BodyAnalysis.speed(v))+","+csvMetric(BodyAnalysis.costPerMetre(v)));
    }
    labLastExport=sketchPath("results/laboratory-"+System.currentTimeMillis()+".csv");
    saveStrings(labLastExport,lines.toArray(new String[0]));labStatus="CSV 저장 완료 · "+new File(labLastExport).getName();
  } catch(Exception e) {labStatus="내보내기 실패 · "+e.getMessage();}
}
String csvMetric(double value){return Double.isFinite(value)?Double.toString(value):"";}
String strategyName(LabCore.Config c) {return !c.natural?"이전 보행":c.free?"자유 탐색":"4박 보행";}
