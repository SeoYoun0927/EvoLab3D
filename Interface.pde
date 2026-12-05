boolean recentStatsVisible=true;
// UI and pointer positions share logical coordinates when the window resizes.
final float UI_W=1280, UI_H=840;
float uiScale=1, uiOffsetX=0, uiOffsetY=0;
boolean interactiveHover=false, helpOpen=false;
String hoverHint="";
int draftTerrain=0;
boolean draftBalance=true;
double draftFinish=5;
void updateUILayout() {
  uiScale=min(width/UI_W,height/UI_H);
  uiOffsetX=(width-UI_W*uiScale)/2;uiOffsetY=(height-UI_H*uiScale)/2;
}
float pointerX() {return (mouseX-uiOffsetX)/uiScale;}
float pointerY() {return (mouseY-uiOffsetY)/uiScale;}
boolean hit(float x,float y,float w,float h) {return pointerX()>=x&&pointerX()<=x+w&&pointerY()>=y&&pointerY()<=y+h;}
boolean settingsDirty() {
  return draftFinish!=trainingGoal||draftBalance!=balanceEnabled||draftTerrain!=terrain.mode;
}
void syncDraft() {draftFinish=trainingGoal;draftTerrain=terrain.mode;draftBalance=balanceEnabled;}
void applySettings() {
  if(!settingsDirty()) return;
  archiveCurrent();
  terrain=new EvoCore.Terrain(draftTerrain);balanceEnabled=draftBalance;trainingGoal=draftFinish;newExperiment(false);
  message("설정 적용 완료 · 같은 시드로 새 실험을 시작했어요.");
}
void hint(float x,float y,float w,float h,String value) {if(!helpOpen&&hit(x,y,w,h)) {interactiveHover=true;hoverHint=value;}}
void drawHeader() {
  fill(TEAL);noStroke();rect(24,23,34,34,10);
  stroke(BG);strokeWeight(2.5);line(34,45,40,34);line(40,34,46,45);line(37,41,43,41);noStroke();
  label("EVO LAB",70,45,23,TEXT);label("보행 진화 실험실",204,44,13,MUTED);
  label("결과 자동 기록",680,44,11,MUTED);
  button(832,24,136,34,"몸 설계  E",false);
  button(980,24,176,34,"실험실 · 기록  L",false);
  button(1172,24,84,34,"도움말  H",false);
  stroke(LINE);line(24,77,1256,77);noStroke();
}
void drawControls() {
  panel(24,96,236,316);label("01",44,125,11,TEAL);label("실험 환경",70,125,16,TEXT);label("지형",44,160,12,MUTED);
  String[] names={"평지","경사","언덕"};
  for(int i=0;i<3;i++) tab(44+i*67,174,62,38,names[i],draftTerrain==i);
  toggle(44,236,"균형 피드백",draftBalance);
  hint(44,221,196,30,"몸의 기울기와 접지 상태에 따라 다리를 보정합니다. 변경 후 설정 적용을 누르세요.");
  drawFinishChoice(44,252,draftFinish);
  label("변경한 환경은 새 학습에 적용됩니다.",44,311,11,MUTED);
  boolean dirty=settingsDirty();action(44,342,137,36,"적용 후 새 학습",true,dirty);action(189,342,51,36,"취소",false,dirty);
  hint(44,342,137,36,"현재 기록을 보관하고 선택한 지형·균형·목표로 새 학습을 시작합니다.");
  panel(24,428,236,160);label("02",44,457,11,TEAL);label("현재 몸",70,457,16,TEXT);
  label("길이 / 너비 / 높이",44,486,11,MUTED);
  label(nf((float)body.length,1,2)+" / "+nf((float)body.width,1,2)+" / "+nf((float)body.height,1,2)+" m",44,510,13,TEXT);
  int muscles=0;for(EvoCore.Link link:evolution.population[0].links)if(link.muscle)muscles++;
  if(body.design!=null){muscles=0;for(BodyDesign.Connection c:body.design.connections)if(c.muscle)muscles++;}
  label("구동 근육  "+muscles+"개",44,539,13,TEAL);
  label("관절·근육은 몸 설계, 치수는 실험실에서",44,566,10,MUTED);
  panel(24,600,236,200);label("03",44,629,11,TEAL);label("화면 표시",70,629,16,TEXT);
  toggle(44,661,"근육 움직임",showMuscles);toggle(44,699,"바닥 접촉",showContacts);toggle(44,737,"카메라 따라가기",world.follow);
  label("표시 설정은 학습에 영향을 주지 않아요.",44,781,10,MUTED);
}
void drawViewportLabels(EvoCore.Creature c) {
  String[] modes={"진화 실험","최고 개체","처음과 비교","균형 비교"};
  for(int i=0;i<4;i++) tab(284+i*136,98,128,36,modes[i],mode==i);
  String state=mode==0&&evolution.goalReached?(autoRepeat?"골인 · 다음 시도 대기":"골인 · 학습 정지"):paused?"일시정지":mode==0?"학습 중":"재생 중";
  fill(paused?CORAL:TEAL);circle(1100,116,6);
  rightLabel(state+"  ·  "+(importedResult?"저장된 결과":nf(evolution.generation,3)+" 세대"),1256,121,12,MUTED);
  noFill();stroke(LINE);rect(VIEW_X,VIEW_Y,VIEW_W,VIEW_H);noStroke();
  fill(BG,220);rect(300,164,184,50,8);label(mode==0?(evolution.goalDistance>0?(evolution.goalReached?"골인한 개체":"현재 관찰 개체"):(evolution.completedGenerations==0?"기본 보행 개체":"이전 세대 우승 개체")):mode==1?(timelineOverride==null?"최고 기록의 개체":timelineOverride.generation+"세대 우승 개체"):mode==4?"선택한 두 실험 A / B":mode==3?"같은 개체, 보정 ON / OFF":"같은 조건, 다른 움직임",314,185,13,TEXT);
  label(new String[]{"평지","경사","언덕","커스텀"}[terrain.mode]+(naturalGait?(freeGait?"  /  자유 탐색":"  /  4박 보행"):"  /  이전 보행"),314,203,11,MUTED);
  if(mode>=2) {fill(BG,220);rect(300,222,184,29,7);fill(TEAL);circle(314,237,6);label(mode==4?"기록 A":mode==3?"보정 ON":"최고 개체",324,241,11,TEXT);fill(#91B5FF);circle(399,237,6);label(mode==4?"기록 B":mode==3?"보정 OFF":"초기 개체",409,241,11,TEXT);}
  if(mode!=3)tab(852,98,176,36,"골인 후 반복  "+(autoRepeat?"ON":"OFF"),autoRepeat);
  drawBalanceSensors(c);
  if(mode==3) {
    button(852,98,128,36,"옆에서 밀기  B",false);
    hint(852,98,128,36,"동일한 개체에 같은 옆 방향 충격을 줍니다. 다시 재생으로 비교를 초기화할 수 있어요.");
  }
  if(activeFinishDistance()>0)badge(501,164,430,28,(mode==0&&evolution.goalReached?(autoRepeat?(paused?"골인 · 반복 일시정지":"골인! 곧 다음 시도"):"골인! 학습 정지"):paused?"일시정지":mode==0?"골인까지 학습":"골인 기록 재생")+" · 목표 "+nf((float)activeFinishDistance(),1,0)+"m",#253D38,TEAL);
  else if(paused) badge(711,164,118,28,"일시정지",#302D2C,CORAL);
  if(mode==0&&evolution.goalDistance>0){
    boolean maximum=evolution.goalDistance>=EvoCore.Evolution.MAX_TRAINING_GOAL;
    String progress=maximum?"최대 목표 20m · 안정 보행 유지":"안정 골인 "+evolution.stableGoalCompletions()+" / 3 · 다음 목표 "+nf((float)Math.min(20,evolution.goalDistance+1),1,0)+"m";
    badge(501,198,430,24,progress,BG,MUTED);
    hint(501,198,430,24,"3회 연속 골인 + 넘어짐 0초 + 몸통 기울기 RMS 8° 이하. 불안정한 골인이나 시간 초과 시 횟수 초기화. 반복 ON일 때 다음 목표로 진행합니다.");
  }
  button(1154,164,86,29,"시점 복원",false);hint(1154,164,86,29,"카메라 회전·확대와 따라가기를 기본값으로 되돌립니다.  [R]");
  if(c.objective==EvoCore.ROUTE_OBJECTIVE){
    fill(BG,220);rect(501,228,430,43,7);
    label("중심선 이탈  "+nf((float)Math.abs(c.routeError()),1,2)+"m   ·   누적 RMS  "+nf((float)c.routeRms(),1,2)+"m",513,245,11,TEAL);
    label("최대 "+nf((float)c.routeMaxError(),1,2)+"m   ·   소요 "+nf((float)c.time,1,1)+"초"+(c.routeMaxError()>EvoCore.ROUTE_MAX_ERROR?" · 경로 이탈":""),513,262,11,c.routeMaxError()>EvoCore.ROUTE_MAX_ERROR?CORAL:MUTED);
    hint(501,228,430,43,"몸통 중심 기준: 전체 경로 최대 이탈 0.50m, RMS 0.25m, 골인 순간 0.35m 이내. 유효 골인 중 빠른 도착을 선택합니다. 선은 평가용이며 몸을 강제로 옮기지 않습니다.");
  }
  label("노브/드래그로 회전  ·  휠로 확대",302,526,11,MUTED);
  if(c.failed) badge(622,491,296,29,"개체 평가 종료 · 다음 실험을 기다리는 중",BG,CORAL);
}
void drawTransport() {
  panel(284,550,972,50);button(294,558,120,34,mode==0&&evolution.goalReached&&!autoRepeat?"완주 재생":paused?"재생  /  계속":"일시정지",true);label("속도",434,579,11,MUTED);
  for(int i=0;i<3;i++) tab(471+i*51,558,45,34,speeds[i]+"×",speedIndex==i);
  float t=(float)(mode==0?evolution.elapsed:replayElapsed), duration=(float)episodeDuration();
  label(mode==0?(evolution.goalDistance>0?"이번 시도":"세대 평가"):"개체 재생",651,573,11,MUTED);fill(LINE);rect(651,583,355,3,2);fill(TEAL);rect(651,583,355*constrain(t/duration,0,1),3,2);
  rightLabel(nf(t,1,1)+" / "+nf(duration,1,0)+" s",1006,573,11,TEXT);
  button(1144,558,102,34,mode==0?"새 학습":"다시 재생",false);
  hint(294,558,120,34,"실험 또는 재생을 일시정지 / 계속합니다.  [SPACE]");hint(471,558,147,34,"요청 배속입니다. 실제 진행 속도는 컴퓨터 성능에 따라 달라질 수 있어요.");
  hint(1144,558,102,34,mode==0?"이전 결과를 기록하고 새 초기 개체로 학습합니다.  [N]":"선택한 결과를 처음부터 다시 재생합니다.");
}
void drawBalanceSensors(EvoCore.Creature c) {
  fill(BG,220);rect(1024,209,216,192,8);
  label("균형 센서",1038,231,12,TEXT);
  rightLabel(c.balanceEnabled?"보정 ON":"보정 OFF",1226,231,11,c.balanceEnabled?TEAL:MUTED);
  label("앞뒤  "+nf((float)Math.toDegrees(c.pitch),1,1)+"°",1038,255,11,MUTED);
  rightLabel("좌우  "+nf((float)Math.toDegrees(c.roll),1,1)+"°",1226,255,11,MUTED);
  label("접지 "+c.contactCount+" / 4",1038,279,11,MUTED);
  for(int i=0;i<4;i++) {fill(c.footContact[i]?TEAL:LINE);circle(1168+i*17,275,7);}
  label("보정량",1038,300,10,MUTED);fill(LINE);rect(1082,294,144,4,2);
  fill(TEAL);rect(1082,294,144*constrain((float)c.balanceActivity,0,1),4,2);
  label(c.time<.6?"보행 주기 · 준비 중":"보행 주기 · 제어값",1038,322,10,MUTED);
  String[] feet={"앞 왼발","앞 오른발","뒤 왼발","뒤 오른발"};
  for(int i=0;i<4;i++){
    float cycle=(float)c.gaitCycle(i);
    boolean support=c.naturalGait?(c.time<.6||c.stance[i]):sin(TWO_PI*cycle)<=0;
    drawGaitCycle(1054+i*48,342,10,cycle,support,feet[i]);
  }
  label("근육",1038,389,10,MUTED);
  int[] muscleStates={-1,0,1};String[] muscleNames={"이완","중립","수축"};
  for(int i=0;i<3;i++){
    float x=1074+i*52;
    fill(muscleActivationColor(muscleStates[i]));rect(x,381,9,9,2);
    label(muscleNames[i],x+13,389,10,TEXT);
  }
  hint(1024,309,216,65,"원호는 각 다리의 제어 주기입니다. 청록은 디딤 명령, 주황은 들기 명령이며 실제 접지는 위의 점으로 확인합니다.");
  hint(1034,375,198,23,"근육의 목표 길이 기준입니다. 설계 길이보다 1% 넘게 길면 파랑(이완), 1% 넘게 짧으면 주황(수축), 그 사이는 회색(중립)입니다. 실제 힘이나 에너지는 아닙니다.");
}
void drawMetrics(EvoCore.Creature c) {
  if(mode==4) {
    metric(284,614,314,"기록 A · 전진 거리",nf((float)(replay.goalDistance()>0?replay.goalProgress():replay.distance),1,2)+" m",strategyName(compareA.config)+" · "+goalNames[compareA.config.objective],TEAL);
    metric(613,614,314,"기록 B · 전진 거리",nf((float)(reference.goalDistance()>0?reference.goalProgress():reference.distance),1,2)+" m",strategyName(compareB.config)+" · "+goalNames[compareB.config.objective],#91B5FF);
    metric(942,614,314,"평균 기울기 · A / B",nf((float)replay.tiltRmsDegrees(),1,1)+"° / "+nf((float)reference.tiltRmsDegrees(),1,1)+"°","같은 몸·지형·목표 · 동일한 시작 조건",TEXT);return;
  }
  if(mode==3) {
    metric(284,614,314,"보정 ON · 전진 거리",nf((float)replay.distance,1,2)+" m","쓰러진 시간  "+nf((float)replay.fallenSeconds,1,2)+" s",TEAL);
    metric(613,614,314,"보정 OFF · 전진 거리",nf((float)reference.distance,1,2)+" m","쓰러진 시간  "+nf((float)reference.fallenSeconds,1,2)+" s",#91B5FF);
    metric(942,614,314,"평균 기울기 · ON / OFF",nf((float)replay.tiltRmsDegrees(),1,1)+"° / "+nf((float)reference.tiltRmsDegrees(),1,1)+"°","안정화 이후 RMS · 작을수록 덜 기울어짐",TEXT);
    return;
  }
  boolean hasRecord=importedResult||evolution.completedGenerations>0;double record=timelineOverride!=null?timelineOverride.score:importedResult?importedScore:evolution.bestScore;
  metric(284,614,314,timelineOverride==null?(activeFinishDistance()>0?"선택 개체 점수":"역대 최고 점수"):"선택 세대 점수",hasRecord?nf((float)record,1,2):"평가 중",objective==EvoCore.ROUTE_OBJECTIVE?"중심선 누적 이탈 · 도착 시간 · 안정성":naturalGait?goalNames[objective]+" · 미끄러짐·흔들림·접지 반영":"거리 · 동작 비용 · 이탈 · 안정성",TEAL);
  metric(613,614,314,"현재 전진 거리",nf((float)(activeFinishDistance()>0?c.goalProgress():c.distance),1,2)+" m",activeFinishDistance()>0?"출발선 기준 몸통 중심의 이동":"현재 표시 개체 / 안정화 이후 측정",TEXT);
  int count=importedResult?importedBest.size():evolution.completedGenerations;
  if(activeFinishDistance()>0)metric(942,614,314,c.arrived?"골인 완료":"골인까지 남은 거리",nf((float)Math.max(0,activeFinishDistance()-c.goalProgress()),1,2)+" m","목표 "+nf((float)activeFinishDistance(),1,0)+"m · "+count+"세대 평가 · "+(mode==0?"관찰 개체 표시":"기록 재생"),TEAL);
  else metric(942,614,314,"평가 완료",str(count)+" 세대",importedResult?"저장된 실험 기록":"세대당 24개체 · 동일한 평가 시간",TEXT);
}
void drawHistory() {
  if(mode==4&&LabCore.bodyComparable(compareA,compareB)){drawBodyPairMetrics();return;}
  if(activeFinishDistance()>0&&recentStatsVisible){drawRecentStats();return;}
  panel(284,712,972,88);if(activeFinishDistance()>0)button(302,716,132,22,"최근 10회 지표",false);else label("학습 기록",302,740,15,TEXT);fill(TEAL);circle(305,760,5);label(activeFinishDistance()>0?"선택 개체":"누적 최고",315,764,10,MUTED);fill(CORAL);circle(305,780,5);label("세대 평균",315,784,10,MUTED);
  ArrayList<Double> best=importedResult?importedBest:evolution.bestHistory, mean=importedResult?importedMean:evolution.meanHistory;
  if(best.isEmpty()) {label(evolution.generation+"세대를 평가하고 있어요",522,748,14,TEXT);label("현재 목표의 첫 평가입니다. 이전 목표 기록은 실험실에 보관됩니다.",522,772,12,MUTED);return;}
  float lo=0,hi=.2;
  for(Double v:best) {lo=min(lo,v.floatValue());hi=max(hi,v.floatValue());}for(Double v:mean) {lo=min(lo,v.floatValue());hi=max(hi,v.floatValue());}
  float span=max(.1,hi-lo);lo-=span*.1;hi+=span*.1;int start=max(0,best.size()-70);float gx=462,gy=727,gw=770,gh=48;
  for(int i=0;i<3;i++) {float y=gy+i*gh/2;stroke(LINE);line(gx,y,gx+gw,y);noStroke();rightLabel(nf(lerp(hi,lo,i/2.0),1,1),449,y+4,10,MUTED);}
  plotHistory(mean,start,gx,gy,gw,gh,lo,hi,CORAL);plotHistory(best,start,gx,gy,gw,gh,lo,hi,TEAL);
  label(str(historyGenerationAt(start))+"세대",gx,792,10,MUTED);rightLabel(str(historyGenerationAt(best.size()-1))+"세대",gx+gw,792,10,MUTED);
  if(!helpOpen&&hit(gx,gy,gw,gh)) {
    int index=constrain(round(map(pointerX(),gx,gx+gw,start,best.size()-1)),start,best.size()-1);float x=gx+(index-start)*gw/max(1,best.size()-start-1);
    stroke(MUTED);line(x,gy,x,gy+gh);noStroke();hoverHint=historyGenerationAt(index)+"세대  ·  "+(activeFinishDistance()>0?"선택 개체 ":"누적 최고 ")+nf(best.get(index).floatValue(),1,2)+"  ·  세대 평균 "+nf(mean.get(index).floatValue(),1,2);
  }
}
int historyGenerationAt(int index) {
  ArrayList<EvoCore.Snapshot> history=importedResult?importedSnapshots:evolution.snapshots;
  return index>=0&&index<history.size()?history.get(index).generation:index+1;
}
void plotHistory(ArrayList<Double> values,int start,float x,float y,float w,float h,float low,float high,int tint) {
  noFill();stroke(tint);strokeWeight(1.8);beginShape();for(int i=start;i<values.size();i++) vertex(x+(i-start)*w/max(1,values.size()-start-1),map(values.get(i).floatValue(),low,high,y+h,y));endShape();noStroke();
  if(!values.isEmpty()) {fill(tint);circle(x+(values.size()-1-start)*w/max(1,values.size()-start-1),map(values.get(values.size()-1).floatValue(),low,high,y+h,y),4);}
}
void drawFooter() {
  label("EVO LAB  /  "+nf(frameRate,1,0)+" FPS",24,824,10,MUTED);
  String status=hoverHint.length()>0?hoverHint:millis()<toastUntil?toast:"SPACE  재생 / 정지     1 · 2 · 3 · 4  모드 전환     H  도움말";
  // CH3 / CH10: fade the existing notification during its last half-second.
  int notice=color(131,232,192,constrain(map(toastUntil-millis(),0,500,0,255),0,255));
  rightLabel(status,1256,824,11,hoverHint.length()>0?TEXT:millis()<toastUntil?notice:MUTED);
}
void drawHelp() {
  fill(BG,225);rect(0,0,UI_W,UI_H);panel(338,184,604,464);label("EVO LAB 사용 가이드",370,231,25,TEXT);label("만들고, 관찰하고, 비교하세요.",370,260,14,MUTED);button(844,208,66,32,"닫기",false);
  String[] titles={"01  환경과 몸 설정","02  진화 실험 관찰","03  최고 개체 비교"};String[] descriptions={"주 화면에서 환경을, 몸 설계·실험실에서 몸을 바꿉니다.","24개체를 평가하며 세대마다 한 개체를 계속 보여줍니다.","처음과 비교에서 초기 개체와 최고 개체를 함께 봅니다."};
  for(int i=0;i<3;i++) {label(titles[i],370,307+i*58,15,TEAL);paragraph(descriptions[i],370,315+i*58,540,36,13,18,TEXT);}
  stroke(LINE);line(370,468,910,468);noStroke();label("SPACE   재생 / 정지",370,502,13,TEXT);label("1 / 2 / 3 / 4   모드 전환",654,502,13,TEXT);
  label("드래그   카메라 회전",370,531,13,TEXT);label("휠   확대 / 축소",654,531,13,TEXT);label("R   시점 복원     B   비교 중 밀기",370,560,13,TEXT);label("O   결과 열기     P   캡처",654,560,13,TEXT);
  label("E   몸 설계     L   실험실 · 환경 시험, 적응 학습, 세대별 재생, CSV",370,606,12,MUTED);
}
EvoCore.RecentStats currentRecentStats(){return new EvoCore.RecentStats(importedResult?importedAttempts:evolution.recentAttempts);}
String terminationLabel(String reason){
  if(reason.equals("goal"))return "골인";
  if(reason.equals("stalled"))return "전진 정체";
  if(reason.equals("fallen"))return "넘어짐 지속";
  if(reason.equals("failed"))return "모든 개체 평가 실패";
  if(reason.equals("timeout"))return "제한 시간 도달";
  if(reason.equals("offroute"))return "중심 경로 이탈";
  return "평가 전";
}
void drawRecentStats(){
  EvoCore.RecentStats stats=currentRecentStats();
  ArrayList<EvoCore.Snapshot> attempts=importedResult?importedAttempts:evolution.recentAttempts;
  panel(284,712,972,88);
  String last=attempts.isEmpty()?"평가 전":terminationLabel(attempts.get(attempts.size()-1).outcome);
  label("최근 "+stats.count+"회 시도 · 목표 변경 포함 · 마지막: "+last,302,733,12,MUTED);
  button(1110,716,132,22,"점수 그래프",false);
  String[] titles={"골인 성공률","평균 전진 속도","평균 넘어진 시간","근육 사용 지표"};
  String[] values=stats.count==0?new String[]{"—","—","—","—"}:new String[]{nf(100.0f*stats.successes/stats.count,1,0)+"%  ("+stats.successes+"/"+stats.count+")",nf((float)stats.speed,1,3)+" m/s",nf((float)stats.fallen,1,2)+" s",nf((float)stats.costRate,1,3)+" /s"};
  for(int i=0;i<4;i++){float x=302+i*238;label(titles[i],x,752,11,MUTED);label(values[i],x,781,22,TEAL);}
  hint(294,740,950,54,"최근 최대 10세대 시도. 성공률은 집단 중 골인 여부, 나머지는 각 시도의 골인/최고 점수 개체 평균입니다. 근육 지표는 길이 변화율의 제곱 누적값/시간이며 실제 에너지(J)가 아닙니다.");
}
void mousePressed() {
  if(cp5!=null && cp5.isMouseOver()) return;
  updateUILayout();if(designOpen){designerMousePressed();return;}if(labOpen) {labMousePressed();return;}if(helpOpen) {if(hit(844,208,66,32)) helpOpen=false;return;}
  if(!(mode==4&&LabCore.bodyComparable(compareA,compareB))&&activeFinishDistance()>0&&hit(recentStatsVisible?1110:302,716,132,22)){recentStatsVisible=!recentStatsVisible;return;}
  if(hit(832,24,136,34)){openDesigner(false);return;}
  for(int i=0;i<4;i++) if(hit(284+i*136,98,128,36)) {changeMode(i);return;}
  if(hit(148,252,42,24)){draftFinish=max(1,(float)draftFinish-1);return;}
  if(hit(198,252,42,24)){draftFinish=min(20,(float)draftFinish+1);return;}
  if(hit(44,221,196,30)) {draftBalance=!draftBalance;return;}
  if(mode!=3&&hit(852,98,176,36)){toggleAutoRepeat();return;}
  if(mode==3 && hit(852,98,128,36)) {pushComparison();return;}
  for(int i=0;i<3;i++) {if(hit(44+i*67,174,62,38)) {draftTerrain=i;return;}if(hit(471+i*51,558,45,34)) {speedIndex=i;return;}
  }
  if(hit(980,24,176,34)) {openLab();return;}
  if(hit(1172,24,84,34)) {helpOpen=true;return;}
  if(hit(44,342,137,36)) {applySettings();return;}if(hit(189,342,51,36)) {syncDraft();return;}
  if(hit(44,646,196,30)) {showMuscles=!showMuscles;return;}if(hit(44,684,196,30)) {showContacts=!showContacts;return;}if(hit(44,722,196,30)) {world.follow=!world.follow;return;}
  if(hit(1154,164,86,29)) {world.resetCamera();return;}if(hit(294,558,120,34)) {togglePlayback();return;}
  if(hit(1144,558,102,34)) {if(mode==0){newExperiment(true);message("새로운 초기 개체로 학습을 시작했어요.");}else{restartReplay();accumulator=0;}return;}
  rotating=hit(VIEW_X,VIEW_Y,VIEW_W,VIEW_H);
}
void mouseDragged() {if(designOpen){designerMouseDragged();return;}if(labOpen) {labMouseDragged();return;}if(helpOpen) return;if(rotating) world.orbit((mouseX-pmouseX)/uiScale,(mouseY-pmouseY)/uiScale);}
void mouseReleased() {rotating=false;labDrag=-1;designDrag=-1;}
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
void toggle(float x,float y,String title,boolean on) {
  label(title,x,y+4,12,TEXT);fill(on?#345C4E:#34404D);rect(x+162,y-10,34,20,10);fill(on?TEAL:MUTED);circle(x+162+(on?24:10),y,14);
  if(!helpOpen&&hit(x,y-15,196,30)) interactiveHover=true;
}
void metric(float x,float y,float w,String title,String value,String sub,int tint) {
  panel(x,y,w,84);label(title,x+17,y+22,12,MUTED);label(value,x+17,y+53,27,tint);label(sub,x+17,y+72,10,MUTED);
}

void drawFinishChoice(float x,float y,double value){
  label("골인  "+nf((float)value,1,0)+" m",x,y+17,12,TEAL);
  button(x+104,y,42,24,"−",false);button(x+154,y,42,24,"+",false);
  hint(x,y,196,24,"골인 거리는 1–20m입니다. 새 학습의 종료 조건으로 사용합니다.");
}
void togglePlayback(){
  if(mode==0&&evolution.goalReached&&!autoRepeat){changeMode(1);paused=false;}else paused=!paused;
}
