import java.util.Random;

public class WalkTest {
    static void check(boolean ok,String message) {if(!ok) throw new AssertionError(message);}
    static class Sample {
        EvoCore.Creature body;
        double bob,contacts,slip,maxGroundHeight;
    }
    static Sample measure(EvoCore.Genome genome,EvoCore.BodyPlan plan,int terrain,boolean walk,boolean balance,int ticks) {
        Sample result=new Sample();
        EvoCore.Creature c=new EvoCore.Creature(genome,plan,new EvoCore.Terrain(terrain),balance,walk);
        double min=100,max=-100;int count=0;
        for(int t=0;t<ticks;t++) {
            c.step();check(!c.failed,"Physics failed in walk sample");
            if(t>168) {
                double height=c.center().y-c.terrain.height(c.center().x,c.center().z);
                min=Math.min(min,height);max=Math.max(max,height);result.contacts+=c.contactCount;count++;
            }
            if(walk&&t>168) {
                int swings=0;for(boolean stance:c.stance)if(!stance)swings++;
                check(swings<=1,"Coordinated walk lifted multiple legs");
            }
            for(EvoCore.Node n:c.nodes) {
                double ground=c.terrain.height(n.p.x,n.p.z);
                if(n.foot) result.maxGroundHeight=Math.max(result.maxGroundHeight,ground);
                check(n.p.y>=ground+n.radius-.012,"Ground penetration");
            }
        }
        result.body=c;result.bob=max-min;result.contacts/=count;result.slip=c.footSlip;
        return result;
    }
    public static void main(String[]args) {
        EvoCore.BodyPlan plan=new EvoCore.BodyPlan();
        Sample old=measure(EvoCore.Genome.starter(),plan,0,false,true,840);
        Sample walk=measure(EvoCore.Genome.starter(),plan,0,true,true,840);
        check(walk.body.distance>.4,"Walk failed to move forward");
        check(walk.bob<old.bob*.5,"Walk did not reduce vertical bouncing");
        check(walk.contacts>3,"Walk has insufficient measured foot support");
        check(walk.body.tiltRmsDegrees()<old.body.tiltRmsDegrees(),"Walk posture worsened");
        System.out.printf("STARTER 7s old/walk bob=%.4f/%.4f m support=%.3f/%.3f tilt=%.3f/%.3f distance=%.3f/%.3f%n",old.bob,walk.bob,old.contacts,walk.contacts,old.body.tiltRmsDegrees(),walk.body.tiltRmsDegrees(),old.body.distance,walk.body.distance);
        EvoCore.Creature passive=new EvoCore.Creature(EvoCore.Genome.starter(),plan,new EvoCore.Terrain(0),true,true);
        passive.musclesEnabled=false;for(int t=0;t<1680;t++)passive.step();
        check(Math.abs(passive.distance)<.1&&passive.energy<1e-12,"Walk introduced passive propulsion");
        int count=0;
        for(int terrain=0;terrain<3;terrain++) for(int shape=0;shape<3;shape++) for(int seed=710;seed<716;seed++) {
            EvoCore.BodyPlan body=shape==0?plan:shape==1?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);
            for(boolean balance:new boolean[]{false,true}) {
                Sample sample=measure(EvoCore.Genome.random(new Random(seed)),body,terrain,true,balance,1680);
                check(Double.isFinite(sample.body.score()),"Non-finite score");count++;
            }
        }
        System.out.println("WALK_STABILITY episodes="+count+" terrains=3 shapes=3 feedback=ON/OFF");
        for(int terrain=0;terrain<3;terrain++) {
            EvoCore.Evolution e=new EvoCore.Evolution(20261118L,plan,new EvoCore.Terrain(terrain),true,true);
            while(e.completedGenerations<12)e.step();
            Sample champion=measure(e.champion,plan,terrain,true,true,1680);
            check(e.bestScore>e.bestHistory.get(0),"Walk evolution failed to improve");
            check(Math.abs(champion.body.score()-e.bestScore)<1e-10,"Walk replay differs from training");
            Sample repeat=measure(e.champion,plan,terrain,true,true,1680);
            check(champion.body.score()==repeat.body.score(),"Walk replay not deterministic");
            Sample longRun=measure(e.champion,plan,terrain,true,true,3600);
            check(terrain==0||longRun.maxGroundHeight>.02,"Long run never contacted raised terrain");
            System.out.printf("WALK_TRAIN terrain=%d first=%.3f best=%.3f dist=%.3f bob=%.3f tilt=%.3f longDistance=%.3f%n",terrain,e.bestHistory.get(0),e.bestScore,champion.body.distance,champion.bob,champion.body.tiltRmsDegrees(),longRun.body.distance);
        }
        System.out.println("WALK_TEST_PASS");
    }
}
