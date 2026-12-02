// Staged body editing: only Start commits a new body to the simulation.
boolean designOpen=false,designStartup=false,designReturnLab=false,designMirror=true;
int designPage=0,designView=2,designJoint=0,designOther=8,designEndpoint=0,designLink=-1,designList=0,designDrag=-1;
EvoCore.BodyPlan designBody;
EvoCore.Creature designTest;
EvoScene designScene;
float designAccumulator=0;
int designTestTicks=0;
boolean designWalking=false;
String designStatus="관절을 옮기고 뼈와 근육을 연결한 뒤, 실제 중력 아래에서 시험하세요.";
ArrayList<EvoCore.BodyPlan> designUndo=new ArrayList<EvoCore.BodyPlan>();
String[] designNames={"앞왼 몸통","앞오 몸통","뒤왼 몸통","뒤오 몸통","앞왼 무릎","앞오 무릎","뒤왼 무릎","뒤오 무릎","앞왼 발","앞오 발","뒤왼 발","뒤오 발"};

void openDesigner(boolean startup) {
  archiveCurrent();designStartup=startup;designReturnLab=labOpen;
  designBody=body.copy();if(startup||designBody.design==null)designBody.design=BodyDesign.standard(designBody);
  designUndo.clear();designPage=0;designView=2;designJoint=0;designOther=8;designEndpoint=0;designLink=-1;designList=0;designDrag=-1;
  designTest=null;designOpen=true;rotating=false;
  designStatus="기본 4족의 12개 관절을 편집합니다. 관절 수와 몸통·무릎·발 역할은 유지돼요.";
  if(designScene==null)designScene=new EvoScene(788,478);
  designScene.resetCamera();
  if(startup)designStatus="기본 근육은 다리당 1개씩 총 4개입니다. 필요한 근육만 직접 추가하세요.";
}
void closeDesigner() {
  designOpen=false;designTest=null;designDrag=-1;labOpen=designReturnLab;accumulator=0;
  if(designStartup){body.design=BodyDesign.standard(body);newExperiment(false);paused=false;}
}
void rememberDesign() {designUndo.add(designBody.copy());if(designUndo.size()>40)designUndo.remove(0);designTest=null;}
void undoDesign() {if(designUndo.isEmpty())return;designBody=designUndo.remove(designUndo.size()-1);designLink=-1;designTest=null;designStatus="이전 설계로 되돌렸어요.";}
String designProblem() {return designBody.design.problem(designBody);}
void startDesignedExperiment() {
  if(!designProblem().isEmpty()){designStatus=designProblem();return;}
  saveBodyDraft();
  LabCore.Config config=new LabCore.Config(designBody,terrain.mode,runSeed,balanceEnabled,true,freeGait,objective);
  designOpen=false;designTest=null;
  startLabTraining(config,null,"","직접 설계 · "+goalNames[objective]);
}
void beginDesignTest(boolean walking) {
  if(!designProblem().isEmpty()){designStatus=designProblem();return;}
  designPage=3;designWalking=walking;designTestTicks=0;designAccumulator=0;
  designTest=new EvoCore.Creature(EvoCore.Genome.starter(),designBody,new EvoCore.Terrain(0),balanceEnabled,true,freeGait,objective);
  designTest.musclesEnabled=walking;designScene.resetCamera();
  designStatus=walking?"기본 유전자로 8초 보행 시험 중 · 학습은 하지 않습니다.":"근육의 목표 길이를 고정하고 8초 동안 중력·접촉·지지 구조를 시험합니다.";
}
void tickDesigner(float seconds) {
  if(designPage!=3||designTest==null||designTestTicks>=960||designTest.failed)return;
  designAccumulator+=seconds;int steps=0;
  while(designAccumulator>=EvoCore.DT&&designTestTicks<960&&steps<24){designTest.step();designTestTicks++;designAccumulator-=EvoCore.DT;steps++;}
  if(designTest.failed)designStatus="시험 중 물리가 불안정해졌어요. 관절 배치와 근육 강도를 조정해 보세요.";
  else if(designTestTicks>=960)designStatus="8초 시험 완료 · 오른쪽 측정값을 확인하고 설계를 다듬거나 학습을 시작하세요.";
}
void drawDesigner() {
  noStroke();fill(BG);rect(0,0,UI_W,UI_H);
  label("BODY STUDIO  /  01",24,29,11,TEAL);label("움직임을 배우기 전에, 몸부터 설계하세요",24,65,25,TEXT);
  button(684,28,112,34,"저장 설계 열기",false);
  action(804,28,88,34,"되돌리기",false,!designUndo.isEmpty());button(900,28,112,34,"기본 몸 복원",false);
  action(1020,28,112,34,"설계 저장",false,designProblem().isEmpty());if(!designStartup)button(1140,28,116,34,"취소 · 돌아가기",false);
  String[] steps={"01  관절 배치","02  뼈 연결","03  근육 설정","04  자세 시험"};
  for(int i=0;i<4;i++)tab(24+i*200,98,188,36,steps[i],designPage==i);
  panel(24,148,788,478);panel(832,98,424,642);
  if(designPage==3)drawDesignPreview();else drawDesignDiagram();
  if(designPage==0)drawDesignJointControls();else if(designPage==1||designPage==2)drawDesignLinkControls();else drawDesignTestControls();
  if(designPage==1||designPage==2)drawDesignConnectionList();else {
    panel(24,642,788,146);label(designPage==0?"설계 방법":"시험에서 확인할 것",44,672,15,TEXT);
    drawFinishChoice(580,650,trainingGoal);
    label(designPage==0?"도면의 점이나 오른쪽 버튼으로 관절을 선택하세요.":"기울기와 넘어진 시간, 실제 접지 발 수를 함께 확인하세요.",44,702,13,MUTED);
    label(designPage==0?"측면·정면에서는 점을 드래그하고, 세 좌표는 슬라이더로 조절합니다.":"자세 시험은 평지에서 진행하며, 학습과 실험실은 선택한 지형을 사용합니다.",44,727,13,MUTED);
    label(designPage==0?"뼈는 길이를 유지하고, 근육은 두 지점 사이의 목표 길이를 바꿉니다.":"몸이 서 있어도 보행에 유리하다는 뜻은 아닙니다. 학습 후 환경 시험으로 비교하세요.",44,756,12,TEAL);
  }
  action(832,754,140,44,"몸 A/B 비교",false,designProblem().isEmpty()&&!labBusy());
  action(984,754,272,44,nf((float)trainingGoal,1,0)+"m 골인까지 학습 시작  →",true,designProblem().isEmpty()&&!labBusy());
  if(labBusy())label("진행 중인 실험실 비교를 마친 뒤 시작할 수 있어요.",852,728,11,CORAL);
  String problem=designProblem();label(fitLab(problem.isEmpty()?designStatus:problem,1232,12),24,824,12,problem.isEmpty()?TEAL:CORAL);
}
PVector designPoint(int index) {
  EvoCore.Vec v=designBody.design.position(index,designBody);
  if(designView==0)return new PVector(418+(float)v.x*115,310-(float)v.y*115);
  if(designView==1)return new PVector(418+(float)v.z*150,310-(float)v.y*115);
  // Orthographic drawing in the simulation camera's right/down basis.
  // Convert world +Y up to screen +Y down, without changing the body itself.
  float cy=cos(DEFAULT_VIEW_YAW),sy=sin(DEFAULT_VIEW_YAW);
  float cp=cos(DEFAULT_VIEW_PITCH),sp=sin(DEFAULT_VIEW_PITCH);
  return new PVector(418+115*(sy*(float)v.x-cy*(float)v.z),
    310+115*(sp*(cy*(float)v.x+sy*(float)v.z)-cp*(float)v.y));
}
void drawDesignDiagram() {
  String[] views={"측면  X·Y","정면  Z·Y","입체 도면"};for(int i=0;i<3;i++)tab(44+i*126,166,116,30,views[i],designView==i);
  rightLabel(designPage==0?"관절 선택 · 위치 편집":designEndpoint==0?"시작 관절을 선택하세요":"끝 관절을 선택하세요",790,186,11,TEAL);
  stroke(#1E2B38);strokeWeight(1);
  for(int x=44;x<800;x+=46)line(x,216,x,580);for(int y=218;y<590;y+=46)line(44,y,792,y);
  BodyDesign d=designBody.design;
  for(int i=0;i<d.connections.size();i++){
    BodyDesign.Connection c=d.connections.get(i);if(c.muscle&&designPage!=2&&i!=designLink)continue;
    PVector a=designPoint(c.a),b=designPoint(c.b);
    stroke(i==designLink?TEAL:c.muscle?CORAL:TEXT,i==designLink?255:c.muscle?95:130);strokeWeight(i==designLink?4:c.muscle?1.5:3);line(a.x,a.y,b.x,b.y);
  }
  for(int i=0;i<12;i++){
    PVector p=designPoint(i);boolean active=i==designJoint,other=designPage!=0&&i==designOther;
    noStroke();fill(active?TEAL:other?CORAL:#ADC0D4);circle(p.x,p.y,active||other?17:11);
    if(active){noFill();stroke(TEAL);strokeWeight(1);circle(p.x,p.y,25);}
    label(nf(i+1,2),p.x+12,p.y-9,11,active?TEAL:MUTED);
  }
  label("밝은 선  뼈     붉은 선  근육     청록 점  선택 관절",44,603,11,MUTED);
  rightLabel(designView==2?"입체 도면에서는 슬라이더로 편집":"점을 드래그하면 두 좌표가 함께 바뀝니다",790,603,11,MUTED);
}
void drawJointButtons(float y,boolean endpoints) {
  for(int i=0;i<12;i++){
    boolean active=i==(endpoints&&designEndpoint==1?designOther:designJoint);
    tab(852+(i%4)*98,y+(i/4)*43,90,35,nf(i+1,2)+" "+(i<4?"몸통":i<8?"무릎":"발"),active);
  }
}
void designSlider(int index,String title,float value,float low,float high,float y,String display) {
  label(title,852,y,12,MUTED);rightLabel(display,1236,y,12,TEXT);
  stroke(LINE);strokeWeight(4);line(852,y+23,1236,y+23);stroke(TEAL);float pos=map(value,low,high,852,1236);line(852,y+23,pos,y+23);
  noStroke();fill(TEXT);circle(pos,y+23,designDrag==index?14:10);
}
void drawDesignJointControls() {
  label("관절 위치",852,132,19,TEXT);drawJointButtons(152,false);
  label(nf(designJoint+1,2)+"  "+designNames[designJoint],852,310,16,TEAL);
  EvoCore.Vec v=designBody.design.joints[designJoint];
  designSlider(0,"앞뒤  X",(float)v.x,-1,1,346,nf((float)(v.x*designBody.length),1,2)+" m");
  designSlider(1,"높이  Y",(float)v.y,-1.25,.25,422,nf((float)(v.y*designBody.height),1,2)+" m");
  designSlider(2,"좌우  Z",(float)v.z,-1,1,498,nf((float)(v.z*designBody.width),1,2)+" m");
  tab(852,566,384,36,"좌우 대칭 편집  "+(designMirror?"ON":"OFF"),designMirror);
  tab(852,610,384,36,"수동 관절 제한  "+(designBody.design.jointLimits?"ON":"OFF"),designBody.design.jointLimits);
  label(designBody.design.mechanicsVersion>=3?"관절의 굽힘 범위와 옆 비틀림을 제한합니다.":"근육 추가 없이 관절이 꺾일 수 있는 범위를 제한합니다.",852,670,12,MUTED);
  label("학습 시작 전에는 현재 실험의 몸이 바뀌지 않습니다.",852,700,11,TEAL);
}
BodyDesign.Connection selectedDesignConnection() {
  return designLink>=0&&designLink<designBody.design.connections.size()?designBody.design.connections.get(designLink):null;
}
void drawDesignLinkControls() {
  label(designPage==1?"뼈 연결":"근육 연결과 구동 범위",852,132,19,TEXT);
  tab(852,151,184,36,"시작  "+nf(designJoint+1,2),designEndpoint==0);tab(1048,151,188,36,"끝  "+nf(designOther+1,2),designEndpoint==1);
  drawJointButtons(207,true);
  button(852,348,184,36,designPage==1?"두 관절을 뼈로 연결":"두 관절을 근육으로 연결",true);
  action(1048,348,188,36,"선택 연결 삭제",false,selectedDesignConnection()!=null);
  BodyDesign.Connection c=selectedDesignConnection();
  if(c==null){label("시작·끝 관절을 정하거나 아래 연결 목록을 선택하세요.",852,419,12,MUTED);return;}
  label(nf(c.a+1,2)+" "+designNames[c.a]+"  ↔  "+nf(c.b+1,2)+" "+designNames[c.b],852,416,13,TEAL);
  double rest=designBody.design.position(c.a,designBody).distance(designBody.design.position(c.b,designBody));
  if(!c.muscle){
    label("설계 길이   "+nf((float)rest,1,2)+" m",852,462,18,TEXT);
    label("뼈는 두 관절 사이의 이 길이를 유지합니다.",852,503,12,MUTED);
    label("관절 위치를 바꾸면 뼈의 길이도 함께 바뀝니다.",852,529,12,MUTED);
    label("몸통–무릎–발의 다리 뼈 8개는 학습에 필요합니다.",852,590,12,CORAL);
    label("삭제했다면 다시 연결한 뒤 학습할 수 있어요.",852,616,12,MUTED);
  }else{
    designSlider(3,"최대 수축",(float)c.contraction,0,.45,452,round((float)c.contraction*100)+" %");
    designSlider(4,"최대 이완",(float)c.extension,0,.3,522,round((float)c.extension*100)+" %");
    designSlider(5,"구동 강도",(float)c.strength,.1,1,592,nf((float)c.strength,1,2));
    label("길이 범위  "+nf((float)(rest*(1-c.contraction)),1,2)+"–"+nf((float)(rest*(1+c.extension)),1,2)+" m",852,661,12,TEAL);
    label("강도는 목표 길이를 유지하는 정도이며 힘(N)이 아닙니다.",852,693,11,MUTED);
    label("실제 수축 타이밍은 보행 유전자와 균형 제어가 정합니다.",852,715,11,MUTED);
  }
}
ArrayList<Integer> designLinks() {
  ArrayList<Integer> indices=new ArrayList<Integer>();for(int i=0;i<designBody.design.connections.size();i++)if(designBody.design.connections.get(i).muscle==(designPage==2))indices.add(i);return indices;
}
void drawDesignConnectionList() {
  panel(24,642,788,146);ArrayList<Integer> links=designLinks();designList=constrain(designList,0,max(0,links.size()-8));
  label((designPage==1?"뼈":"근육")+" 연결  "+links.size()+"개  ·  선택하면 도면에 강조됩니다",44,670,13,TEXT);
  button(652,650,64,26,"이전",false);button(724,650,66,26,"다음",false);
  for(int i=0;i<8&&designList+i<links.size();i++){
    int index=links.get(designList+i);BodyDesign.Connection c=designBody.design.connections.get(index);
    tab(44+(i%4)*188,684+(i/4)*44,178,34,nf(c.a+1,2)+" ↔ "+nf(c.b+1,2)+(c.muscle?"   근육":"   뼈"),index==designLink);
  }
}
void drawDesignPreview() {
  if(designTest==null){label("오른쪽에서 자세 또는 보행 시험을 시작하세요",154,362,20,TEXT);label("편집한 몸에 실제 중력과 접촉을 적용합니다.",225,395,14,MUTED);return;}
  designScene.draw(designTest,null,new EvoCore.Terrain(0),true,false,true);image(designScene.canvas,24,148);
  badge(44,166,184,29,designWalking?"기본 보행 · 평지 시험":"중력 · 자세 시험",BG,TEAL);
  label("드래그  회전  ·  휠  확대",44,607,12,MUTED);
}
void drawDesignTestControls() {
  label("실제로 서고 움직이는지 확인",852,132,19,TEXT);
  action(852,156,184,40,"중력으로 서기",true,designProblem().isEmpty());action(1048,156,188,40,"기본 보행 시험",false,designProblem().isEmpty());
  label("8초 시험 · 학습 없음 · 매번 같은 초기 상태",852,228,12,MUTED);
  if(designTest==null)return;
  label("경과 시간",852,284,12,MUTED);rightLabel(nf(designTestTicks/120.0f,1,1)+" / 8.0 s",1236,284,17,TEXT);
  String[] names={"현재 접지","평균 기울기","넘어진 시간","전진 거리"};
  String[] values={designTest.contactCount+" / 4 발",nf((float)designTest.tiltRmsDegrees(),1,1)+"°",nf((float)designTest.fallenSeconds,1,2)+" s",nf((float)designTest.distance,1,2)+" m"};
  for(int i=0;i<4;i++){label(names[i],852,340+i*65,12,MUTED);rightLabel(values[i],1236,340+i*65,22,i==2&&designTest.fallenSeconds>0?CORAL:TEAL);}
  label(designTest.failed?"물리 불안정 · 설계를 조정해 주세요":designTestTicks>=960?"시험 완료":"시험 진행 중",852,621,16,designTest.failed?CORAL:TEXT);
  label("서기 시험은 근육의 길이 변경을 끈 상태입니다.",852,665,12,MUTED);
  label("기울기·넘어진 시간은 초기 0.8초 이후 측정합니다.",852,690,12,MUTED);
}
void selectDesignJoint(int index) {
  if(designPage==0||designEndpoint==0)designJoint=index;else designOther=index;
  if(designPage==1||designPage==2)designLink=designBody.design.find(designJoint,designOther);
}
void connectDesignJoints() {
  if(designJoint==designOther){designStatus="서로 다른 두 관절을 선택하세요.";return;}
  rememberDesign();int index=designBody.design.find(designJoint,designOther);
  if(index<0){designBody.design.connections.add(new BodyDesign.Connection(designJoint,designOther,designPage==2));designLink=designBody.design.connections.size()-1;}
  else {designLink=index;designBody.design.connections.get(index).muscle=designPage==2;}
  designStatus="연결을 반영했어요. 자세 시험에서 실제 움직임을 확인하세요.";
}
void designerMousePressed() {
  if(designPage==0||designPage==3){if(hit(684,650,42,24)){trainingGoal=max(1,(float)trainingGoal-1);return;}if(hit(734,650,42,24)){trainingGoal=min(20,(float)trainingGoal+1);return;}}
  if(hit(684,28,112,34)){rememberDesign();loadBodyDraft();designLink=-1;designList=0;return;}
  if(hit(804,28,88,34)){undoDesign();return;}
  if(hit(900,28,112,34)){rememberDesign();designBody.design=BodyDesign.standard(designBody);designLink=-1;designStatus="기본 4족 연결로 복원했어요. 되돌리기로 이전 설계를 복구할 수 있습니다.";return;}
  if(hit(1020,28,112,34)){saveBodyDraft();return;}
  if(!designStartup&&hit(1140,28,116,34)){closeDesigner();return;}
  if(hit(832,754,140,44)){if(!labBusy()&&designProblem().isEmpty())compareDesignedBody();return;}
  if(hit(984,754,272,44)){if(!labBusy())startDesignedExperiment();return;}
  for(int i=0;i<4;i++)if(hit(24+i*200,98,188,36)){designPage=i;designLink=-1;designList=0;return;}
  if(designPage<3){
    for(int i=0;i<3;i++)if(hit(44+i*126,166,116,30)){designView=i;return;}
    float y=designPage==0?152:207;
    for(int i=0;i<12;i++)if(hit(852+i%4*98,y+i/4*43,90,35)){selectDesignJoint(i);return;}
    if(hit(44,216,748,370)){
      int preferred=designPage==0||designEndpoint==0?designJoint:designOther;
      PVector selected=designPoint(preferred);float distance=dist(pointerX(),pointerY(),selected.x,selected.y);
      int closest=distance<24?preferred:-1;distance=min(24,distance);
      for(int i=0;i<12;i++){PVector p=designPoint(i);float d=dist(pointerX(),pointerY(),p.x,p.y);if(d<distance-.001){distance=d;closest=i;}}
      if(closest>=0){selectDesignJoint(closest);if(designPage==0&&designView<2){rememberDesign();designDrag=6;}return;}
    }
  }
  if(designPage==0){
    for(int i=0;i<3;i++)if(hit(842,353+i*76,404,34)){rememberDesign();designDrag=i;designerMouseDragged();return;}
    if(hit(852,566,384,36)){designMirror=!designMirror;return;}
    if(hit(852,610,384,36)){rememberDesign();designBody.design.jointLimits=!designBody.design.jointLimits;return;}
  }else if(designPage==1||designPage==2){
    if(hit(852,151,184,36)){designEndpoint=0;return;}if(hit(1048,151,188,36)){designEndpoint=1;return;}
    if(hit(852,348,184,36)){connectDesignJoints();return;}
    if(hit(1048,348,188,36)&&selectedDesignConnection()!=null){rememberDesign();designBody.design.connections.remove(designLink);designLink=-1;return;}
    if(hit(652,650,64,26)){designList=max(0,designList-8);return;}
    if(hit(724,650,66,26)){designList=min(max(0,designLinks().size()-8),designList+8);return;}
    ArrayList<Integer> links=designLinks();
    for(int i=0;i<8&&designList+i<links.size();i++)if(hit(44+i%4*188,684+i/4*44,178,34)){designLink=links.get(designList+i);BodyDesign.Connection c=selectedDesignConnection();designJoint=c.a;designOther=c.b;return;}
    BodyDesign.Connection c=selectedDesignConnection();
    if(c!=null&&c.muscle)for(int i=0;i<3;i++)if(hit(842,459+i*70,404,34)){rememberDesign();designDrag=3+i;designerMouseDragged();return;}
  }else{
    if(hit(852,156,184,40)){beginDesignTest(false);return;}
    if(hit(1048,156,188,40)){beginDesignTest(true);return;}
    if(hit(24,148,788,478))designDrag=7;
  }
}
void designerMouseDragged() {
  float p=constrain((pointerX()-852)/384,0,1);
  EvoCore.Vec v=designBody.design.joints[designJoint];
  if(designDrag>=0&&designDrag<=2){
    if(designDrag==0)v.x=lerp(-1,1,p);if(designDrag==1)v.y=lerp(-1.25,.25,p);if(designDrag==2)v.z=lerp(-1,1,p);
  }else if(designDrag>=3&&designDrag<=5){
    BodyDesign.Connection c=selectedDesignConnection();if(c==null)return;
    if(designDrag==3)c.contraction=.45*(double)p;if(designDrag==4)c.extension=.3*(double)p;if(designDrag==5)c.strength=.1+.9*(double)p;
  }else if(designDrag==6){
    if(designView==0)v.x=constrain((pointerX()-418)/115/(float)designBody.length,-1,1);
    if(designView==1)v.z=constrain((pointerX()-418)/150/(float)designBody.width,-1,1);
    v.y=constrain((310-pointerY())/115/(float)designBody.height,-1.25,.25);
  }else if(designDrag==7)designScene.orbit((mouseX-pmouseX)/uiScale,(mouseY-pmouseY)/uiScale);
  if((designDrag>=0&&designDrag<=2||designDrag==6)&&designMirror){EvoCore.Vec other=designBody.design.joints[designJoint^1];other.x=v.x;other.y=v.y;other.z=-v.z;}
}
