import processing.core.*;
import processing.awt.PGraphicsJava2D;
import java.awt.Font;
import java.util.*;

/** Verify state isolation and measured-data rasterization, not just function calls. */
public class CourseVisualPdeTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    public static void main(String[] args){
        EvoLab3D app=new EvoLab3D();app.width=1280;app.height=840;
        app.uiFont=new PFont(new Font("Apple SD Gothic Neo",Font.PLAIN,18),true);
        PGraphicsJava2D canvas=new PGraphicsJava2D();canvas.setParent(app);canvas.setSize(1280,840);app.g=canvas;
        canvas.beginDraw();canvas.background(app.BG);canvas.colorMode(PConstants.RGB,255);
        int ordinary=app.color(100,150,200);
        int shortColor=app.muscleActivationColor(1),longColor=app.muscleActivationColor(-1);
        check(shortColor!=longColor,"Contraction and extension colors differ");
        check(app.muscleActivationColor(20)==shortColor&&app.muscleActivationColor(-20)==longColor,"Out-of-range activation clamps");
        check(app.color(100,150,200)==ordinary,"HSB helper restores caller RGB mode");
        // These are representative commands measured in a real default walk,
        // not the +/-1 endpoints that used to hide the mostly-green rendering.
        int relaxed=app.muscleActivationColor(-.045f),neutral=app.muscleActivationColor(.007f),contracted=app.muscleActivationColor(.20f);
        check((relaxed&255)-((relaxed>>16)&255)>150,"Small real extension is visibly blue");
        check(((contracted>>16)&255)-(contracted&255)>150,"Real contraction is visibly orange");
        check(Math.abs(((neutral>>16)&255)-(neutral&255))<40,"Near-rest command is neutral grey");
        check(app.muscleActivationColor(-.03f)==app.muscleActivationColor(.03f),"One-percent resting band does not flicker between active colors");
        app.noiseSeed(20261118L);int material=app.groundMaterialColor(3.25f,1.5f);
        check(material==app.groundMaterialColor(3.25f,1.5f),"World material is stable across frames and lanes");
        app.noiseSeed(20261118L);check(material==app.groundMaterialColor(3.25f,1.5f),"Noise seed recreates the material");
        app.randomSeed(123);float expected=app.random(1);app.randomSeed(123);app.groundMaterialColor(5,2);
        check(app.random(1)==expected,"Noise does not consume random() state");
        EvoCore.BodyPlan body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);
        app.bodyCompareA=body;app.bodyCompareB=body.copy();app.drawBodyComparison();
        float beforeX=app.screenX(17,29),beforeY=app.screenY(17,29);
        app.drawGaitCycle(1030,340,10,.45f,true,"앞 왼발");
        check(app.screenX(17,29)==beforeX&&app.screenY(17,29)==beforeY,"Cycle drawing restores transform");
        app.paragraph("첫 줄\n둘째 줄",50,100,120,50,13,18,app.TEXT);
        check(app.color(100,150,200)==ordinary,"Paragraph drawing keeps color mode intact");
        app.drawBodyComparison();canvas.endDraw();canvas.save(args[0]+"-cards.png");
        LabCore.Config config=new LabCore.Config(body,0,7,true,true,false,0,1);
        EvoCore.Genome genome=EvoCore.Genome.starter();EvoCore.Creature measured=config.creature(genome);
        for(int i=0;i<config.ticks();i++)measured.step();
        EvoCore.Snapshot result=new EvoCore.Snapshot(1,measured,measured.arrived?"goal":"timeout",1,measured.time);
        LabCore.Record r=new LabCore.Record("fixture","fixture","body-comparison","","visual","body-a",config.withGoal(0),genome,genome,result,
            Collections.<EvoCore.Snapshot>emptyList(),Collections.<Double>emptyList(),Collections.<Double>emptyList(),1,config);
        BodyAnalysis.Trace trace=new BodyAnalysis.Trace(r);while(!trace.done)trace.step();
        PImage raster=app.bodyContactRasterA.imageFor(trace,44,app.TEAL);raster.loadPixels();
        boolean[][] contacts=new boolean[4][504],sliding=new boolean[4][504];
        for(int j=0;j<trace.frames.size()-1;j++){
            BodyAnalysis.Frame f=trace.frames.get(j),next=trace.frames.get(j+1);
            int lo=(int)Math.floor(f.time/44*504),hi=(int)Math.ceil(next.time/44*504);
            for(int leg=0;leg<4;leg++)for(int x=lo;x<Math.min(504,hi);x++){
                contacts[leg][x]|=(f.contacts&(1<<leg))!=0;sliding[leg][x]|=(f.sliding&(1<<leg))!=0;
            }
        }
        for(int leg=0;leg<4;leg++)for(int x=0;x<504;x++){
            int want=sliding[leg][x]?app.CORAL:contacts[leg][x]?app.TEAL:app.BG;
            check(raster.pixels[x+leg*18*504]==want,"Raster encodes actual contact and slip samples");
        }
        check(raster.pixels[15*504]==0,"Gaps between feet are transparent");
        check(raster==app.bodyContactRasterA.imageFor(trace,44,app.TEAL),"Cursor redraw reuses cached image");
        check(trace.matches,"Visualization retains recorded physics result");
        for(int leg=0;leg<4;leg++)check(measured.gaitCycle(leg)>=0&&measured.gaitCycle(leg)<1,"Displayed gait phase is bounded");
        canvas.beginDraw();canvas.background(app.BG);app.drawBalanceSensors(measured);app.drawHelp();canvas.endDraw();canvas.save(args[0]+"-help.png");
        canvas.beginDraw();canvas.background(app.BG);app.drawBalanceSensors(measured);canvas.endDraw();canvas.save(args[0]+"-sensors.png");
        System.out.println("COURSE_VISUAL_PDE_TEST_PASS checks="+checks);
    }
}
