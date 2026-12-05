import processing.video.*;

import java.util.ArrayList;
import java.util.Random;
import java.io.File;
import processing.event.MouseEvent;
import processing.pdf.*;
import controlP5.*;
import processing.video.*;

// EVO LAB / Processing Java mode. All distances in the model are metres.
EvoCore.BodyPlan body = new EvoCore.BodyPlan();
EvoCore.Terrain terrain = new EvoCore.Terrain(0);
EvoCore.Evolution evolution;
EvoCore.Creature replay, reference;
EvoScene world;
ControlP5 cp5;
boolean exportPdfRequested=false;
float knobYaw=0.65f;
Capture cam;
PImage camSilImg;
boolean camScanOpen=false;
int camThreshold=100;
PFont uiFont, numberFont;
final int BG = #0C1017, PANEL = #151C26, LINE = #293442;
final int TEXT = #EAF0F6, MUTED = #A1ADBD, TEAL = #83E8C0, CORAL = #F2AE91;
final int VIEW_X=284, VIEW_Y=148, VIEW_W=972, VIEW_H=394;
final float DEFAULT_VIEW_YAW=-0.65f, DEFAULT_VIEW_PITCH=0.50f;
int mode=0, speedIndex=0;
int lastTime, toastUntil=0, lastGeneration=0;
int appliedCursor=-1;
float accumulator=0;
double replayElapsed=0;
int[] speeds={1,4,12};
boolean paused=false, showMuscles=true, showContacts=true, rotating=false;
boolean importedResult=false;
boolean balanceEnabled=true;
boolean naturalGait=true;
boolean freeGait=false;
int objective=EvoCore.ROUTE_OBJECTIVE;
double trainingGoal=5,importedFinish=0,importedReplayDuration=0;
boolean goalNotified=false,importedGoalReached=false;
boolean autoRepeat=true;
float goalRepeatRemaining=2;
volatile File pendingResultFile=null;
boolean captureRequested=false;
boolean verifyRequested=false;
String lastSavedPath="";
long runSeed=20261118L;
String toast="", runLabel="QUADRUPED / 01";
EvoCore.Genome importedChampion, importedBaseline;
double importedScore=0;
ArrayList<Double> importedBest=new ArrayList<Double>();
ArrayList<Double> importedMean=new ArrayList<Double>();

void settings() { size(1280,840,P2D); pixelDensity(1); smooth(4); }

void setup() {
  surface.setTitle("EVO LAB · 보행 진화 실험실");
  surface.setResizable(true);
  uiFont=createFont(pickFont(),18,true);
  numberFont=createFont("Monospaced",24,true);
  textFont(uiFont);
  frameRate(60);
  noiseSeed(20261118L); // CH6: reproducible ground material, separate from evolution RNG.
  world=new EvoScene(VIEW_W,VIEW_H);
  cp5=new ControlP5(this);
  cp5.addKnob("knobYaw")
    .setLabel("CAM YAW")
    .setRange(-3.14f, 3.14f)
    .setValue(0.65f)
    .setPosition(1070, 448)
    .setRadius(44)
    .setColorForeground(TEAL)
    .setColorBackground(PANEL)
    .setColorActive(CORAL);
  newExperiment(false);
  loadLab();
  captureRequested=new File(sketchPath("tools/capture.flag")).exists();
  verifyRequested=new File(sketchPath("tools/verify.flag")).exists();
  openDesigner(true);
  lastTime=millis();
}

String pickFont() {
  String[] choices={"AppleSDGothicNeo-Regular","Apple SD Gothic Neo","Malgun Gothic","Noto Sans CJK KR","SansSerif"};
  String[] installed=PFont.list();
  for(String candidate:choices) for(String name:installed) if(name.equals(candidate)) return candidate;
  return "SansSerif";
}

void draw() {
  if(verifyRequested) verifyBeforeFrame();
  if(pendingResultFile!=null) {
    File requested=pendingResultFile;pendingResultFile=null;loadResult(requested);
  }
  int now=millis();
  float wallTime=min((now-lastTime)/1000.0f,0.10f); lastTime=now;
  tickLab();
  tickBodyDiagnostics();
  if(designOpen)tickDesigner(wallTime);
  if(!paused && !helpOpen && !labOpen && !designOpen) {
    tickGoalRepeat(wallTime);
    accumulator+=wallTime*speeds[speedIndex];
    int steps=0;
    while(accumulator>=EvoCore.DT && steps<96) {
      if(mode==0) {
        int generationBefore=evolution.generation;evolution.step();
        if(evolution.goalReached){finishGoalTraining();accumulator=0;break;}
        if(evolution.generation!=generationBefore){
          message(generationBefore+"세대 종료 · "+terminationLabel(evolution.lastTermination)+" · "+evolution.generation+"세대 시작");
          accumulator=0;world.resetCamera();break;
        }
      }
      else {
        replay.step();
        if(reference!=null) reference.step();
        replayElapsed+=EvoCore.DT;
        if(replayElapsed>=episodeDuration()) {if(activeFinishDistance()>0&&!autoRepeat){paused=true;accumulator=0;break;}else restartReplay();}
      }
      accumulator-=(float)EvoCore.DT; steps++;
    }
    if(steps==96) accumulator=min(accumulator,0.15f);
  } else accumulator=0;

  archiveCurrent();
  if(exportPdfRequested) beginRecord(PDF, sketchPath("results/report-"+nf(frameCount,4)+".pdf"));
  background(BG);
  updateUILayout();
  if(cp5!=null) {
    if(designOpen || labOpen || helpOpen || camScanOpen) cp5.hide();
    else {
      cp5.show();
      cp5.getController("knobYaw").setPosition(uiOffsetX + 1060 * uiScale, uiOffsetY + 436 * uiScale);
      world.yaw=knobYaw;
    }
  }
  pushMatrix(); translate(uiOffsetX,uiOffsetY); scale(uiScale);
  interactiveHover=false; hoverHint="";
  if(designOpen) {drawDesigner();} else if(labOpen) {drawLab();} else {
  drawHeader(); drawControls();
  EvoCore.Creature visible=visibleCreature();
  world.draw(visible,mode>=2?reference:null,terrain,showMuscles,mode>=2,showContacts,episodeDuration());
  image(world.canvas,VIEW_X,VIEW_Y);
  drawViewportLabels(visible);
  drawTransport(); drawMetrics(visible); drawHistory(); drawFooter();
  if(helpOpen) drawHelp();
  if(camScanOpen) drawCamScan();
  }
  popMatrix();
  int desiredCursor=interactiveHover?HAND:ARROW;
  if(desiredCursor!=appliedCursor){cursor(desiredCursor);appliedCursor=desiredCursor;}
  if(exportPdfRequested) {
    endRecord();
    exportPdfRequested=false;
    message("PDF 리포트를 results 폴더에 저장했어요.");
  }
  if(verifyRequested) verifyAfterFrame();
  String capture=System.getProperty("evolab.capture");
  if(capture!=null && frameCount==150) saveFrame(capture);
  if(captureRequested && frameCount==150) {
    saveFrame(sketchPath("preview.png"));
    println("EVO_LAB_RENDER_OK frame="+frameCount+" fps="+frameRate+" completed="+evolution.completedGenerations);
  }
}

EvoCore.Creature visibleCreature() { return mode==0 ? evolution.observedCreature() : replay; }

void newExperiment(boolean newSeed) {
  archiveCurrent();
  if(newSeed) runSeed+=97;
  importedResult=false;naturalGait=true;
  evolution=new EvoCore.Evolution(runSeed,body.copy(),terrain,balanceEnabled,naturalGait,freeGait,objective,null,trainingGoal);goalNotified=false;paused=false;
  currentRunId=labId();currentRunSeed=runSeed;currentRunLabel=(freeGait?"자유 탐색":"4박 보행")+" · "+goalNames[objective];currentSourceId="";archivedGeneration=-1;timelineOverride=null;importRecordId="";
  mode=0; accumulator=0;
  restartReplay(); world.resetCamera(); syncDraft();
}

EvoCore.Genome currentChampion() {
  if(importedResult) return importedChampion;
  return evolution.champion!=null?evolution.champion:evolution.leader().genome;
}

void restartReplay() {
  replayElapsed=0;
  if(mode==4&&compareA!=null&&compareB!=null) {
    replay=compareA.evaluationConfig.creature(compareA.champion);reference=compareB.evaluationConfig.creature(compareB.champion);return;
  }
  EvoCore.Genome shown=timelineOverride==null?currentChampion():timelineOverride.genome;
  replay=new EvoCore.Creature(shown.copy(),body.copy(),terrain,mode==3||balanceEnabled,naturalGait,freeGait,objective).withGoal(activeFinishDistance());
  EvoCore.Genome base=mode==3?currentChampion():importedResult?importedBaseline:evolution.baseline;
  reference=new EvoCore.Creature(base.copy(),body.copy(),terrain,mode==3?false:balanceEnabled,naturalGait,freeGait,objective).withGoal(activeFinishDistance());
}

void changeMode(int next) {
  timelineOverride=null;
  if(next==0 && importedResult) {
    newExperiment(false); message("저장된 결과 감상을 마치고 새 실험을 시작했어요.");
  } else {
    mode=next;
    if(next!=0) {
      restartReplay();
      if(!importedResult && evolution.completedGenerations==0) message("첫 세대 평가 전입니다. 현재 초기 개체를 재생해요.");
    }
  }
  accumulator=0;
}

void keyPressed() {
  if(camScanOpen) {
    if(key==CODED && keyCode==UP) camThreshold=min(250, camThreshold+10);
    else if(key==CODED && keyCode==DOWN) camThreshold=max(10, camThreshold-10);
    else if(key==ENTER || key==RETURN || key==' ') { applyCamTerrain(); camScanOpen=false; }
    else if(key==ESC || key=='c' || key=='C') { key=0; camScanOpen=false; }
    return;
  }
  if(designOpen){if(key==ESC){key=0;if(!designStartup)closeDesigner();}return;}
  if((key=='e'||key=='E')&&!helpOpen){openDesigner(false);return;}
  if(labOpen) {if(key==ESC||key=='l'||key=='L') {key=0;labOpen=false;labDrag=-1;}return;}
  if(key=='l'||key=='L') {openLab();return;}
  if(helpOpen) {
    if(key==ESC || key=='h' || key=='H') {key=0;helpOpen=false;}
    return;
  }
  if(key==' ') togglePlayback();
  if(key=='1') changeMode(0);
  if(key=='2') changeMode(1);
  if(key=='3') changeMode(2);
  if(key=='4') changeMode(3);
  if(key=='b'||key=='B') pushComparison();
  if(key=='r'||key=='R') world.resetCamera();
  if(key=='n'||key=='N') {newExperiment(true);message("새 실험을 시작했어요.");}
  if(key=='o'||key=='O') openResult();
  if(key=='h'||key=='H') helpOpen=true;
  if(key=='p'||key=='P') {saveFrame(sketchPath("results/screenshot-####.png"));message("화면을 results 폴더에 저장했어요.");}
  if(key=='f'||key=='F') {exportPdfRequested=true;}
  if(key=='c'||key=='C') {openCamScan();}
  if(key==ESC) {key=0;paused=true;}
}

void openResult() { selectInput("EVO LAB 결과 JSON을 선택하세요.","resultSelected"); }

void saveResult() {
  if(!importedResult && evolution.completedGenerations==0) {message("첫 세대 평가가 완료된 후 저장할 수 있어요.");return;}
  try {
    JSONObject data=new JSONObject();
    data.setString("format","evolab3d-result-v6");
    data.setDouble("evaluationDuration",savedEvaluationDuration());
    data.setDouble("finishDistance",activeFinishDistance());data.setBoolean("goalReached",importedResult?importedGoalReached:evolution.goalReached);
    if(body.design!=null)data.setJSONObject("bodyDesign",bodyDesignJSON(body.design));
    data.setString("controller",naturalGait?"experiment-walk-v1":"balance-pd-v1");
    data.setBoolean("naturalGait",naturalGait);data.setBoolean("freeGait",freeGait);data.setInt("objective",objective);
    data.setJSONArray("snapshots",snapshotsJSON(importedResult?importedSnapshots:evolution.snapshots));
    data.setJSONArray("recentAttempts",snapshotsJSON(importedResult?importedAttempts:evolution.recentAttempts));
    data.setBoolean("balanceEnabled",balanceEnabled);
    data.setString("description","Actual evaluated controller; simplified 3D particle physics, not a biological model.");
    data.setLong("seed",runSeed); data.setInt("terrain",terrain.mode);
    data.setDouble("length",body.length);data.setDouble("width",body.width);data.setDouble("height",body.height);
    data.setDouble("bestScore",importedResult?importedScore:evolution.bestScore);
    data.setJSONArray("champion",geneJSON(currentChampion()));
    data.setJSONArray("baseline",geneJSON(importedResult?importedBaseline:evolution.baseline));
    data.setJSONArray("bestHistory",historyJSON(importedResult?importedBest:evolution.bestHistory));
    data.setJSONArray("meanHistory",historyJSON(importedResult?importedMean:evolution.meanHistory));
    String filename="evolab-"+year()+nf(month(),2)+nf(day(),2)+"-"+nf(hour(),2)+nf(minute(),2)+nf(second(),2)+"-"+(System.currentTimeMillis()%1000)+".json";
    String path=sketchPath("results/"+filename);
    File parent=new File(path).getParentFile();
    if(!parent.exists()&&!parent.mkdirs()) throw new RuntimeException("폴더를 만들 수 없습니다.");
    saveJSONObject(data,path);
    lastSavedPath=path;
    message("저장 완료 · results/"+filename);
  } catch(Exception ex) {message("저장 실패 · "+ex.getMessage());}
}

JSONArray geneJSON(EvoCore.Genome genome) {JSONArray a=new JSONArray();for(double v:genome.genes) a.append(v);return a;}
JSONArray historyJSON(ArrayList<Double> h) {JSONArray a=new JSONArray();for(double v:h) a.append(v);return a;}

void resultSelected(File selected) {
  if(selected!=null) pendingResultFile=selected;
}

void loadResult(File selected) {
  try {
    JSONObject data=loadJSONObject(selected.getAbsolutePath());
    if(data==null) throw new RuntimeException("EVO LAB 결과 파일이 아닙니다.");
    String format=data.getString("format","");
    boolean legacy="evolab3d-result-v1".equals(format);
    boolean goalFormat="evolab3d-result-v6".equals(format);
    boolean designed=goalFormat||"evolab3d-result-v5".equals(format);
    double nextFinish=goalFormat?data.getDouble("finishDistance"):0;EvoCore.validateGoal(nextFinish);
    boolean nextReached=goalFormat&&data.getBoolean("goalReached");
    double nextReplayDuration=bounded(data.getDouble("evaluationDuration",0),0,180);
    if(nextReached&&(nextFinish==0))throw new RuntimeException("골인 목표가 없습니다.");
    boolean experiment=designed||"evolab3d-result-v4".equals(format);
    boolean nextNatural=experiment?data.getBoolean("naturalGait"):"evolab3d-result-v3".equals(format);
    boolean nextFree=experiment?data.getBoolean("freeGait"):false;
    int nextObjective=experiment?data.getInt("objective"):0;
    if(nextObjective<0||nextObjective>EvoCore.ROUTE_OBJECTIVE||(!nextNatural&&(nextFree||nextObjective!=0))) throw new RuntimeException("실험 설정이 올바르지 않습니다.");
    ArrayList<EvoCore.Snapshot> nextSnapshots=experiment?readSnapshots(data.getJSONArray("snapshots")):new ArrayList<EvoCore.Snapshot>();
    ArrayList<EvoCore.Snapshot> nextAttempts=data.hasKey("recentAttempts")?readSnapshots(data.getJSONArray("recentAttempts")):new ArrayList<EvoCore.Snapshot>(nextSnapshots);
    if(nextReached&&(nextSnapshots.isEmpty()||nextSnapshots.get(nextSnapshots.size()-1).duration<=0))throw new RuntimeException("골인 시간 기록이 없습니다.");
    if(!legacy&&!experiment&&!nextNatural&&!"evolab3d-result-v2".equals(format)) throw new RuntimeException("지원하지 않는 결과 형식입니다.");
    String expectedController=nextNatural?(experiment?"experiment-walk-v1":"walk-feedback-v1"):"balance-pd-v1";
    if(!legacy&&!expectedController.equals(data.getString("controller",""))) throw new RuntimeException("지원하지 않는 보행 제어 버전입니다.");
    boolean nextBalance=legacy?false:data.getBoolean("balanceEnabled");
    EvoCore.BodyPlan nextBody=new EvoCore.BodyPlan();
    nextBody.length=bounded(data.getDouble("length"),1.3,2.5);
    nextBody.width=bounded(data.getDouble("width"),0.7,1.5);
    nextBody.height=bounded(data.getDouble("height"),0.8,1.7);
    if(designed&&data.hasKey("bodyDesign")){nextBody.design=readBodyDesign(data.getJSONObject("bodyDesign"),nextBody);if(!nextNatural)throw new RuntimeException("이 몸은 새 보행 제어가 필요합니다.");}
    int nextTerrain=data.getInt("terrain");
    if(nextTerrain<0||nextTerrain>2) throw new RuntimeException("지원하지 않는 지형입니다.");
    EvoCore.Genome nextChampion=readGenome(data.getJSONArray("champion"));
    EvoCore.Genome nextBaseline=readGenome(data.getJSONArray("baseline"));
    ArrayList<Double> nextBest=readHistory(data.getJSONArray("bestHistory"));
    ArrayList<Double> nextMean=readHistory(data.getJSONArray("meanHistory"));
    if(nextBest.size()!=nextMean.size()||(!experiment&&nextBest.isEmpty())) throw new RuntimeException("평가 기록이 올바르지 않습니다.");
    double score=bounded(data.getDouble("bestScore"),-100000,100000);
    long nextSeed=data.hasKey("seed")?data.getLong("seed"):20261118L;
    archiveCurrent();
    body=nextBody;terrain=new EvoCore.Terrain(nextTerrain);balanceEnabled=nextBalance;naturalGait=nextNatural;
    freeGait=nextFree;objective=nextObjective;importedSnapshots=nextSnapshots;importedAttempts=nextAttempts;timelineOverride=null;importRecordId="";
    importedChampion=nextChampion;importedBaseline=nextBaseline;
    importedBest=nextBest;importedMean=nextMean;importedScore=score;
    labOpen=false;importedResult=true;importedReplayDuration=nextReplayDuration;importedFinish=nextFinish;importedGoalReached=nextReached; mode=2; paused=false;accumulator=0;
    runSeed=nextSeed;
    restartReplay();world.resetCamera();syncDraft();
    message("결과를 불러왔어요 · 새 진화 실험은 별도로 시작합니다.");
  } catch(Exception ex) {message("불러오기 실패 · "+ex.getMessage());}
}

double bounded(double v,double low,double high) {
  if(Double.isNaN(v)||Double.isInfinite(v)||v<low-0.00001||v>high+0.00001) throw new RuntimeException("값의 범위가 올바르지 않습니다.");
  return Math.max(low,Math.min(high,v));
}

EvoCore.Genome readGenome(JSONArray a) {
  int expected=EvoCore.GENE_COUNT;
  if(a==null||a.size()!=expected) throw new RuntimeException("근육 제어 데이터가 올바르지 않습니다.");
  double[] genes=new double[expected];
  for(int i=0;i<expected;i++) genes[i]=bounded(a.getDouble(i),0,1);
  return new EvoCore.Genome(genes);
}

ArrayList<Double> readHistory(JSONArray a) {
  if(a==null||a.size()>100000) throw new RuntimeException("평가 기록이 너무 큽니다.");
  ArrayList<Double> values=new ArrayList<Double>();
  for(int i=0;i<a.size();i++) values.add(bounded(a.getDouble(i),-100000,100000));
  return values;
}

void message(String value) {toast=value;toastUntil=millis()+6500;}

void pushComparison() {
  if(mode!=3) {message("균형 비교 모드에서 같은 힘으로 두 개체를 밀어볼 수 있어요.  [4]");return;}
  replay.push(0,1);reference.push(0,1);
  message("두 개체에 같은 옆 방향 충격을 주었어요 · 보정 ON / OFF 비교");
}

double activeFinishDistance(){return importedResult?importedFinish:evolution==null?trainingGoal:evolution.goalDistance;}
double savedEvaluationDuration(){
  if(importedResult&&importedReplayDuration>0)return importedReplayDuration;
  ArrayList<EvoCore.Snapshot> history=importedResult?importedSnapshots:evolution.snapshots;
  double score=importedResult?importedScore:evolution.bestScore;EvoCore.Genome champion=currentChampion();
  for(int i=history.size()-1;i>=0;i--){EvoCore.Snapshot s=history.get(i);if(s.duration>0&&s.score==score&&java.util.Arrays.equals(s.genome.genes,champion.genes))return s.duration;}
  return EvoCore.trialSeconds(naturalGait,activeFinishDistance());
}
double episodeDuration() {
  if(mode==4&&compareA!=null&&compareB!=null)return Math.max(compareA.evaluationConfig.ticks(),compareB.evaluationConfig.ticks())*EvoCore.DT;
  if(mode==0)return evolution.episodeSeconds();
  if(timelineOverride!=null&&timelineOverride.duration>0)return timelineOverride.duration;
  if(importedResult&&importedReplayDuration>0)return importedReplayDuration;
  if(!importedResult&&evolution.goalReached)return evolution.elapsed;
  if(importedResult&&importedGoalReached&&!importedSnapshots.isEmpty())return importedSnapshots.get(importedSnapshots.size()-1).duration;
  if(activeFinishDistance()>0){
    ArrayList<EvoCore.Snapshot> history=importedResult?importedSnapshots:evolution.snapshots;
    EvoCore.Genome champion=currentChampion();double score=importedResult?importedScore:evolution.bestScore;
    for(int i=history.size()-1;i>=0;i--){EvoCore.Snapshot s=history.get(i);if(s.duration>0&&s.score==score&&java.util.Arrays.equals(s.genome.genes,champion.genes))return s.duration;}
  }
  return EvoCore.trialSeconds(naturalGait,activeFinishDistance());
}
void finishGoalTraining(){
  if(goalNotified)return;goalNotified=true;paused=!autoRepeat;goalRepeatRemaining=2;
  archiveCurrent();lastSavedPath="";saveResult();
  message("골인! "+nf((float)evolution.goalDistance,1,0)+"m 도달 · "+(autoRepeat?"2초 후 다음 시도":"학습 정지")+" · "+(lastSavedPath.length()>0?"결과 저장 완료":"실험실 기록 확인"));
}

void tickGoalRepeat(float seconds){
  if(paused||helpOpen||labOpen||designOpen||mode!=0||importedResult||!autoRepeat||!goalNotified||!evolution.goalReached)return;
  goalRepeatRemaining-=seconds;
  if(goalRepeatRemaining>0)return;
  double nextGoal=evolution.nextGoalDistance();
  if(nextGoal>evolution.goalDistance){
    double previousGoal=evolution.goalDistance;
    EvoCore.Genome learned=evolution.goalWinner.genome.copy();
    LabCore.Config previousConfig=activeLabConfig();
    String previousRun=currentRunId;
    EvoCore.Evolution nextStage=evolution.nextGoalStage(runSeed);
    trainingGoal=nextGoal;
    startLabTraining(previousConfig,learned,previousRun,"단계 학습 · "+nf((float)nextGoal,1,0)+"m",nextStage);
    message("3회 연속 안정적으로 골인 · 목표 "+nf((float)previousGoal,1,0)+"m → "+nf((float)nextGoal,1,0)+"m · 배운 보행과 이전 실험 기록 유지");
    return;
  }
  if(evolution.continueAfterGoal()){
    goalNotified=false;accumulator=0;restartReplay();world.resetCamera();
    message("골인한 개체를 이어받아 "+evolution.generation+"세대 시작 · 이전 기록은 유지됩니다.");
  }
}
void toggleAutoRepeat(){
  autoRepeat=!autoRepeat;
  if(mode==0&&evolution.goalReached){paused=!autoRepeat;goalRepeatRemaining=2;}
}


void openCamScan() {
  camScanOpen = true;
  if (cam == null) {
    try {
      cam = new Capture(this, 640, 480);
      cam.start();
      camSilImg = createImage(640, 480, RGB);
    } catch (Exception e) {
      cam = null;
      message("웹캠이 없어 마우스 드로잉 모드로 열었어요.");
    }
  }
}

void drawCamScan() {
  fill(0, 190); noStroke(); rect(0, 0, 1280, 840);
  fill(PANEL); stroke(LINE); strokeWeight(1.5f); rect(380, 190, 520, 460, 14);
  fill(TEXT); textAlign(LEFT, TOP); textSize(18);
  text("웹캠 실루엣 지형 스캔 (CH14 + CH11)", 410, 214);
  fill(MUTED); textSize(13);
  text("어두운 선/물체를 비추고 ENTER(또는 SPACE)로 3D 지형에 적용하세요.", 410, 242);

  if (cam != null) {
    if (cam.available()) {
      cam.read();
      cam.loadPixels();
    }
    image(cam, 480, 280, 320, 240);

    // 흰 배경 위 검정 점들을 인식해 바닥에서 부드럽게 이어지는 봉오리 윤곽선(초록색 선) 미리보기
    float[] profile = extractDotTerrain();
    stroke(TEAL); strokeWeight(3); noFill();
    beginShape();
    for (int k = 0; k < profile.length; k++) {
      float px = map(k, 0, profile.length - 1, 480, 800);
      float py = map(profile[k], 0, 1, 520, 280);
      vertex(px, py);
    }
    endShape();
  } else {
    // 웹캠이 없을 때: 마우스로 직접 지형 그리기
    fill(BG); stroke(LINE); strokeWeight(1); rect(480, 280, 320, 240, 8);
    if (mousePressed) {
      float mx = (mouseX - uiOffsetX) / uiScale;
      float my = (mouseY - uiOffsetY) / uiScale;
      if (mx >= 480 && mx <= 800 && my >= 280 && my <= 520) {
        int idx = constrain(int(map(mx, 480, 800, 0, EvoCore.Terrain.customProfile.length - 1)), 0, EvoCore.Terrain.customProfile.length - 1);
        double h = constrain(map(my, 520, 280, 0.0f, 0.35f), 0.0f, 0.35f);
        for (int d = -2; d <= 2; d++) {
          int j = constrain(idx + d, 0, EvoCore.Terrain.customProfile.length - 1);
          EvoCore.Terrain.customProfile[j] = h;
        }
      }
    }
    stroke(TEAL); strokeWeight(3); noFill();
    beginShape();
    for (int k = 0; k < EvoCore.Terrain.customProfile.length; k++) {
      float px = map(k, 0, EvoCore.Terrain.customProfile.length - 1, 480, 800);
      float py = map((float)EvoCore.Terrain.customProfile[k], 0.0f, 0.35f, 520, 280);
      vertex(px, py);
    }
    endShape();
  }

  fill(TEXT); textSize(13); textAlign(CENTER, TOP);
  text("임계값(↑/↓): " + camThreshold + "   |   적용: ENTER / SPACE   |   취소: ESC", 640, 548);
  textAlign(LEFT, BASELINE);
}

float[] extractDotTerrain() {
  int n = EvoCore.Terrain.customProfile.length;
  float[] raw = new float[n];
  boolean[] hasDot = new boolean[n];
  if (cam == null || cam.width <= 0 || cam.height <= 0) return raw;
  cam.loadPixels();
  if (cam.pixels == null || cam.pixels.length == 0) return raw;

  int yStart = 10, yEnd = cam.height - 15;
  for (int k = 0; k < n; k++) {
    int xStart = int(map(k, 0, n, 0, cam.width - 1));
    int xEnd = max(xStart + 1, int(map(k + 1, 0, n, 0, cam.width)));
    float sumB = 0, minB = 255;
    int minY = yEnd;
    int count = 0;
    for (int cx = xStart; cx < xEnd; cx++) {
      for (int cy = yStart; cy < yEnd; cy++) {
        float b = brightness(cam.pixels[cy * cam.width + cx]);
        sumB += b;
        count++;
        if (b < minB) { minB = b; minY = cy; }
      }
    }
    float avgB = sumB / max(1, count);
    if (avgB - minB > 15) {
      hasDot[k] = true;
      raw[k] = constrain(map(minY, yEnd, yStart, 0.0f, 1.0f), 0.0f, 1.0f);
    }
  }

  // 바닥(0)에서 시작해 인식된 점들을 부드럽게 이어줌
  hasDot[0] = true;
  hasDot[n - 1] = true;
  float[] out = new float[n];
  int prev = 0;
  for (int k = 1; k < n; k++) {
    if (hasDot[k]) {
      for (int j = prev; j <= k; j++) {
        float t = (k == prev) ? 0 : float(j - prev) / float(k - prev);
        float smoothT = t * t * (3 - 2 * t);
        out[j] = lerp(raw[prev], raw[k], smoothT);
      }
      prev = k;
    }
  }
  return out;
}

void applyCamTerrain() {
  if (cam != null) {
    float[] profile = extractDotTerrain();
    for (int k = 0; k < EvoCore.Terrain.customProfile.length; k++) {
      EvoCore.Terrain.customProfile[k] = profile[k] * 0.35f;
    }
  }
  terrain = new EvoCore.Terrain(3);
  newExperiment(false);
  message("커스텀 지형을 3D 시뮬레이션에 적용했어요!");
}
void captureEvent(Capture c) {
  c.read();
}
