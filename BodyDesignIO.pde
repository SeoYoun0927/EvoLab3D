JSONObject bodyDesignJSON(BodyDesign design) {
  JSONObject o=new JSONObject();o.setString("format","body-design-v3");o.setBoolean("jointLimits",design.jointLimits);o.setInt("mechanicsVersion",design.mechanicsVersion);
  JSONArray joints=new JSONArray(),connections=new JSONArray();
  for(EvoCore.Vec v:design.joints){JSONArray a=new JSONArray();a.append(v.x);a.append(v.y);a.append(v.z);joints.append(a);}
  for(BodyDesign.Connection c:design.connections){JSONObject a=new JSONObject();a.setInt("a",c.a);a.setInt("b",c.b);a.setBoolean("muscle",c.muscle);a.setDouble("contraction",c.contraction);a.setDouble("extension",c.extension);a.setDouble("strength",c.strength);connections.append(a);}
  o.setJSONArray("joints",joints);o.setJSONArray("connections",connections);return o;
}
BodyDesign readBodyDesign(JSONObject o,EvoCore.BodyPlan plan) {
  String format=o.getString("format","");boolean walking="body-design-v3".equals(format),current=walking||"body-design-v2".equals(format);
  if(!current&&!"body-design-v1".equals(format))throw new RuntimeException("지원하지 않는 몸 설계 형식입니다.");
  JSONArray j=o.getJSONArray("joints"),links=o.getJSONArray("connections");
  if(j.size()!=12||links.size()>66)throw new RuntimeException("관절 또는 연결 수가 올바르지 않습니다.");
  BodyDesign d=new BodyDesign();d.jointLimits=current?o.getBoolean("jointLimits"):false;d.mechanicsVersion=walking?o.getInt("mechanicsVersion"):1;
  for(int i=0;i<12;i++){JSONArray v=j.getJSONArray(i);if(v.size()!=3)throw new RuntimeException("관절 좌표가 올바르지 않습니다.");d.joints[i]=new EvoCore.Vec(v.getDouble(0),v.getDouble(1),v.getDouble(2));}
  for(int i=0;i<links.size();i++){JSONObject v=links.getJSONObject(i);BodyDesign.Connection c=new BodyDesign.Connection(v.getInt("a"),v.getInt("b"),v.getBoolean("muscle"));c.contraction=v.getDouble("contraction");c.extension=v.getDouble("extension");c.strength=v.getDouble("strength");d.connections.add(c);}
  d.validate(plan);return d;
}
void saveBodyDraft() {
  if(!designProblem().isEmpty()){designStatus=designProblem();return;}
  try {
    JSONObject o=new JSONObject();o.setString("format","evolab-body-v1");
    o.setDouble("length",designBody.length);o.setDouble("width",designBody.width);o.setDouble("height",designBody.height);o.setJSONObject("design",bodyDesignJSON(designBody.design));
    File dir=new File(sketchPath("results"));if(!dir.exists())dir.mkdirs();
    String pending=sketchPath("results/body-design.pending.json"),destination=sketchPath("results/body-design.json");saveJSONObject(o,pending);
    java.nio.file.Files.move(java.nio.file.Paths.get(pending),java.nio.file.Paths.get(destination),java.nio.file.StandardCopyOption.REPLACE_EXISTING,java.nio.file.StandardCopyOption.ATOMIC_MOVE);
    designStatus="설계를 저장했어요. 다음 실행에서도 이 몸을 편집할 수 있습니다.";
  }catch(Exception e){designStatus="설계 저장 실패 · "+e.getMessage();}
}
void loadBodyDraft() {
  File file=new File(sketchPath("results/body-design.json"));if(!file.exists()){designStatus="아직 저장한 몸 설계가 없습니다.";return;}
  try {
    JSONObject o=loadJSONObject(file.getAbsolutePath());if(!"evolab-body-v1".equals(o.getString("format","")))throw new RuntimeException("지원하지 않는 형식");
    EvoCore.BodyPlan p=new EvoCore.BodyPlan(bounded(o.getDouble("length"),1.3,2.5),bounded(o.getDouble("width"),.7,1.5),bounded(o.getDouble("height"),.8,1.7));
    p.design=readBodyDesign(o.getJSONObject("design"),p);designBody=p;designStatus="저장한 몸 설계를 불러왔어요. 확인한 뒤 학습을 시작하세요.";
  }catch(Exception e){designStatus="이전 설계 파일을 읽지 못했어요. 원본은 유지됩니다. "+e.getMessage();}
}
