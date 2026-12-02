boolean labBusy() {return labBatch!=null&&!labBatch.done();}
String fitLab(String value,float maxWidth,float size) {
  textFont(uiFont);textSize(size);
  if(textWidth(value)<=maxWidth)return value;
  while(value.length()>0&&textWidth(value+"…")>maxWidth)value=value.substring(0,value.length()-1);
  return value+"…";
}
void drawLab() {
  noStroke();fill(BG);rect(0,0,UI_W,UI_H);
  label("EXPERIMENT LAB",24,30,11,TEAL);label("조건을 바꾸고, 적응을 비교하세요",24,65,25,TEXT);
  button(1128,28,128,36,"시뮬레이션  L",false);
  button(928,28,184,36,"몸 설계  E",false);
  String[] pages={"01  설계 · 학습","02  환경 시험 · 적응","03  기록 · 비교","04  몸 A/B"};
  for(int i=0;i<4;i++)tab(24+i*208,91,196,36,pages[i],labPage==i);
  if(labPage==2){button(928,91,156,36,"결과 파일 열기",false);action(1100,91,156,36,"CSV 내보내기",false,!labRecords.isEmpty());}
  if(labPage==0)drawLabDesign();else if(labPage==1)drawLabTests();else if(labPage==2)drawLabRecords();else drawBodyComparison();
  label(fitLab(labStatus,1232,11),24,824,11,TEAL);
}
void drawLabDesign() {
  panel(24,143,600,651);
  label("어떤 보행을 실험할까요?",44,176,19,TEXT);
  tab(44,196,258,40,"4박 보행 · 기준 모델",!labFree);tab(314,196,290,40,"자유 탐색 · 다리 순서도 진화",labFree);
  label(labFree?"다리별 타이밍·보폭·발 높이를 독립적으로 탐색합니다.":"정해진 발 순서를 유지하며 속도와 보폭을 다듬습니다.",44,260,13,MUTED);
  label("평가 목표",44,299,14,TEXT);
  for(int i=0;i<4;i++)tab(44+i*142,315,134,36,goalNames[i],labGoal==i);
  String[] explanations={"전진 거리에 보상을 주고 미끄러짐·흔들림·넘어짐을 감점합니다.","기울기·접지 부족·넘어짐의 감점을 높여 안정적인 이동을 찾습니다.","근육 목표 길이의 급격한 변화를 더 크게 감점합니다. 실제 에너지 단위는 아닙니다.","출발~골 중심선의 누적 이탈과 시간을 줄입니다. 선은 보이지 않습니다."};
  label(fitLab(explanations[labGoal],560,12),44,375,12,MUTED);
  label("학습 지형",44,408,14,TEXT);
  for(int i=0;i<3;i++)tab(44+i*188,423,180,36,terrainNames[i],labTerrain==i);
  toggle(44,490,"균형 피드백",labBalance);
  label("몸 치수",44,529,14,TEXT);
  labSlider(0,"길이",labLength,1.3,2.5,552);
  labSlider(1,"너비",labWidth,.7,1.5,618);
  labSlider(2,"높이",labHeight,.8,1.7,684);
  label(body.design==null?"조건 변경은 새 실험에 반영됩니다. 기존 결과는 기록에 보관됩니다.":"직접 설계한 관절·연결을 유지합니다. 치수를 바꾸면 몸 전체가 늘어납니다.",44,773,12,MUTED);

  panel(648,143,608,218);label("실험 조건",668,176,18,TEXT);
  label("시드  "+labSeed,668,207,13,MUTED);button(1086,184,150,32,"다음 시드 +97",false);
  label("비교 학습 예산",668,246,13,TEXT);
  int[] budgets={5,12,24};for(int i=0;i<3;i++)tab(820+i*142,224,132,34,budgets[i]+"세대",labGenerations==budgets[i]);
  label("골인까지 학습 · 실패하면 다음 세대",668,278,12,MUTED);drawFinishChoice(1040,263,trainingGoal);
  action(668,302,568,40,"이 조건으로 새 학습 시작",true,!labBusy());

  panel(648,377,608,417);label("질문 01",668,410,11,TEAL);
  label("정해진 걸음과 자유로운 걸음, 무엇이 유리할까?",668,441,19,TEXT);
  label("같은 몸·지형·목표·균형 설정으로 두 방식을 학습합니다.",668,473,13,MUTED);
  label("방식마다 3개 시드 × "+labGenerations+"세대 · 세대당 24개체 · 평가 14초",668,499,12,MUTED);
  action(668,523,568,44,"4박 vs 자유 탐색 · 3시드 비교 시작",true,!labBusy());
  label("비교 결과",668,610,14,TEXT);
  label("최종 점수와 함께 거리·기울기·넘어진 시간·동작 비용을 기록합니다.",668,639,12,MUTED);
  label("완료된 결과의 평균과 표준편차를 확인할 수 있습니다.",668,663,12,MUTED);
  label("자유 탐색은 뛰거나 비틀리는 움직임도 발견할 수 있습니다.",668,711,12,CORAL);
  label("두 방식은 같은 물리와 평가 시간을 사용합니다.",668,736,12,MUTED);
  if(labBusy()) label("비교 계산이 진행 중입니다. 환경 시험 탭에서 진행 상황을 확인하세요.",668,773,11,TEAL);
}
void labSlider(int index,String name,float value,float low,float high,float y) {
  label(name,44,y,12,MUTED);rightLabel(nf(value,1,2)+" m",604,y,12,TEXT);
  stroke(LINE);strokeWeight(4);line(44,y+24,604,y+24);stroke(TEAL);float pos=map(value,low,high,44,604);line(44,y+24,pos,y+24);
  noStroke();fill(TEXT);circle(pos,y+24,labDrag==index?14:10);hint(39,y+8,570,34,"몸 치수를 바꾸어 같은 목표에서 유리한 형태를 비교할 수 있어요.");
}
String selectedSummary(LabCore.Record r) {
  if(r==null)return "먼저 한 세대 이상 학습하거나 예시를 연 뒤 실험실로 돌아오세요. 기록 탭에서 다른 결과도 선택할 수 있습니다.";
  LabCore.Config c=r.config;
  return strategyName(c)+" · "+terrainNames[c.terrain]+"에서 학습 · "+goalNames[c.objective]+" · 보정 "+(c.balance?"ON":"OFF")+" · "+r.generations+"세대 · 시드 "+c.seed;
}
void drawLabTests() {
  LabCore.Record source=selectedLabRecord();boolean enabled=source!=null&&!labBusy();
  panel(24,143,1232,103);label("시험할 개체",44,174,13,TEAL);
  label(source==null?"선택된 결과가 없습니다":fitLab(source.label,1060,19),44,203,19,TEXT);
  label(fitLab(selectedSummary(source),1190,12),44,227,12,MUTED);
  panel(24,262,592,257);label("질문 02 · 다른 환경에서도 움직일까?",44,296,19,TEXT);
  label("같은 유전자를 평지·경사·언덕에서 각각 시험합니다.",44,332,13,MUTED);
  label("각 지형에서 균형 ON/OFF도 비교합니다. 새 학습은 하지 않습니다.",44,356,12,MUTED);
  label("여섯 번의 평가 · 몸과 보행 방식 유지 · 시작 상태 초기화",44,398,12,TEAL);
  action(44,429,552,44,"세 지형 × 균형 ON/OFF 시험",true,enabled);
  label("기록에서 원래 학습 지형과 시험 지형을 함께 추적할 수 있어요.",44,499,11,MUTED);
  panel(632,262,624,257);label("질문 03 · 배운 움직임이 적응에 도움이 될까?",652,296,19,TEXT);
  for(int i=0;i<3;i++)tab(652+i*198,315,188,36,terrainNames[i],labTargetTerrain==i);
  label("목표 지형 · 선택 개체의 몸·목표·보행 방식·균형 설정 유지",652,378,12,MUTED);
  action(652,400,278,44,"이 개체로 적응 학습",true,enabled);
  action(942,400,294,44,"적응 vs 처음부터 · 3시드",false,enabled);
  label("적응은 선택 개체와 주변 변이에서 시작합니다.",652,476,12,MUTED);
  label("비교는 같은 "+labGenerations+"세대 예산으로 두 출발점을 각각 3번 학습합니다.",652,500,11,MUTED);
  drawLabProgress();
}
void drawLabProgress() {
  panel(24,535,1232,128);label("실험 진행",44,567,15,TEXT);
  if(labBatch==null) {label("위의 실험을 시작하면 진행 상황이 표시됩니다.",44,606,14,MUTED);}
  else {
    float p=(float)labBatch.progress();
    String state=labBatch.cancelled?"중단됨":labBatch.done()?"완료":"계산 중";
    label(state+" · "+labBatch.completed.size()+" / "+labBatch.tasks.size()+"개 결과",44,597,14,TEAL);
    if(!labBatch.done()) {
      LabCore.Task task=labBatch.tasks.get(labBatch.index);
      String taskLabel=terrainNames[task.config.terrain]+" · "+strategyName(task.config)+" · "+goalNames[task.config.objective]+" · 시드 "+task.config.seed;
      if(labBatch.training!=null)taskLabel+=" · "+labBatch.training.completedGenerations+" / "+task.generations+"세대";
      label(taskLabel,355,597,12,MUTED);action(1120,553,116,34,"계산 중단",false,true);
    }
    fill(LINE);rect(44,625,1192,5,3);fill(TEAL);rect(44,625,1192*p,5,3);
    rightLabel(nf(p*100,1,0)+"%",1236,650,11,MUTED);
  }
  panel(24,679,1232,115);label("완료된 비교 요약",44,709,15,TEXT);
  if(labBatch==null||labBatch.completed.isEmpty()) label("결과를 기다리고 있습니다.",44,747,13,MUTED);
  else {
    String kind=labBatch.tasks.get(0).kind;
    if(kind.equals("strategy")||kind.equals("adaptation")) {
      String a=kind.equals("strategy")?"four-beat":"fresh",b=kind.equals("strategy")?"free":"adapt";
      label(summaryGroup(a)+"     |     "+summaryGroup(b),44,743,13,TEAL);
      label("동일 조건의 최종 점수 · 평균 ± 표본 표준편차 · 완료된 횟수만 집계",44,773,11,MUTED);
    } else {
      label("여섯 조건의 개별 측정값은 기록 탭에 있습니다. 각 행을 선택해 실제 움직임을 재생하세요.",44,745,13,MUTED);
      label("시험 중에는 유전자를 바꾸거나 새 세대를 학습하지 않았습니다.",44,773,11,MUTED);
    }
  }
  button(1100,693,136,34,"결과 기록 보기",false);
}
String summaryGroup(String group) {
  int count=0;for(LabCore.Record r:labBatch.completed)if(r.group.equals(group))count++;
  String label=group.equals("four-beat")?"4박":group.equals("free")?"자유":group.equals("fresh")?"처음부터":"적응";
  if(count==0)return label+" · 대기";
  return label+"  "+nf((float)LabCore.mean(labBatch.completed,group),1,2)+" ± "+nf((float)LabCore.deviation(labBatch.completed,group),1,2)+"  (n="+count+")";
}
void drawLabRecords() {
  panel(24,143,1232,433);label("실험 기록  "+labRecords.size(),44,175,19,TEXT);
  button(1066,157,76,30,"이전",false);button(1152,157,84,30,"다음",false);
  String[] headers={"실험","방식","지형","목표","균형","세대","점수","거리 m","기울기 °","넘어짐 s","시드"};
  int[] xs={44,249,362,438,535,607,682,769,865,963,1053};
  for(int i=0;i<headers.length;i++)label(headers[i],xs[i],211,11,MUTED);
  for(int row=0;row<7;row++) {
    int index=labListOffset+row;if(index>=labRecords.size())break;
    LabCore.Record r=labRecords.get(index);float y=223+row*43;
    if(index==labSelected) {fill(#233D37);rect(34,y,1212,39,6);}
    else if(hit(34,y,1120,39)) {fill(#202C39);rect(34,y,1212,39,6);interactiveHover=true;}
    label(fitLab(recordLabel(r),190,12),44,y+24,12,TEXT);
    label(strategyName(r.config),249,y+24,11,TEXT);label(terrainNames[r.config.terrain],362,y+24,11,TEXT);
    label(goalNames[r.config.objective],438,y+24,11,TEXT);label(r.config.balance?"ON":"OFF",535,y+24,11,r.config.balance?TEAL:MUTED);
    label(r.generations==0?"시험":str(r.generations),607,y+24,11,TEXT);
    label(nf((float)r.result.score,1,2),682,y+24,11,TEAL);label(nf((float)r.result.distance,1,2),769,y+24,11,TEXT);
    label(nf((float)r.result.tilt,1,1),865,y+24,11,TEXT);label(nf((float)r.result.fallen,1,2),963,y+24,11,TEXT);
    label(fitLab(Long.toString(r.config.seed),100,10),1053,y+24,10,MUTED);button(1172,y+4,64,30,"재생",false);
  }
  if(labRecords.isEmpty())label("아직 완료된 실험이 없어요. 설계 탭에서 학습하거나 예시를 열어보세요.",44,280,14,MUTED);
  label("행을 선택하면 환경 시험·적응 학습의 출발점이 됩니다. 스크롤로 다른 기록을 볼 수 있어요.",44,554,11,MUTED);
  panel(24,590,1232,204);
  LabCore.Record selected=selectedLabRecord();
  label(selected==null?"결과를 선택하세요":fitLab(recordLabel(selected),1150,16),44,620,16,TEXT);
  if(selected==null)return;
  String source=selected.sourceId.length()==0?"새 초기 개체에서 시작":sourceLabel(selected.sourceId);
  label(fitLab("출발점: "+source+"  ·  몸 "+nf((float)selected.config.body.length,1,2)+" × "+nf((float)selected.config.body.width,1,2)+" × "+nf((float)selected.config.body.height,1,2)+" m  ·  동작 비용 "+nf((float)selected.result.cost,1,2),1180,11),44,646,11,MUTED);
  int count=selected.timeline.size();
  if(count>0) {
    labTimeline=constrain(labTimeline,0,count-1);EvoCore.Snapshot s=selected.timeline.get(labTimeline);
    label("세대별 재생  ·  "+s.generation+"세대  ·  점수 "+nf((float)s.score,1,2)+"  ·  거리 "+nf((float)s.distance,1,2)+" m",44,673,12,TEAL);
    stroke(LINE);strokeWeight(4);line(44,696,1008,696);noStroke();fill(TEAL);circle(44+964*labTimeline/max(1.0f,count-1),696,12);
    action(1032,661,204,40,"선택 세대 재생",true,true);
    hint(39,679,974,34,"세대별로 보관한 실제 우승 유전자를 다시 시뮬레이션합니다.");
  } else label("이 기록에는 세대별 유전자가 없습니다. 최종 개체는 위의 재생 버튼으로 볼 수 있어요.",44,683,12,MUTED);
  button(44,737,140,34,"A로 선택",false);button(196,737,140,34,"B로 선택",false);
  action(348,737,192,34,"A / B 나란히 재생",false,comparable(compareA,compareB));
  label("A  "+(compareA==null?"미선택":fitLab(recordLabel(compareA),280,11)),560,752,11,TEAL);
  label("B  "+(compareB==null?"미선택":fitLab(recordLabel(compareB),280,11)),900,752,11,#91B5FF);
  label("몸 A/B 실험은 같은 시드의 다른 몸도 비교됩니다. 일반 기록은 같은 몸끼리 비교합니다.",560,775,10,MUTED);
}
String recordLabel(LabCore.Record r) {
  if(r.kind.equals("body-comparison"))return r.label;
  if(r.kind.equals("transfer"))return "환경 시험 · "+terrainNames[r.config.terrain]+" · "+(r.config.balance?"ON":"OFF");
  if(r.kind.equals("strategy"))return (r.config.free?"자유 탐색":"4박 기준")+" · 비교 학습";
  if(r.kind.equals("adaptation"))return r.group.equals("adapt")?"기존 개체에서 적응":"처음부터 학습";
  return r.label;
}
String sourceLabel(String id) {for(LabCore.Record r:labRecords)if(r.id.equals(id))return recordLabel(r)+" / "+terrainNames[r.config.terrain];return id;}
void labMousePressed() {
  try {
  if(hit(928,28,184,36)){openDesigner(false);return;}
  if(hit(1128,28,128,36)) {labOpen=false;return;}
  for(int i=0;i<4;i++)if(hit(24+i*208,91,196,36)) {labPage=i;return;}
  if(labPage==2&&hit(928,91,156,36)){openResult();return;}
  if(labPage==2&&hit(1100,91,156,36)) {if(!labRecords.isEmpty())exportLab();return;}
  if(labPage==3){bodyComparisonMousePressed();return;}
  if(labPage==0) {
    if(hit(1144,263,42,24)){trainingGoal=max(1,(float)trainingGoal-1);return;}if(hit(1194,263,42,24)){trainingGoal=min(20,(float)trainingGoal+1);return;}
    if(hit(44,196,258,40)){labFree=false;return;}if(hit(314,196,290,40)){labFree=true;return;}
    for(int i=0;i<4;i++)if(hit(44+i*142,315,134,36)){labGoal=i;return;}
    for(int i=0;i<3;i++) {
      if(hit(44+i*188,423,180,36)){labTerrain=i;return;}
      if(hit(820+i*142,224,132,34)){labGenerations=new int[]{5,12,24}[i];return;}
      if(hit(39,560+i*66,570,34)){labDrag=i;labMouseDragged();return;}
    }
    if(hit(44,475,196,30)){labBalance=!labBalance;return;}
    if(hit(1086,184,150,32)){labSeed+=97;return;}
    if(hit(668,302,568,40)&&!labBusy()){startLabTraining(draftLabConfig(),null,"",(labFree?"자유 탐색":"4박 보행")+" · "+goalNames[labGoal]);return;}
    if(hit(668,523,568,44)&&!labBusy()){startLabBatch(LabCore.strategyComparison(draftLabConfig(),labGenerations));return;}
  } else if(labPage==1) {
    LabCore.Record source=selectedLabRecord();
    for(int i=0;i<3;i++)if(hit(652+i*198,315,188,36)){labTargetTerrain=i;return;}
    if(hit(44,429,552,44)&&source!=null&&!labBusy()){startLabBatch(LabCore.transferTests(source));return;}
    if(hit(652,400,278,44)&&source!=null&&!labBusy()) {
      startLabTraining(source.config.at(labTargetTerrain,source.config.balance),source.champion,source.id,"적응 · "+terrainNames[labTargetTerrain]);return;
    }
    if(hit(942,400,294,44)&&source!=null&&!labBusy()){startLabBatch(LabCore.adaptationComparison(source,labTargetTerrain,labGenerations));return;}
    if(hit(1120,553,116,34)&&labBusy()){labBatch.cancel();labStatus="계산을 중단했어요. 완료된 결과는 기록에 남아 있습니다.";return;}
    if(hit(1100,693,136,34)){labPage=2;return;}
  } else {
    if(hit(1066,157,76,30)){labListOffset=max(0,labListOffset-7);return;}
    if(hit(1152,157,84,30)){labListOffset=min(max(0,labRecords.size()-7),labListOffset+7);return;}
    for(int row=0;row<7;row++) {
      int index=labListOffset+row;if(index>=labRecords.size())break;
      float y=223+row*43;
      if(hit(1172,y+4,64,30)){labSelected=index;showLabRecord(labRecords.get(index),-1);return;}
      if(hit(34,y,1120,39)){labSelected=index;labTimeline=max(0,labRecords.get(index).timeline.size()-1);return;}
    }
    LabCore.Record source=selectedLabRecord();if(source==null)return;
    if(!source.timeline.isEmpty()&&hit(39,679,974,34)){labDrag=3;labMouseDragged();return;}
    if(!source.timeline.isEmpty()&&hit(1032,661,204,40)){showLabRecord(source,labTimeline);return;}
    if(hit(44,737,140,34)){compareA=source;return;}if(hit(196,737,140,34)){compareB=source;return;}
    if(hit(348,737,192,34)){playPair();return;}
  }
  } catch(Exception e){labStatus="설정을 적용할 수 없어요 · "+e.getMessage();}
}
void labMouseDragged() {
  if(labPage==3&&bodyDetails&&labDrag==4){bodyDiagnosticTime=constrain((pointerX()-320)/680,0,1)*bodyDiagnosticDuration();return;}
  if(labDrag>=0&&labDrag<3) {
    float p=constrain((pointerX()-44)/560,0,1);
    if(labDrag==0)labLength=lerp(1.3,2.5,p);if(labDrag==1)labWidth=lerp(.7,1.5,p);if(labDrag==2)labHeight=lerp(.8,1.7,p);
  } else if(labDrag==3) {
    LabCore.Record r=selectedLabRecord();if(r!=null&&!r.timeline.isEmpty())labTimeline=round(constrain((pointerX()-44)/964,0,1)*(r.timeline.size()-1));
  }
}
