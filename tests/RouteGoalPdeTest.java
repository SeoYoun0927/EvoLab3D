import processing.core.*;
import processing.awt.PGraphicsJava2D;
import java.awt.Font;

/** Exercise the compiled Processing UI and notebook format for the new objective. */
public class RouteGoalPdeTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    public static void main(String[] args){
        EvoLab3D app=new EvoLab3D();app.width=1280;app.height=840;
        check(app.objective==EvoCore.ROUTE_OBJECTIVE&&app.labGoal==EvoCore.ROUTE_OBJECTIVE,"Fresh startup selects route training");
        app.uiFont=new PFont(new Font("Apple SD Gothic Neo",Font.PLAIN,18),true);
        app.numberFont=app.uiFont;
        PGraphicsJava2D canvas=new PGraphicsJava2D();canvas.setParent(app);canvas.setSize(1280,840);app.g=canvas;
        app.body.design=BodyDesign.standard(app.body);
        LabCore.Config cfg=new LabCore.Config(app.body,0,20261118L,true,true,false,EvoCore.ROUTE_OBJECTIVE,5);
        app.evolution=cfg.evolution(null);
        while(!app.evolution.goalReached)app.evolution.step();
        LabCore.Record record=LabCore.capture("route","route","",cfg,app.evolution);
        LabCore.Record copy=app.readRecord(app.recordJSON(record));
        check(copy.config.objective==EvoCore.ROUTE_OBJECTIVE&&copy.result.outcome.equals("goal"),"New objective survives notebook JSON");
        EvoCore.Snapshot result=LabCore.evaluate(copy.config,copy.champion);
        check(result.duration==copy.result.duration&&result.score==copy.result.score,"Restored route record reproduces actual time and score");
        EvoCore.Snapshot offRoute=new EvoCore.Snapshot(1,app.evolution.goalWinner,"offroute",5,12);
        check(app.readSnapshot(app.snapshotJSON(offRoute)).outcome.equals("offroute"),"Route termination reason survives JSON");
        EvoCore.Creature failed=cfg.creature(EvoCore.Genome.starter());failed.failed=true;
        EvoCore.Snapshot failedSnapshot=new EvoCore.Snapshot(1,failed,"failed",5,0);
        check(app.readSnapshot(app.snapshotJSON(failedSnapshot)).score==failed.score(),"Failure scores stay within the saved format bounds");
        app.labOpen=true;app.labPage=0;
        app.mouseX=240;app.mouseY=330;app.labMousePressed();check(app.labGoal==1,"Existing stability option remains selectable");
        app.mouseX=535;app.mouseY=330;app.labMousePressed();check(app.labGoal==EvoCore.ROUTE_OBJECTIVE,"Route objective is selectable in the fourth tab");
        check(app.draftLabConfig().objective==EvoCore.ROUTE_OBJECTIVE,"Selected objective reaches training configuration");
        canvas.beginDraw();app.drawLab();canvas.endDraw();canvas.save(args[0]+"-lab.png");
        app.labOpen=false;app.mode=0;
        canvas.beginDraw();canvas.background(app.BG);app.drawHeader();app.drawViewportLabels(app.evolution.goalWinner);app.drawMetrics(app.evolution.goalWinner);app.drawTransport();canvas.endDraw();canvas.save(args[0]+"-metrics.png");
        check(app.terminationLabel("offroute").equals("중심 경로 이탈"),"Route failure has a readable UI label");
        System.out.println("ROUTE_GOAL_PDE_TEST_PASS checks="+checks);
    }
}
