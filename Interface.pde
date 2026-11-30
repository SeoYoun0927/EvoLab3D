// UI and pointer positions share logical coordinates when the window resizes.
final float UI_W=1280, UI_H=840;
float uiScale=1, uiOffsetX=0, uiOffsetY=0;
boolean interactiveHover=false, helpOpen=false;
String hoverHint="";
float draftLength=1.8, draftWidth=1.05, draftHeight=1.15;
int draftTerrain=0;
boolean draftBalance=true;
final float SLIDER_X=44, SLIDER_W=196, SLIDER_Y=362, SLIDER_GAP=57;
void updateUILayout() {
  uiScale=min(width/UI_W,height/UI_H);
  uiOffsetX=(width-UI_W*uiScale)/2;uiOffsetY=(height-UI_H*uiScale)/2;
}
float pointerX() {return (mouseX-uiOffsetX)/uiScale;}
float pointerY() {return (mouseY-uiOffsetY)/uiScale;}
boolean hit(float x,float y,float w,float h) {return pointerX()>=x&&pointerX()<=x+w&&pointerY()>=y&&pointerY()<=y+h;}
boolean settingsDirty() {
  return draftBalance!=balanceEnabled||draftTerrain!=terrain.mode||abs(draftLength-(float)body.length)>.0001||abs(draftWidth-(float)body.width)>.0001||abs(draftHeight-(float)body.height)>.0001;
}
void syncDraft() {draftLength=(float)body.length;draftWidth=(float)body.width;draftHeight=(float)body.height;draftTerrain=terrain.mode;draftBalance=balanceEnabled;}
void applySettings() {
  if(!settingsDirty()) return;
  EvoCore.BodyPlan next=body.copy();next.length=draftLength;next.width=draftWidth;next.height=draftHeight;
  if(next.design!=null&&!next.design.problem(next).isEmpty()){message(next.design.problem(next));return;}
  archiveCurrent();
  body.length=bounded(draftLength,1.3,2.5);body.width=bounded(draftWidth,.7,1.5);body.height=bounded(draftHeight,.8,1.7);
  terrain=new EvoCore.Terrain(draftTerrain);balanceEnabled=draftBalance;newExperiment(false);
  message("설정 적용 완료 · 같은 시드로 새 실험을 시작했어요.");
}
void hint(float x,float y,float w,float h,String value) {if(!helpOpen&&hit(x,y,w,h)) {interactiveHover=true;hoverHint=value;}}
void drawHeader() {
  fill(TEAL);noStroke();rect(24,23,34,34,10);
  stroke(BG);strokeWeight(2.5);line(34,45,40,34);line(40,34,46,45);line(37,41,43,41);noStroke();
  label("EVO LAB",70,45,23,TEXT);label("보행 진화 실험실",204,44,13,MUTED);
  badge(342,28,91,25,"3D SIMULATION",#202C36,MUTED);
  button(548,24,136,34,"몸 설계  E",false);
  button(694,24,128,34,"실험실  L",true);
  button(832,24,112,34,"예시 둘러보기",false);button(952,24,102,34,"결과 열기",false);
  boolean canSave=importedResult||evolution.completedGenerations>0;
  action(1062,24,102,34,"결과 저장",false,canSave);button(1172,24,84,34,"도움말  H",false);
  hint(832,24,112,34,"실제 12세대 학습 결과를 열어 초기 개체와 비교합니다.  [D]");
  hint(1062,24,102,34,canSave?"최고 개체와 학습 기록을 JSON으로 저장합니다.  [S]":"첫 세대 평가가 끝나면 결과를 저장할 수 있어요.");
  stroke(LINE);line(24,77,1256,77);noStroke();
}
void drawControls() {
  panel(24,96,236,188);label("01",44,125,11,TEAL);label("실험 환경",70,125,16,TEXT);label("지형",44,160,12,MUTED);
  String[] names={"평지","경사","언덕"};
  for(int i=0;i<3;i++) tab(44+i*67,174,62,38,names[i],draftTerrain==i);
  toggle(44,236,"균형 피드백",draftBalance);
  hint(44,221,196,30,"몸의 기울기와 접지 상태에 따라 다리를 보정합니다. 변경 후 설정 적용을 누르세요.");
  label("보행 설정은 설정 적용 후 반영돼요.",44,265,11,MUTED);
  panel(24,296,236,292);label("02",44,326,11,TEAL);label("몸 디자인",70,326,16,TEXT);
  slider(0,"길이",draftLength,1.3,2.5,SLIDER_Y);slider(1,"너비",draftWidth,.7,1.5,SLIDER_Y+SLIDER_GAP);slider(2,"높이",draftHeight,.8,1.7,SLIDER_Y+SLIDER_GAP*2);
  boolean dirty=settingsDirty();action(44,526,137,36,dirty?"설정 적용":"설정 적용됨",true,dirty);action(189,526,51,36,"취소",false,dirty);
  hint(44,526,137,36,"지형·몸 치수·균형 설정을 적용하면 현재 학습 기록이 초기화됩니다. 중요한 결과는 먼저 저장하세요.");
  if(dirty) {fill(CORAL);circle(237,320,6);}
  panel(24,600,236,200);label("03",44,629,11,TEAL);label("화면 표시",70,629,16,TEXT);
  toggle(44,661,"근육 움직임",showMuscles);toggle(44,699,"바닥 접촉",showContacts);toggle(44,737,"카메라 따라가기",world.follow);
  label("표시 설정은 학습에 영향을 주지 않아요.",44,781,10,MUTED);
}
void drawViewportLabels(EvoCore.Creature c) {
  String[] modes={"진화 실험","최고 개체","처음과 비교","균형 비교"};
  for(int i=0;i<4;i++) tab(284+i*136,98,128,36,modes[i],mode==i);
  String state=paused?"일시정지":mode==0?"학습 중":"재생 중";
  fill(paused?CORAL:TEAL);circle(1100,116,6);
  rightLabel(state+"  ·  "+(importedResult?"저장된 결과":nf(evolution.generation,3)+" 세대"),1256,121,12,MUTED);
  noFill();stroke(LINE);rect(VIEW_X,VIEW_Y,VIEW_W,VIEW_H);noStroke();
  fill(BG,220);rect(300,164,184,50,8);label(mode==0?(evolution.completedGenerations==0?"기본 보행 개체":"이전 세대 우승 개체"):mode==1?(timelineOverride==null?"최고 기록의 개체":timelineOverride.generation+"세대 우승 개체"):mode==4?"선택한 두 실험 A / B":mode==3?"같은 개체, 보정 ON / OFF":"같은 조건, 다른 움직임",314,185,13,TEXT);
  label(new String[]{"평지","경사","언덕"}[terrain.mode]+(naturalGait?(freeGait?"  /  자유 탐색":"  /  4박 보행"):"  /  이전 보행"),314,203,11,MUTED);
  if(mode>=2) {fill(BG,220);rect(300,222,184,29,7);fill(TEAL);circle(314,237,6);label(mode==4?"기록 A":mode==3?"보정 ON":"최고 개체",324,241,11,TEXT);fill(#91B5FF);circle(399,237,6);label(mode==4?"기록 B":mode==3?"보정 OFF":"초기 개체",409,241,11,TEXT);}
  drawBalanceSensors(c);
  if(mode==3) {
    button(852,98,128,36,"옆에서 밀기  B",false);
    hint(852,98,128,36,"동일한 개체에 같은 옆 방향 충격을 줍니다. 처음부터 버튼으로 비교를 초기화할 수 있어요.");
  }
  if(paused) badge(711,164,118,28,"일시정지",#302D2C,CORAL);
  button(1154,164,86,29,"시점 복원",false);hint(1154,164,86,29,"카메라 회전·확대와 따라가기를 기본값으로 되돌립니다.  [R]");
  label("드래그로 회전  ·  휠로 확대",302,526,11,MUTED);
  if(c.failed) badge(622,491,296,29,"개체 평가 종료 · 다음 실험을 기다리는 중",BG,CORAL);
}
void drawTransport() {
  panel(284,550,972,50);button(294,558,120,34,paused?"재생  /  계속":"일시정지",true);label("속도",434,579,11,MUTED);
  for(int i=0;i<3;i++) tab(471+i*51,558,45,34,speeds[i]+"×",speedIndex==i);
  float t=(float)(mode==0?evolution.elapsed:replayElapsed), duration=(float)episodeDuration();
  label(mode==0?"세대 평가":"개체 재생",651,573,11,MUTED);fill(LINE);rect(651,583,355,3,2);fill(TEAL);rect(651,583,355*constrain(t/duration,0,1),3,2);
  rightLabel(nf(t,1,1)+" / "+nf(duration,1,0)+" s",1006,573,11,TEXT);
  button(1032,558,104,34,"처음부터",false);button(1144,558,102,34,"새 실험",false);
  hint(294,558,120,34,"실험 또는 재생을 일시정지 / 계속합니다.  [SPACE]");hint(471,558,147,34,"요청 배속입니다. 실제 진행 속도는 컴퓨터 성능에 따라 달라질 수 있어요.");
  hint(1032,558,104,34,mode==0?"같은 시드와 설정으로 실험을 다시 시작합니다.":"현재 개체의 움직임을 처음부터 재생합니다.");
  hint(1144,558,102,34,"현재 설정에서 새로운 초기 개체로 실험을 시작합니다. 학습 기록은 초기화됩니다.  [N]");
}
void drawBalanceSensors(EvoCore.Creature c) {
  fill(BG,220);rect(1024,209,216,106,8);
  label("균형 센서",1038,231,12,TEXT);
  rightLabel(c.balanceEnabled?"보정 ON":"보정 OFF",1226,231,11,c.balanceEnabled?TEAL:MUTED);
  label("앞뒤  "+nf((float)Math.toDegrees(c.pitch),1,1)+"°",1038,255,11,MUTED);
  rightLabel("좌우  "+nf((float)Math.toDegrees(c.roll),1,1)+"°",1226,255,11,MUTED);
  label("접지 "+c.contactCount+" / 4",1038,279,11,MUTED);
  for(int i=0;i<4;i++) {fill(c.footContact[i]?TEAL:LINE);circle(1168+i*17,275,7);}
  label("보정량",1038,300,10,MUTED);fill(LINE);rect(1082,294,144,4,2);
  fill(TEAL);rect(1082,294,144*constrain((float)c.balanceActivity,0,1),4,2);
}
void drawMetrics(EvoCore.Creature c) {
  if(mode==4) {
    metric(284,614,314,"기록 A · 전진 거리",nf((float)replay.distance,1,2)+" m",strategyName(compareA.config)+" · "+goalNames[compareA.config.objective],TEAL);
    metric(613,614,314,"기록 B · 전진 거리",nf((float)reference.distance,1,2)+" m",strategyName(compareB.config)+" · "+goalNames[compareB.config.objective],#91B5FF);
    metric(942,614,314,"평균 기울기 · A / B",nf((float)replay.tiltRmsDegrees(),1,1)+"° / "+nf((float)reference.tiltRmsDegrees(),1,1)+"°","같은 몸·지형·목표 · 동일한 시작 조건",TEXT);return;
  }
  if(mode==3) {
    metric(284,614,314,"보정 ON · 전진 거리",nf((float)replay.distance,1,2)+" m","쓰러진 시간  "+nf((float)replay.fallenSeconds,1,2)+" s",TEAL);
    metric(613,614,314,"보정 OFF · 전진 거리",nf((float)reference.distance,1,2)+" m","쓰러진 시간  "+nf((float)reference.fallenSeconds,1,2)+" s",#91B5FF);
    metric(942,614,314,"평균 기울기 · ON / OFF",nf((float)replay.tiltRmsDegrees(),1,1)+"° / "+nf((float)reference.tiltRmsDegrees(),1,1)+"°","안정화 이후 RMS · 작을수록 덜 기울어짐",TEXT);
    return;
  }
  boolean hasRecord=importedResult||evolution.completedGenerations>0;double record=timelineOverride!=null?timelineOverride.score:importedResult?importedScore:evolution.bestScore;
  metric(284,614,314,timelineOverride==null?"역대 최고 점수":"선택 세대 점수",hasRecord?nf((float)record,1,2):"평가 중",naturalGait?goalNames[objective]+" · 미끄러짐·흔들림·접지 반영":"거리 · 동작 비용 · 이탈 · 안정성",TEAL);
  metric(613,614,314,"현재 전진 거리",nf((float)c.distance,1,2)+" m","현재 표시 개체 / 안정화 이후 측정",TEXT);
  int count=importedResult?importedBest.size():evolution.completedGenerations;
  metric(942,614,314,"평가 완료",str(count)+" 세대",importedResult?"저장된 실험 기록":"세대당 24개체 · 동일한 평가 시간",TEXT);
}
void drawHistory() {
  panel(284,712,972,88);label("학습 기록",302,740,15,TEXT);fill(TEAL);circle(305,760,5);label("누적 최고",315,764,10,MUTED);fill(CORAL);circle(305,780,5);label("세대 평균",315,784,10,MUTED);
  ArrayList<Double> best=importedResult?importedBest:evolution.bestHistory, mean=importedResult?importedMean:evolution.meanHistory;
  if(best.isEmpty()) {label("첫 세대를 평가하고 있어요",522,748,14,TEXT);label("평가가 끝나면 최고 점수와 평균 점수의 변화가 표시됩니다.",522,772,12,MUTED);return;}
  float lo=0,hi=.2;
  for(Double v:best) {lo=min(lo,v.floatValue());hi=max(hi,v.floatValue());}for(Double v:mean) {lo=min(lo,v.floatValue());hi=max(hi,v.floatValue());}
  float span=max(.1,hi-lo);lo-=span*.1;hi+=span*.1;int start=max(0,best.size()-70);float gx=462,gy=727,gw=770,gh=48;
  for(int i=0;i<3;i++) {float y=gy+i*gh/2;stroke(LINE);line(gx,y,gx+gw,y);noStroke();rightLabel(nf(lerp(hi,lo,i/2.0),1,1),449,y+4,10,MUTED);}
  plotHistory(mean,start,gx,gy,gw,gh,lo,hi,CORAL);plotHistory(best,start,gx,gy,gw,gh,lo,hi,TEAL);
  label(str(start+1)+"세대",gx,792,10,MUTED);rightLabel(str(best.size())+"세대",gx+gw,792,10,MUTED);
  if(!helpOpen&&hit(gx,gy,gw,gh)) {
    int index=constrain(round(map(pointerX(),gx,gx+gw,start,best.size()-1)),start,best.size()-1);float x=gx+(index-start)*gw/max(1,best.size()-start-1);
    stroke(MUTED);line(x,gy,x,gy+gh);noStroke();hoverHint=(index+1)+"세대  ·  누적 최고 "+nf(best.get(index).floatValue(),1,2)+"  ·  세대 평균 "+nf(mean.get(index).floatValue(),1,2);
  }
}
void plotHistory(ArrayList<Double> values,int start,float x,float y,float w,float h,float low,float high,int tint) {
  noFill();stroke(tint);strokeWeight(1.8);beginShape();for(int i=start;i<values.size();i++) vertex(x+(i-start)*w/max(1,values.size()-start-1),map(values.get(i).floatValue(),low,high,y+h,y));endShape();noStroke();
  if(!values.isEmpty()) {fill(tint);circle(x+(values.size()-1-start)*w/max(1,values.size()-start-1),map(values.get(values.size()-1).floatValue(),low,high,y+h,y),4);}
}
void drawFooter() {
  label("EVO LAB  /  "+nf(frameRate,1,0)+" FPS",24,824,10,MUTED);
  String status=hoverHint.length()>0?hoverHint:millis()<toastUntil?toast:"SPACE  재생 / 정지     1 · 2 · 3 · 4  모드 전환     H  도움말";
  rightLabel(status,1256,824,11,hoverHint.length()>0?TEXT:millis()<toastUntil?TEAL:MUTED);
}
void drawHelp() {
  fill(BG,225);rect(0,0,UI_W,UI_H);panel(338,184,604,464);label("EVO LAB 사용 가이드",370,231,25,TEXT);label("만들고, 관찰하고, 비교하세요.",370,260,14,MUTED);button(844,208,66,32,"닫기",false);
  String[] titles={"01  환경과 몸 설정","02  진화 실험 관찰","03  최고 개체 비교"};String[] descriptions={"지형과 치수를 고른 뒤 설정 적용을 누르세요.","24개체를 평가하며 세대마다 한 개체를 계속 보여줍니다.","처음과 비교에서 초기 개체와 최고 개체를 함께 봅니다."};
  for(int i=0;i<3;i++) {label(titles[i],370,307+i*58,15,TEAL);label(descriptions[i],370,330+i*58,13,TEXT);}
  stroke(LINE);line(370,468,910,468);noStroke();label("SPACE   재생 / 정지",370,502,13,TEXT);label("1 / 2 / 3 / 4   모드 전환",654,502,13,TEXT);
  label("드래그   카메라 회전",370,531,13,TEXT);label("휠   확대 / 축소",654,531,13,TEXT);label("R   시점 복원     B   비교 중 밀기",370,560,13,TEXT);label("S   저장     O   열기     P   캡처",654,560,13,TEXT);
  label("E   몸 설계     L   실험실 · 환경 시험, 적응 학습, 세대별 재생, CSV",370,606,12,MUTED);
}
void mousePressed() {
  updateUILayout();if(designOpen){designerMousePressed();return;}if(labOpen) {labMousePressed();return;}if(helpOpen) {if(hit(844,208,66,32)) helpOpen=false;return;}
  if(hit(548,24,136,34)){openDesigner(false);return;}
  for(int i=0;i<4;i++) if(hit(284+i*136,98,128,36)) {changeMode(i);return;}
  if(hit(44,221,196,30)) {draftBalance=!draftBalance;return;}
  if(mode==3 && hit(852,98,128,36)) {pushComparison();return;}
  for(int i=0;i<3;i++) {if(hit(44+i*67,174,62,38)) {draftTerrain=i;return;}if(hit(471+i*51,558,45,34)) {speedIndex=i;return;}
    if(hit(SLIDER_X-5,SLIDER_Y+i*SLIDER_GAP+8,SLIDER_W+10,32)) {sliderDrag=i;adjustSlider();return;}
  }
  if(hit(694,24,128,34)) {openLab();return;}
  if(hit(832,24,112,34)) {loadResult(new File(dataPath("example_result.json")));return;}if(hit(952,24,102,34)) {openResult();return;}
  if(hit(1062,24,102,34)) {if(importedResult||evolution.completedGenerations>0) saveResult();return;}if(hit(1172,24,84,34)) {helpOpen=true;return;}
  if(hit(44,526,137,36)) {applySettings();return;}if(hit(189,526,51,36)) {syncDraft();return;}
  if(hit(44,646,196,30)) {showMuscles=!showMuscles;return;}if(hit(44,684,196,30)) {showContacts=!showContacts;return;}if(hit(44,722,196,30)) {world.follow=!world.follow;return;}
  if(hit(1154,164,86,29)) {world.resetCamera();return;}if(hit(294,558,120,34)) {paused=!paused;return;}
  if(hit(1032,558,104,34)) {if(mode==0) newExperiment(false);else restartReplay();accumulator=0;return;}
  if(hit(1144,558,102,34)) {newExperiment(true);message("새로운 초기 개체로 실험을 시작했어요.");return;}
  rotating=hit(VIEW_X,VIEW_Y,VIEW_W,VIEW_H);
}
void mouseDragged() {if(designOpen){designerMouseDragged();return;}if(labOpen) {labMouseDragged();return;}if(helpOpen) return;if(sliderDrag>=0) adjustSlider();else if(rotating) world.orbit((mouseX-pmouseX)/uiScale,(mouseY-pmouseY)/uiScale);}
void mouseReleased() {rotating=false;sliderDrag=-1;labDrag=-1;designDrag=-1;}
void adjustSlider() {
  float p=constrain((pointerX()-SLIDER_X)/SLIDER_W,0,1);
  if(sliderDrag==0) draftLength=lerp(1.3,2.5,p);if(sliderDrag==1) draftWidth=lerp(.7,1.5,p);if(sliderDrag==2) draftHeight=lerp(.8,1.7,p);
}
void mouseWheel(MouseEvent event) {if(designOpen){if(designPage==3&&hit(24,148,788,478))designScene.zoomBy(event.getCount());return;}if(labOpen) {labListOffset=constrain(labListOffset+(int)event.getCount(),0,max(0,labRecords.size()-7));return;}if(!helpOpen&&hit(VIEW_X,VIEW_Y,VIEW_W,VIEW_H)) world.zoomBy(event.getCount());}
void label(String s,float x,float y,float size,int c) {textFont(uiFont);textSize(size);textAlign(LEFT,BASELINE);fill(c);noStroke();text(s,x,y);}
void rightLabel(String s,float x,float y,float size,int c) {textFont(uiFont);textSize(size);textAlign(RIGHT,BASELINE);fill(c);noStroke();text(s,x,y);textAlign(LEFT,BASELINE);}
void panel(float x,float y,float w,float h) {stroke(LINE);strokeWeight(1);fill(PANEL);rect(x,y,w,h,12);noStroke();}
void badge(float x,float y,float w,float h,String s,int bg,int fg) {noStroke();fill(bg);rect(x,y,w,h,7);textFont(uiFont);textSize(10);textAlign(CENTER,CENTER);fill(fg);text(s,x+w/2,y+h/2-1);textAlign(LEFT,BASELINE);}
void button(float x,float y,float w,float h,String s,boolean primary) {action(x,y,w,h,s,primary,true);}
void action(float x,float y,float w,float h,String s,boolean primary,boolean enabled) {
  boolean over=enabled&&!helpOpen&&hit(x,y,w,h);if(over) interactiveHover=true;
  stroke(enabled?(primary?TEAL:over?#647488:LINE):LINE);strokeWeight(1);fill(!enabled?#1B242E:primary?(over?#ACF3D7:TEAL):over?#2C3A49:#1D2835);rect(x,y,w,h,7);
  textFont(uiFont);textSize(12);textAlign(CENTER,CENTER);fill(!enabled?#708093:primary?BG:TEXT);text(s,x+w/2,y+h/2-1);textAlign(LEFT,BASELINE);noStroke();
}
void tab(float x,float y,float w,float h,String s,boolean active) {
  boolean over=!helpOpen&&hit(x,y,w,h);if(over) interactiveHover=true;fill(active?#253D38:over?#283541:#18222D);stroke(active?#4C806E:LINE);strokeWeight(1);rect(x,y,w,h,7);noStroke();
  textFont(uiFont);textSize(12);textAlign(CENTER,CENTER);fill(active?TEAL:MUTED);text(s,x+w/2,y+h/2-1);textAlign(LEFT,BASELINE);
}
void slider(int id,String name,float value,float low,float high,float y) {
  label(name,SLIDER_X,y,13,TEXT);rightLabel(nf(value,1,2)+" m",240,y,12,TEXT);float pos=map(constrain(value,low,high),low,high,SLIDER_X,SLIDER_X+SLIDER_W);
  stroke(LINE);strokeWeight(4);line(SLIDER_X,y+23,SLIDER_X+SLIDER_W,y+23);stroke(TEAL);line(SLIDER_X,y+23,pos,y+23);noStroke();
  if(sliderDrag==id) {fill(TEAL,35);circle(pos,y+23,24);}fill(TEXT);circle(pos,y+23,12);
  hint(SLIDER_X-5,y+8,SLIDER_W+10,32,"몸 "+name+" · "+nf(low,1,1)+"–"+nf(high,1,1)+" m  /  변경 후 설정 적용을 누르세요.");
}
void toggle(float x,float y,String title,boolean on) {
  label(title,x,y+4,12,TEXT);fill(on?#345C4E:#34404D);rect(x+162,y-10,34,20,10);fill(on?TEAL:MUTED);circle(x+162+(on?24:10),y,14);
  if(!helpOpen&&hit(x,y-15,196,30)) interactiveHover=true;
}
void metric(float x,float y,float w,String title,String value,String sub,int tint) {
  panel(x,y,w,84);label(title,x+17,y+22,12,MUTED);label(value,x+17,y+53,27,tint);label(sub,x+17,y+72,10,MUTED);
}
