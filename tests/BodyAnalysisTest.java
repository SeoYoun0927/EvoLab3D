import java.util.*;
public class BodyAnalysisTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    static void near(double a,double b,String why){check(Math.abs(a-b)<1e-8,why+": "+a+" != "+b);}
    static LabCore.Record record(String batch,String group,long seed,EvoCore.Snapshot result,LabCore.Config c){
        return new LabCore.Record(batch+group+seed,"fixture","body-comparison","",batch,group,c.with(seed,false).withGoal(0),result.genome,result.genome,result,
            Collections.<EvoCore.Snapshot>emptyList(),Collections.<Double>emptyList(),Collections.<Double>emptyList(),2,c.with(seed,false));
    }
    public static void main(String[] args){
        BodyAnalysis.Stats stats=new BodyAnalysis.Stats();check(Double.isNaN(stats.sd()),"No fabricated spread for empty samples");
        stats.add(1);check(Double.isNaN(stats.sd()),"Single sample spread is unknown");stats.add(2);stats.add(3);stats.add(Double.NaN);
        near(stats.mean,2,"Mean");near(stats.sd(),1,"Sample rather than population deviation");check(stats.n==3,"Invalid metrics excluded");
        EvoCore.BodyPlan body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);
        LabCore.Config config=new LabCore.Config(body,0,7,true,true,false,0,5);
        EvoCore.Genome genome=config.evolution(null).baseline;
        EvoCore.Snapshot s1=new EvoCore.Snapshot(2,genome,1,4,2,1,8,.2,10,"timeout",5);
        EvoCore.Snapshot s2=new EvoCore.Snapshot(2,genome,2,6,3,3,6,.4,10,"goal",5);
        near(BodyAnalysis.costPerMetre(s1),2,"Effort uses net forward metres");
        check(Double.isNaN(BodyAnalysis.costPerMetre(new EvoCore.Snapshot(1,genome,0,.249,0,0,0,0,10))),"Stationary body is not zero-cost locomotion");
        check(Double.isNaN(BodyAnalysis.costPerMetre(new EvoCore.Snapshot(1,genome,0,-2,0,0,2,0,10))),"Backward progress cannot produce negative effort ratio");
        check(Double.isNaN(BodyAnalysis.speed(new EvoCore.Snapshot(1,genome,0,1,0,0,1,0))),"Old missing durations remain unavailable");
        List<LabCore.Record> records=new ArrayList<LabCore.Record>();
        records.add(record("batch","body-a",7,s1,config));records.add(record("batch","body-b",7,s2,config));
        records.add(record("batch","body-a",104,s2,config));records.add(record("other","body-b",7,s1,config));
        BodyAnalysis.Report report=new BodyAnalysis.Report(records,"batch");
        check(report.a.count==2&&report.b.count==1&&report.matched==1,"Partial batches report unequal n; comparison uses matched pairs only");
        near(report.speedDelta.mean,.2,"Paired speed difference ignores unmatched faster trial");near(report.fallenDelta.mean,2,"Fall trade-off preserved");
        near(report.costDelta.mean,-1,"Paired cost per metre difference");check(report.successDelta==1,"Paired success count");
        check(new BodyAnalysis.Report(records,"missing").pairs.isEmpty(),"No cross-batch leakage");
        BodyAnalysis.Strides strides=new BodyAnalysis.Strides();
        boolean[] down={true,true,true,true},up={false,false,false,false};
        double[] x={0,0,0,0};
        strides.observe(.1,down,x);strides.observe(.2,down,x);check(strides.left.n==0,"Initial settling ignored");
        strides.observe(.8,down,x);strides.observe(.86,down,x);
        strides.observe(.9,up,x);strides.observe(.92,down,x);strides.observe(.98,down,x);
        check(strides.left.n==0&&Double.isNaN(strides.difference()),"Contact chatter is not a stride");
        strides.observe(1,up,x);strides.observe(1.09,up,x);
        double[] advanced={.4,.6,.4,.6};strides.observe(1.2,down,advanced);strides.observe(1.26,down,advanced);
        check(strides.left.n==2&&strides.right.n==2,"One confirmed swing per foot");near(strides.difference(),.2,"Known left-right stride asymmetry");
        for(int variant=0;variant<2;variant++){
            EvoCore.BodyPlan p=body.copy();if(variant==1)for(BodyDesign.Connection c:p.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
            LabCore.Config c=new LabCore.Config(p,0,7,true,true,false,0,1);
            EvoCore.Creature measured=c.creature(genome);for(int i=0;i<c.ticks();i++)measured.step();
            EvoCore.Snapshot result=new EvoCore.Snapshot(2,measured,measured.arrived?"goal":"timeout",1,measured.arrived?measured.time:c.ticks()*EvoCore.DT);
            LabCore.Record r=record("trace","body-a",7,result,c);
            double[] genes=r.champion.genes.clone();BodyAnalysis.Trace trace=new BodyAnalysis.Trace(r);
            while(!trace.done)trace.step();check(trace.matches,"Rebuilt trace preserves recorded score, slip and tilt");
            check(Arrays.equals(genes,r.champion.genes),"Analysis leaves stored genome unchanged");
            near(trace.creature.center().x,measured.center().x,"Trace replay follows same physics");
            near(trace.end(),measured.time,"Trace stops at actual goal or timeout");
            check(trace.frames.size()<=2+Math.ceil(c.ticks()/6.0),"Bounded 20 Hz sampling");
            BodyAnalysis.Trace other=new BodyAnalysis.Trace(r);while(!other.done)for(int i=0;i<17;i++)other.step();
            check(trace.frames.size()==other.frames.size(),"Frame scheduling does not change samples");
            for(int i=0;i<trace.frames.size();i++){
                BodyAnalysis.Frame f=trace.frames.get(i),g=other.frames.get(i);
                check(f.contacts==g.contacts&&f.sliding==g.sliding&&f.tilt==g.tilt,"Deterministic diagnostic frame");
                check((f.sliding&~f.contacts)==0,"Slip highlight only when foot contacts ground");
            }
            near(trace.at(999).time,trace.end(),"Cursor after arrival holds actual terminal frame");
            check(trace.at(1.234).time<=1.234,"Scrub never selects a future sample");
            if(variant==0)check(trace.strides.left.n>0&&trace.strides.right.n>0,"Walking yields measured strides on both sides");
            else check(trace.creature.energy==0&&Double.isNaN(BodyAnalysis.costPerMetre(result)),"Locked body has no misleading per-metre efficiency");
        }
        System.out.println("BODY_ANALYSIS_TEST_PASS checks="+checks);
    }
}
