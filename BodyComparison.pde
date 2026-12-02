// Independent body snapshots: editing either side never changes an active batch.
EvoCore.BodyPlan bodyCompareA,bodyCompareB;
String bodyComparisonBatch="";
int bodyComparisonSeed=0;

EvoCore.BodyPlan comparisonBody(EvoCore.BodyPlan source){
  EvoCore.BodyPlan copy=source.copy();if(copy.design==null)copy.design=BodyDesign.standard(copy);return copy;
}
void ensureBodyComparison(){
  if(bodyCompareB==null)bodyCompareB=comparisonBody(body);
  if(bodyCompareA==null){bodyCompareA=bodyCompareB.copy();bodyCompareA.design=BodyDesign.standard(bodyCompareA);}
  if(bodyComparisonBatch.length()==0)for(int i=labRecords.size()-1;i>=0;i--)if(labRecords.get(i).kind.equals("body-comparison")){bodyComparisonBatch=labRecords.get(i).batchId;break;}
}
void compareDesignedBody(){
  EvoCore.BodyPlan edited=comparisonBody(designBody);
  designOpen=false;designTest=null;designDrag=-1;
  openLab();ensureBodyComparison();bodyCompareB=edited;labPage=3;bodyDetails=false;
  labStatus="편집한 몸을 B로 가져왔어요. A와 조건을 확인한 뒤 비교를 시작하세요.";
}
LabCore.Record bodyPairRecord(String group){
  long seed=Long.MIN_VALUE;
  ArrayList<Long> seeds=new ArrayList<Long>();
  for(LabCore.Record r:labRecords)if(r.kind.equals("body-comparison")&&r.batchId.equals(bodyComparisonBatch)&&!seeds.contains(r.config.seed))seeds.add(r.config.seed);
  if(bodyComparisonSeed<seeds.size())seed=seeds.get(bodyComparisonSeed);
  for(LabCore.Record r:labRecords)if(r.batchId.equals(bodyComparisonBatch)&&r.group.equals(group)&&r.config.seed==seed)return r;
  return null;
}
void beginBodyComparison(){
  ensureBodyComparison();if(labBusy())return;
  startLabBatch(LabCore.bodyComparison(draftLabConfig(),bodyCompareA,bodyCompareB,labGenerations,trainingGoal));
  bodyComparisonBatch=labBatch.id;bodyComparisonSeed=0;labPage=3;bodyDetails=false;
  labStatus="몸만 바꾸고 같은 초기 유전자·3개 시드·14초 평가·세대 수로 학습합니다.";
}
void drawBodyCard(EvoCore.BodyPlan plan,float x,String title,int tint){
  panel(x,143,600,310);label(title,x+20,174,19,tint);
  int muscles=0,bones=0;for(BodyDesign.Connection c:plan.design.connections)if(c.muscle)muscles++;else bones++;
  label("근육 "+muscles+" · 뼈 "+bones+" · "+nf((float)plan.length,1,2)+" × "+nf((float)plan.width,1,2)+" × "+nf((float)plan.height,1,2)+" m",x+20,200,12,MUTED);
  PVector[] points=new PVector[12];float minX=1e9,maxX=-1e9,minY=1e9,maxY=-1e9;
  for(int i=0;i<12;i++){EvoCore.Vec v=plan.design.position(i,plan);points[i]=new PVector((float)(v.x*.82+v.z*.57),(float)(-v.y+v.z*.27-v.x*.16));minX=min(minX,points[i].x);maxX=max(maxX,points[i].x);minY=min(minY,points[i].y);maxY=max(maxY,points[i].y);}
  float diagramScale=min(450/max(.1,maxX-minX),165/max(.1,maxY-minY));
  // CH8 / CH9: one local drawing routine serves both cards; model coordinates
  // stay unchanged and line/node sizes remain constant on the screen.
  pushStyle();pushMatrix();translate(x+300,307);scale(diagramScale);
  translate(-(minX+maxX)/2,-(minY+maxY)/2);
  for(BodyDesign.Connection c:plan.design.connections){stroke(c.muscle?CORAL:#A1ADBD);strokeWeight((c.muscle?2:3)/diagramScale);line(points[c.a].x,points[c.a].y,points[c.b].x,points[c.b].y);}
  noStroke();fill(tint);for(PVector p:points)circle(p.x,p.y,8/diagramScale);
  popMatrix();popStyle();
}
void drawBodyComparison(){
  if(bodyDetails){drawBodyDetails();return;}
  ensureBodyComparison();drawBodyCard(bodyCompareA,24,"A · 기준 몸",TEAL);drawBodyCard(bodyCompareB,648,"B · 비교할 몸",#91B5FF);
  action(44,405,268,32,"기본 4족으로",false,!labBusy());action(324,405,280,32,"현재 학습 몸을 A로",false,!labBusy());
  action(668,405,268,32,"현재 학습 몸을 B로",false,!labBusy());action(948,405,288,32,"B 몸 편집",false,!labBusy());
  panel(24,469,1232,133);label("동일 조건 · "+terrainNames[labTerrain]+" · "+(labFree?"자유 탐색":"4박 보행")+" · "+goalNames[labGoal]+" · 균형 "+(labBalance?"ON":"OFF")+" · 시드 "+labSeed+"부터 3쌍",44,497,13,TEXT);
  label("학습 예산",44,533,12,MUTED);int[] budgets={5,12,24};
  for(int i=0;i<3;i++)tab(135+i*88,512,80,30,budgets[i]+"세대",labGenerations==budgets[i]);
  label("최종 시험",430,533,12,MUTED);drawFinishChoice(510,515,trainingGoal);
  action(930,511,306,38,"A/B 비교 시작",true,!labBusy());
  label("각 몸을 같은 세대 수 × 24개체 × 14초로 학습 → 같은 거리에서 최종 시험. 지형·보행 설정은 설계 · 학습 탭에서 변경합니다.",44,577,11,MUTED);
  panel(24,618,1232,176);
  LabCore.BodySummary a=new LabCore.BodySummary(labRecords,bodyComparisonBatch,"body-a"),b=new LabCore.BodySummary(labRecords,bodyComparisonBatch,"body-b");
  boolean running=labBusy()&&labBatch.id.equals(bodyComparisonBatch);
  label("최근 실행 결과 · A "+a.count+"/3 · B "+b.count+"/3"+(running?" · 계산 중 "+nf((float)labBatch.progress()*100,1,0)+"%":""),44,644,14,TEXT);
  if(running)button(1110,627,126,26,"계산 중단",false);
  String[] titles={"골인 성공률","평균 전진 속도","평균 넘어진 시간","근육 사용 지표"};
  for(int i=0;i<4;i++)label(titles[i],170+i*260,670,11,MUTED);
  bodySummaryRow(a,"A",694,TEAL);bodySummaryRow(b,"B",720,#91B5FF);
  for(int i=0;i<3;i++)tab(44+i*95,746,85,28,"시드 "+(i+1),bodyComparisonSeed==i);
  action(348,746,220,28,"선택한 시드 A/B 재생",false,LabCore.bodyComparable(bodyPairRecord("body-a"),bodyPairRecord("body-b")));
  label("완료된 시드만 평균 · 변경 시 재실행",590,765,11,MUTED);
  action(976,746,260,28,"결과 상세 · 보행 진단",false,a.count+b.count>0);
}
void bodySummaryRow(LabCore.BodySummary s,String name,float y,int tint){
  label(name,44,y,14,tint);
  String[] values=s.count==0?new String[]{"—","—","—","—"}:new String[]{nf(100.0f*s.successes/s.count,1,0)+"% ("+s.successes+"/"+s.count+")",nf((float)s.speed,1,3)+" m/s",nf((float)s.fallen,1,2)+" s",nf((float)s.costRate,1,3)+" /s"};
  for(int i=0;i<4;i++)label(values[i],170+i*260,y,16,tint);
}
void bodyComparisonMousePressed(){
  ensureBodyComparison();
  if(bodyDetails){bodyDetailsMousePressed();return;}
  if(hit(976,746,260,28)){
    if(!new BodyAnalysis.Report(labRecords,bodyComparisonBatch).pairs.isEmpty()){bodyDetails=true;ensureBodyTraces();}
    return;
  }
  if(hit(1110,627,126,26)&&labBusy()&&labBatch.id.equals(bodyComparisonBatch)){labBatch.cancel();labStatus="몸 비교를 중단했어요. 완료된 시드의 결과는 기록에 남습니다.";return;}
  for(int i=0;i<3;i++)if(hit(44+i*95,746,85,28)){bodyComparisonSeed=i;return;}
  if(hit(348,746,220,28)){compareA=bodyPairRecord("body-a");compareB=bodyPairRecord("body-b");if(LabCore.bodyComparable(compareA,compareB))playPair();return;}
  if(labBusy())return;
  if(hit(44,405,268,32)){bodyCompareA=bodyCompareB.copy();bodyCompareA.design=BodyDesign.standard(bodyCompareA);return;}
  if(hit(324,405,280,32)){bodyCompareA=comparisonBody(body);return;}
  if(hit(668,405,268,32)){bodyCompareB=comparisonBody(body);return;}
  if(hit(948,405,288,32)){openDesigner(false);designBody=bodyCompareB.copy();designStatus="B 몸을 편집한 뒤 아래 몸 A/B 비교를 눌러 돌아오세요.";return;}
  for(int i=0;i<3;i++)if(hit(135+i*88,512,80,30)){labGenerations=new int[]{5,12,24}[i];return;}
  if(hit(614,515,42,24)){trainingGoal=max(1,(float)trainingGoal-1);return;}
  if(hit(664,515,42,24)){trainingGoal=min(20,(float)trainingGoal+1);return;}
  if(hit(930,511,306,38))beginBodyComparison();
}

void drawBodyPairMetrics(){
  panel(284,712,972,88);
  label("선택 시드의 최종 시험 · 기록값",302,733,11,MUTED);
  for(int i=0;i<2;i++){
    LabCore.Record r=i==0?compareA:compareB;EvoCore.Snapshot s=r.result;float y=758+i*25;int tint=i==0?TEAL:#91B5FF;
    label(i==0?"A":"B",302,y,14,tint);
    label(s.outcome.equals("goal")?"골인":"미도달",345,y,13,tint);
    label("속도 "+nf((float)(s.distance/Math.max(EvoCore.DT,s.duration)),1,3)+" m/s",475,y,13,tint);
    label("넘어짐 "+nf((float)s.fallen,1,2)+" s",725,y,13,tint);
    label("근육 지표 "+nf((float)(s.cost/Math.max(EvoCore.DT,s.duration)),1,3)+" /s",980,y,13,tint);
  }
}
