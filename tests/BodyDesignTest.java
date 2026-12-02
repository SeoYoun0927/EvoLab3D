import java.util.*;
public class BodyDesignTest {
    static int checks;
    static void check(boolean b,String text){checks++;if(!b)throw new AssertionError(text);}
    static EvoCore.Creature run(EvoCore.BodyPlan p,EvoCore.Genome g,int terrain,boolean muscle){
        EvoCore.Creature c=new EvoCore.Creature(g,p,new EvoCore.Terrain(terrain),true,true,false,0);c.musclesEnabled=muscle;
        for(int i=0;i<1680;i++)c.step();check(!c.failed&&Double.isFinite(c.score()),"Designed body physics finite");return c;
    }
    public static void main(String[] args){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);p.design.validate(p);
        check(p.design.connections.size()==18,"Default has 14 bones and exactly 4 basic muscles");
        EvoCore.Creature original=new EvoCore.Creature(EvoCore.Genome.starter(),new EvoCore.BodyPlan(),new EvoCore.Terrain(0));
        int muscleCount=0;
        for(BodyDesign.Connection c:p.design.connections)if(c.muscle){
            muscleCount++;boolean found=false;
            for(EvoCore.Link link:original.links)if(link.muscle&&link.visible&&link.a==c.a&&link.b==c.b)found=true;
            check(found,"Default muscle belongs to original model");
        }
        check(muscleCount==4,"No additional default muscles");
        EvoCore.BodyPlan copy=p.copy();copy.design.joints[0].x+=.1;copy.design.connections.get(14).strength=.3;
        check(!BodyDesign.same(copy.design,p.design)&&p.design.joints[0].x==.5,"Deep body copy");
        EvoCore.Creature passive=run(p,EvoCore.Genome.starter(),0,false);
        double passiveSettled=passive.distance;for(int t=0;t<1920;t++)passive.step();
        check(passive.energy==0&&Math.abs(passive.distance-passiveSettled)<.001,"Passive body stops after gravity settling without muscle work");
        for(EvoCore.Link l:passive.links)check(Math.abs(passive.nodes[l.a].p.distance(passive.nodes[l.b].p)-l.rest)<.03,"Passive resting geometry");
        EvoCore.Creature standard=run(p,EvoCore.Genome.starter(),0,true);
        EvoCore.BodyPlan weaker=p.copy();for(BodyDesign.Connection c:weaker.design.connections)if(c.muscle)c.strength=.15;
        EvoCore.Creature weak=run(weaker,EvoCore.Genome.starter(),0,true);
        check(Math.abs(weak.distance-standard.distance)>.001,"Muscle strength changes real behavior");
        EvoCore.BodyPlan locked=p.copy();for(BodyDesign.Connection c:locked.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
        EvoCore.Creature fixed=run(locked,EvoCore.Genome.starter(),0,true);
        double fixedSettled=fixed.distance;for(int t=0;t<1920;t++)fixed.step();
        check(fixed.energy==0&&Math.abs(fixed.distance-fixedSettled)<.001,"Zero muscle range prevents sustained actuation");
        EvoCore.BodyPlan invalid=p.copy();invalid.design.connections.remove(invalid.design.find(0,4));
        check(!invalid.design.problem(invalid).isEmpty(),"Disconnected leg rejected");
        try{run(invalid,EvoCore.Genome.starter(),0,true);throw new AssertionError("Invalid plan accepted");}catch(IllegalArgumentException expected){}
        invalid=p.copy();invalid.design.joints[1]=invalid.design.joints[0].copy();check(!invalid.design.problem(invalid).isEmpty(),"Overlapping joints rejected");
        invalid=p.copy();invalid.design.connections.get(0).strength=Double.NaN;check(!invalid.design.problem(invalid).isEmpty(),"Nonfinite settings rejected");
        EvoCore.BodyPlan moved=p.copy();moved.design.joints[4].x-=.08;moved.design.joints[5].x-=.08;
        int remove=moved.design.find(0,8);moved.design.connections.remove(remove);moved.design.connections.add(new BodyDesign.Connection(4,9,true));moved.design.validate(moved);
        EvoCore.Creature changed=run(moved,EvoCore.Genome.starter(),0,true);
        check(Math.abs(changed.distance-standard.distance)>.001,"Joint and connection edits change physics");
        for(int terrain=0;terrain<3;terrain++)for(int shape=0;shape<3;shape++)for(int seed=0;seed<4;seed++){
            EvoCore.BodyPlan q=shape==0?p.copy():shape==1?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);
            q.design=BodyDesign.standard(q);q.design.joints[4].x-=.025*seed;q.design.joints[5].x-=.025*seed;
            for(BodyDesign.Connection c:q.design.connections)if(c.muscle){c.contraction=.1+seed*.1;c.extension=.05+seed*.07;c.strength=.25+seed*.25;}
            run(q,EvoCore.Genome.random(new Random(501+seed)),terrain,true);
        }
        LabCore.Config cfg=new LabCore.Config(moved,0,20261118L,true,true,false,0);
        check(BodyDesign.same(cfg.body.design,moved.design),"Lab preserves morphology");
        EvoCore.Evolution e=cfg.evolution(null);while(e.completedGenerations<3)e.step();
        check(Math.abs(LabCore.evaluate(cfg,e.champion).score-e.bestScore)<1e-10,"Designed champion exact replay");
        for(EvoCore.Snapshot s:e.snapshots)check(Math.abs(LabCore.evaluate(cfg,s.genome).score-s.score)<1e-10,"Designed timeline exact replay");
        LabCore.Record record=LabCore.capture("test","body","",cfg,e);
        for(LabCore.Task task:LabCore.transferTests(record))check(BodyDesign.same(task.config.body.design,moved.design),"Transfer preserves morphology");
        for(LabCore.Task task:LabCore.strategyComparison(cfg,2))check(BodyDesign.same(task.config.body.design,moved.design),"Strategy preserves morphology");
        for(LabCore.Task task:LabCore.adaptationComparison(record,1,2))check(BodyDesign.same(task.config.body.design,moved.design),"Adaptation preserves morphology");
        System.out.printf("DESIGNED_BODY passive=%.4f m standard=%.4f m weak=%.4f m edited=%.4f m champion=%.4f%n",passive.distance,standard.distance,weak.distance,changed.distance,e.bestScore);
        System.out.println("BODY_DESIGN_TEST_PASS checks="+checks);
    }
}
