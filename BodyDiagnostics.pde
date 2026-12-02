boolean bodyDetails=false;
BodyAnalysis.Trace bodyTraceA=null,bodyTraceB=null;
double bodyDiagnosticTime=0;

void ensureBodyTraces(){
  LabCore.Record a=bodyPairRecord("body-a"),b=bodyPairRecord("body-b");
  if((bodyTraceA==null?a!=null:bodyTraceA.record!=a)||(bodyTraceB==null?b!=null:bodyTraceB.record!=b)){
    bodyTraceA=a==null?null:new BodyAnalysis.Trace(a);bodyTraceB=b==null?null:new BodyAnalysis.Trace(b);bodyDiagnosticTime=0;
  }
}
void tickBodyDiagnostics(){
  if(!labOpen||labPage!=3||!bodyDetails||designOpen)return;
  ensureBodyTraces();long deadline=System.nanoTime()+4000000L;
  while(System.nanoTime()<deadline){
    boolean work=false;
    if(bodyTraceA!=null&&!bodyTraceA.done){bodyTraceA.step();work=true;}
    if(bodyTraceB!=null&&!bodyTraceB.done){bodyTraceB.step();work=true;}
    if(!work)break;
  }
}
double bodyDiagnosticDuration(){
  double duration=1;
  if(bodyTraceA!=null)duration=Math.max(duration,bodyTraceA.targetTicks*EvoCore.DT);
  if(bodyTraceB!=null)duration=Math.max(duration,bodyTraceB.targetTicks*EvoCore.DT);
  return duration;
}
String diagnosticNumber(double value,int digits){return Double.isFinite(value)?nf((float)value,1,digits):"—";}
String diagnosticStats(BodyAnalysis.Stats s,int digits){return s.n==0?"—":diagnosticNumber(s.mean,digits)+" ± "+diagnosticNumber(s.sd(),digits);}
String deltaPhrase(double value,int digits,String positive,String negative){
  if(!Double.isFinite(value))return "계산 불가";
  if(Math.abs(value)<.5/Math.pow(10,digits))return "차이 < "+diagnosticNumber(1/Math.pow(10,digits),digits);
  return diagnosticNumber(Math.abs(value),digits)+" "+(value>0?positive:negative);
}
void drawBodyDetails(){
  ensureBodyTraces();BodyAnalysis.Report report=new BodyAnalysis.Report(labRecords,bodyComparisonBatch);
  panel(24,143,1232,73);label("완료 결과 해석 · 평균 ± 표본 표준편차",44,170,18,TEXT);
  action(1080,153,156,32,"비교 설정으로",false,true);
  String interpretation=report.matched==0?"아직 완료된 A/B 한 쌍이 없습니다. 완료된 쪽의 측정값만 표시합니다.":
    "동일 시드 "+report.matched+"쌍에서 B는 A보다 · 평균 속도 "+deltaPhrase(report.speedDelta.n>0?report.speedDelta.mean:Double.NaN,3,"m/s 빠름","m/s 느림")+
    " · 넘어짐 "+deltaPhrase(report.fallenDelta.mean,2,"s 많음","s 적음")+" · 골인 "+(report.successDelta>0?"+":"")+report.successDelta+"회";
  label(fitLab(interpretation,1192,13),44,198,13,TEAL);
  panel(24,228,1232,234);
  String[] heads={"몸","실제 시드","골인","속도 m/s","기울기 RMS °","넘어짐 s","미끄러짐 m","근육 지표 /m"};
  float[] columns={44,110,258,390,550,690,840,1000};
  for(int i=0;i<heads.length;i++)label(heads[i],columns[i],250,11,MUTED);
  int row=0;
  for(BodyAnalysis.Pair pair:report.pairs){
    if(row>=6)break;
    drawBodyDetailRow(pair.a,"A",pair.seed,274+row++*20,columns,TEAL);
    drawBodyDetailRow(pair.b,"B",pair.seed,274+row++*20,columns,#91B5FF);
  }
  drawBodyDetailMean(report.a,"A 평균",410,columns,TEAL);drawBodyDetailMean(report.b,"B 평균",432,columns,#91B5FF);
  label("완료된 시드만 집계 · 표본 1개면 편차 — · 전진 0.25m 미만은 /m 제외 · 근육 지표는 실제 에너지가 아닙니다 · 3쌍의 예비 비교",44,452,10,MUTED);
  for(int i=0;i<3;i++)tab(44+i*95,475,85,28,"시드 "+(i+1),bodyComparisonSeed==i);
  action(348,475,220,28,"선택 시점 A/B 재생",false,LabCore.bodyComparable(bodyPairRecord("body-a"),bodyPairRecord("body-b")));
  label("접지 20Hz · 주황: 접지 중 미끄러짐 > 0.08m/s · 두 그래프는 같은 시간·각도 축",590,494,11,MUTED);
  float tiltMax=10;
  for(BodyAnalysis.Trace trace:new BodyAnalysis.Trace[]{bodyTraceA,bodyTraceB})if(trace!=null)for(BodyAnalysis.Frame f:trace.frames)if(Double.isFinite(f.tilt))tiltMax=max(tiltMax,ceil((float)f.tilt/10)*10);
  drawBodyTrace(bodyTraceA,24,"A",TEAL,tiltMax);drawBodyTrace(bodyTraceB,648,"B",#91B5FF,tiltMax);
  panel(24,756,1232,38);label("공통 시점  "+nf((float)bodyDiagnosticTime,1,2)+" s",44,781,13,TEXT);
  stroke(LINE);strokeWeight(4);line(320,775,1000,775);noStroke();fill(TEAL);
  circle(320+680*(float)(bodyDiagnosticTime/bodyDiagnosticDuration()),775,12);
  label("0 — "+nf((float)bodyDiagnosticDuration(),1,1)+" s · 클릭 / 드래그",1020,781,11,MUTED);
}
void drawBodyDetailRow(LabCore.Record r,String name,long seed,float y,float[] x,int tint){
  label(name,x[0],y,12,tint);label(Long.toString(seed),x[1],y,12,MUTED);
  if(r==null){label("미완료",x[2],y,12,MUTED);for(int i=3;i<8;i++)label("—",x[i],y,12,MUTED);return;}
  EvoCore.Snapshot s=r.result;
  String[] values={s.outcome.equals("goal")?"성공":"미도달",diagnosticNumber(BodyAnalysis.speed(s),3),diagnosticNumber(s.tilt,2),diagnosticNumber(s.fallen,2),diagnosticNumber(s.slip,3),diagnosticNumber(BodyAnalysis.costPerMetre(s),3)};
  for(int i=0;i<values.length;i++)label(values[i],x[i+2],y,12,tint);
}
void drawBodyDetailMean(BodyAnalysis.Summary s,String title,float y,float[] x,int tint){
  label(title,x[0],y,12,tint);label("n="+s.count,x[1],y,12,MUTED);
  label(s.count==0?"—":s.successes+"/"+s.count,x[2],y,12,tint);
  BodyAnalysis.Stats[] stats={s.speed,s.tilt,s.fallen,s.slip,s.cost};
  for(int i=0;i<5;i++)label(diagnosticStats(stats[i],i==1||i==2?2:3)+(i==4?" (n="+stats[i].n+")":""),x[i+3],y,12,tint);
}
void drawBodyTrace(BodyAnalysis.Trace trace,float x,String title,int tint,float tiltMax){
  panel(x,514,600,230);
  if(trace==null){label(title+" · 아직 완료된 결과 없음",x+20,540,16,MUTED);return;}
  String status=!trace.done?"진단 계산 중 "+nf(100.0f*trace.ticks/trace.targetTicks,1,0)+"%":!trace.matches?"기록과 재계산 불일치":trace.creature.arrived?"골인 "+nf((float)trace.end(),1,2)+"s":trace.creature.failed?"계산 실패 "+nf((float)trace.end(),1,2)+"s":"시험 종료 "+nf((float)trace.end(),1,2)+"s";
  label(title+" · "+status,x+20,538,15,trace.done&&!trace.matches?CORAL:tint);
  float start=x+76,w=504;double duration=bodyDiagnosticDuration();
  String[] feet={"앞 왼발","앞 오른발","뒤 왼발","뒤 오른발"};
  for(int foot=0;foot<4;foot++){
    float y=550+foot*18;label(feet[foot],x+12,y+10,10,MUTED);noStroke();fill(BG);rect(start,y,w,12);
    for(int j=0;j<trace.frames.size()-1;j++){
      BodyAnalysis.Frame f=trace.frames.get(j),next=trace.frames.get(j+1);if((f.contacts&(1<<foot))==0)continue;
      fill((f.sliding&(1<<foot))!=0?CORAL:tint);rect(start+(float)(f.time/duration)*w,y,max(.5,(float)((next.time-f.time)/duration)*w),12);
    }
  }
  label("기울기",x+12,637,10,MUTED);label(nf(tiltMax,1,0)+"°",x+12,651,10,MUTED);
  noStroke();fill(BG);rect(start,626,w,42);
  stroke(tint);strokeWeight(1.5);noFill();beginShape();
  for(BodyAnalysis.Frame f:trace.frames)if(Double.isFinite(f.tilt))vertex(start+(float)(f.time/duration)*w,668-42*(float)f.tilt/tiltMax);
  endShape();stroke(TEXT);strokeWeight(1);float cursor=start+(float)(bodyDiagnosticTime/duration)*w;line(cursor,548,cursor,671);noStroke();
  if(!trace.done&&bodyDiagnosticTime>trace.end()){label("선택한 시점까지 계산하고 있습니다.",x+20,699,12,MUTED);return;}
  BodyAnalysis.Frame f=trace.at(bodyDiagnosticTime);
  label("기울기 "+diagnosticNumber(f.tilt,2)+"° · 누적 미끄러짐 "+diagnosticNumber(f.slip,3)+"m"+(bodyDiagnosticTime>trace.end()?" · 종료 상태":""),x+20,691,12,tint);
  label("평균 보폭  왼쪽 "+diagnosticNumber(f.leftStride,3)+"m / 오른쪽 "+diagnosticNumber(f.rightStride,3)+"m · 차이 "+diagnosticNumber(f.strideDifference,3)+"m",x+20,713,12,TEXT);
  label("확인된 걸음 L "+f.leftCount+" / R "+f.rightCount+" · 접지 간 전진 변위 · 초기 0.8s 제외 · 표본 없으면 —",x+20,733,10,MUTED);
}
void bodyDetailsMousePressed(){
  if(hit(1080,153,156,32)){bodyDetails=false;labDrag=-1;return;}
  for(int i=0;i<3;i++)if(hit(44+i*95,475,85,28)){bodyComparisonSeed=i;ensureBodyTraces();return;}
  if(hit(310,756,700,38)){labDrag=4;labMouseDragged();return;}
  if(hit(348,475,220,28)){
    LabCore.Record a=bodyPairRecord("body-a"),b=bodyPairRecord("body-b");if(!LabCore.bodyComparable(a,b))return;
    double time=bodyDiagnosticTime;compareA=a;compareB=b;playPair();
    int ticks=(int)Math.round(time/EvoCore.DT);for(int i=0;i<ticks;i++){replay.step();reference.step();}
    replayElapsed=ticks*EvoCore.DT;paused=true;accumulator=0;
    message("선택 시점에서 A/B를 멈췄어요 · Space를 누르면 이어서 재생합니다.");
  }
}
