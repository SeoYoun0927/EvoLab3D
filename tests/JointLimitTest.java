import java.util.Random;
public class JointLimitTest {
    static EvoCore.BodyPlan previousBody(){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);p.design.mechanicsVersion=1;
        for(int i=0;i<4;i++){p.design.joints[4+i].x=p.design.joints[i].x+(i<2?-1:1)*p.height*.26/p.length;p.design.joints[8+i].x=p.design.joints[i].x;}
        return p;
    }
    static int checks;
    static void check(boolean ok,String name){checks++;if(!ok)throw new AssertionError(name);}
    static EvoCore.Creature run(boolean limits,boolean active,int ticks){
        EvoCore.BodyPlan p=previousBody();p.design.jointLimits=limits;
        EvoCore.Creature c=new EvoCore.Creature(EvoCore.Genome.starter(),p,new EvoCore.Terrain(0),true,true);c.musclesEnabled=active;
        for(int t=0;t<ticks;t++)c.step();return c;
    }
    public static void main(String[] args){
        EvoCore.Creature before=run(false,true,3600),after=run(true,true,3600),passive=run(true,false,3600);
        check(before.fallenSeconds>20,"Reproduce unconstrained four-muscle collapse");
        check(!after.failed&&after.fallenSeconds==0&&after.center().y>1,"Four-muscle starter stays upright for 30 seconds");
        check(!passive.failed&&passive.fallenSeconds==0&&passive.energy==0&&Math.abs(passive.distance)<.05,"Passive stops support body without actuator work or propulsion");
        int muscles=0;for(EvoCore.Link l:after.links)if(l.muscle)muscles++;
        check(muscles==4&&after.links.length==18,"No extra active or bone connections");
        check(before.jointStops.length==0&&after.jointStops.length==20,"Versioned passive limits");
        // Every bound is constant over the episode, independently of genome phase.
        EvoCore.Creature fresh=run(true,true,0);
        for(int i=0;i<fresh.jointStops.length;i++){EvoCore.JointStop a=fresh.jointStops[i],b=after.jointStops[i];check(a.low==b.low&&a.high==b.high,"Stops never animate target geometry");}
        int episodes=0;
        for(int terrain=0;terrain<3;terrain++)for(int shape=0;shape<3;shape++)for(int seed=0;seed<4;seed++)for(boolean free:new boolean[]{false,true}){
            EvoCore.BodyPlan p=shape==0?new EvoCore.BodyPlan():shape==1?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);p.design=BodyDesign.standard(p);
            EvoCore.Creature c=new EvoCore.Creature(EvoCore.Genome.random(new Random(918+seed)),p,new EvoCore.Terrain(terrain),true,true,free,0);
            for(int t=0;t<3600;t++){
                if(t==360)c.push(0,.35);if(t==720)c.push(0,-.35);c.step();
                if(c.failed)throw new AssertionError("Joint limit instability");
            }
            check(Double.isFinite(c.score()),"Finite stressed joint-limit episode");episodes++;
        }
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
        LabCore.Config cfg=new LabCore.Config(p,0,20261118L,true,true,false,0);
        EvoCore.Evolution e=cfg.evolution(null);while(e.completedGenerations<5)e.step();
        check(LabCore.evaluate(cfg,e.champion).score==e.bestScore,"Stable body training exact replay");
        System.out.printf("JOINT_LIMITS 30s fallen before=%.3f after=%.3f; height before=%.3f after=%.3f; passive effort=%.3f drift=%.3f; stress episodes=%d%n",before.fallenSeconds,after.fallenSeconds,before.center().y,after.center().y,passive.energy,passive.distance,episodes);
        System.out.println("JOINT_LIMIT_TEST_PASS checks="+checks);
    }
}
