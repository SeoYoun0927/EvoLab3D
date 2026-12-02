import processing.core.*;
import processing.data.*;
import processing.awt.PGraphicsJava2D;
import java.util.*;
import java.awt.Font;

/** Runs compiled PDE serialization/replay and renders the 2D comparison page
 * offscreen. This does not replace the native P3D integration checks. */
public class BodyComparisonPdeTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    public static void main(String[] args){
        EvoLab3D app=new EvoLab3D();
        EvoCore.BodyPlan a=new EvoCore.BodyPlan();a.design=BodyDesign.standard(a);
        EvoCore.BodyPlan b=a.copy();for(BodyDesign.Connection c:b.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
        LabCore.Config common=new LabCore.Config(a,0,20261118L,true,true,false,0);
        LabCore.Batch batch=new LabCore.Batch("pde-body-test",LabCore.bodyComparison(common,a,b,2,5));
        while(!batch.done())batch.step();
        ArrayList<LabCore.Record> records=new ArrayList<LabCore.Record>();
        for(LabCore.Record r:batch.completed){
            LabCore.Record copy=app.readRecord(JSONObject.parse(app.recordJSON(r).toString()));records.add(copy);
            check(copy.config.goalDistance==0&&copy.evaluationConfig.goalDistance==5,"Separate training and goal configurations survive JSON");
            check(BodyDesign.same(r.config.body.design,copy.config.body.design)&&r.result.outcome.equals(copy.result.outcome),"Morphology and outcome survive JSON");
        }
        JSONObject legacy=app.recordJSON(batch.completed.get(0));legacy.remove("evaluationConfig");
        check(app.readRecord(legacy).evaluationConfig.goalDistance==0,"Legacy notebook defaults to original evaluation settings");
        app.compareA=records.get(0);app.compareB=records.get(1);
        check(app.comparable(app.compareA,app.compareB),"PDE permits matched different bodies");
        check(!app.comparable(app.compareA,records.get(3)),"PDE rejects mismatched seeds without generic fallback");
        app.mode=4;app.restartReplay();
        check(app.replay.goalDistance()==5&&app.reference.goalDistance()==5,"Both replays use final goal configuration");
        check(app.episodeDuration()==44,"Paired replay shares full evaluation budget");
        for(int i=0;i<5280;i++){app.replay.step();app.reference.step();}
        check(Math.abs(app.replay.score()-app.compareA.result.score)<1e-9&&Math.abs(app.reference.score()-app.compareB.result.score)<1e-9,"Compiled PDE replay reproduces both measured scores");
        app.importedResult=true;app.importedReplayDuration=app.compareA.result.duration;
        check(app.savedEvaluationDuration()==app.compareA.result.duration,"Export preserves actual final evaluation duration");
        app.bodyCompareA=a;app.bodyCompareB=b;app.bodyComparisonBatch=batch.id;app.labRecords=records;app.labBatch=batch;
        app.labPage=3;app.labGenerations=2;app.width=1280;app.height=840;
        app.uiFont=new PFont(new Font("Apple SD Gothic Neo",Font.PLAIN,18),true);
        PGraphicsJava2D canvas=new PGraphicsJava2D();canvas.setParent(app);canvas.setSize(1280,840);app.g=canvas;
        canvas.beginDraw();app.drawLab();canvas.endDraw();canvas.save(args[0]);
        check(canvas.width==1280&&canvas.height==840,"Comparison page renders offscreen");
        app.labOpen=true;app.mouseX=1100;app.mouseY=760;app.bodyComparisonMousePressed();
        check(app.bodyDetails&&app.bodyTraceA!=null&&app.bodyTraceB!=null,"Overview opens real diagnostic traces");
        while(!app.bodyTraceA.done||!app.bodyTraceB.done)app.tickBodyDiagnostics();
        check(app.bodyTraceA.matches&&app.bodyTraceB.matches,"Diagnostic traces match restored notebook results");
        app.mouseX=660;app.mouseY=775;app.bodyDetailsMousePressed();
        check(app.labDrag==4&&app.bodyDiagnosticTime==app.bodyDiagnosticDuration()/2,"Shared scrubber selects the same time for both bodies");
        canvas.beginDraw();app.drawLab();canvas.endDraw();canvas.save(args[0].replace(".png","-details.png"));
        app.width=1024;app.height=720;app.updateUILayout();
        app.mouseX=Math.round(830*app.uiScale+app.uiOffsetX);app.mouseY=Math.round(775*app.uiScale+app.uiOffsetY);app.labMouseDragged();
        check(Math.abs(app.bodyDiagnosticTime/app.bodyDiagnosticDuration()-.75)<.003,"Scrubber respects scaled window coordinates");
        app.width=1280;app.height=840;app.updateUILayout();app.labDrag=-1;
        BodyAnalysis.Trace oldTrace=app.bodyTraceA;app.mouseX=280;app.mouseY=488;app.bodyDetailsMousePressed();
        check(app.bodyComparisonSeed==2&&app.bodyTraceA!=oldTrace&&app.bodyDiagnosticTime==0,"Seed change invalidates cached traces and time");
        while(!app.bodyTraceA.done||!app.bodyTraceB.done)app.tickBodyDiagnostics();
        app.mouseX=1150;app.mouseY=168;app.bodyDetailsMousePressed();check(!app.bodyDetails,"Return from detail view preserves comparison page");
        check(app.csvMetric(Double.NaN).isEmpty()&&app.csvMetric(2.5).equals("2.5"),"CSV uses blanks for unavailable metrics");
        System.out.println("BODY_COMPARISON_PDE_TEST_PASS checks="+checks);
    }
}
