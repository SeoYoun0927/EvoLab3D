import java.util.Arrays;
public class FourMuscleWalkTest {
    static int checks;
    static void check(boolean ok,String name){checks++;if(!ok)throw new AssertionError(name);}
    public static void main(String[] args){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
        EvoCore.Creature c=new EvoCore.Creature(EvoCore.Genome.starter(),p,new EvoCore.Terrain(0),true,true);
        EvoCore.Creature passive=new EvoCore.Creature(EvoCore.Genome.starter(),p,new EvoCore.Terrain(0),true,true);passive.musclesEnabled=false;
        int muscles=0;for(EvoCore.Link l:c.links)if(l.muscle)muscles++;
        check(muscles==4&&c.links.length==18,"Exactly four actuators and fourteen bones");
        double[] gaps=new double[4];int[] lifts=new int[4],landings=new int[4];boolean[] air=new boolean[4];
        double at5=0,at10=0,at14=0,at30=0,passive14=0;
        for(int t=1;t<=7200;t++){
            c.step();passive.step();
            if(t>168&&t<=1680)for(int i=0;i<4;i++){
                EvoCore.Node f=c.nodes[8+i];double gap=f.p.y-f.radius-c.terrain.height(f.p.x,f.p.z);
                gaps[i]=Math.max(gaps[i],gap);boolean now=gap>.025;
                if(now&&!air[i])lifts[i]++;if(!now&&air[i])landings[i]++;air[i]=now;
            }
            if(t==600)at5=c.distance;if(t==1200)at10=c.distance;
            if(t==1680){at14=c.distance;passive14=passive.distance;}
            if(t==3600)at30=c.distance;
        }
        check(at14>1.5&&at10-at5>.5,"Forward progress after settling, not just initial momentum");
        for(int i=0;i<4;i++)check(gaps[i]>.04&&lifts[i]>=2&&landings[i]>=1,"Foot "+i+" actually lifts and lands");
        check(at30-at14>1&&c.distance-at30>2,"Sustained walking through sixty seconds");
        check(!c.failed&&c.fallenSeconds==0,"No collapse during sixty second default walk");
        check(passive.energy==0&&Math.abs(passive.distance-passive14)<.001,"No sustained passive propulsion");
        EvoCore.Creature old=new EvoCore.Creature(EvoCore.Genome.starter(),JointLimitTest.previousBody(),new EvoCore.Terrain(0),true,true);
        for(int t=0;t<1680;t++)old.step();
        check(Math.abs(old.distance)<.1,"Reproduce previous stationary four-muscle body");
        System.out.printf("FOUR_MUSCLE_WALK old14=%.4f new14=%.4f new30=%.4f new60=%.4f m; tilt60=%.3f fallen=%.3f; passive14=%.4f passive60=%.4f%n",old.distance,at14,at30,c.distance,c.tiltRmsDegrees(),c.fallenSeconds,passive14,passive.distance);
        System.out.println("Foot clearance="+Arrays.toString(gaps)+" lift cycles="+Arrays.toString(lifts));
        for(int seed=0;seed<3;seed++){
            LabCore.Config cfg=new LabCore.Config(p,0,20261118L+97*seed,true,true,false,0);
            EvoCore.Evolution e=cfg.evolution(null);while(e.completedGenerations<12)e.step();
            EvoCore.Creature replay=new EvoCore.Creature(e.champion,p,new EvoCore.Terrain(0),true,true);
            for(int t=0;t<1680;t++)replay.step();
            check(replay.distance>2&&replay.fallenSeconds==0,"Trained four-muscle champion walks seed "+seed);
            check(replay.score()==e.bestScore,"Training exactly matches replay seed "+seed);
            System.out.printf("TRAIN seed=%d distance=%.4f tilt=%.3f fallen=%.3f%n",cfg.seed,replay.distance,replay.tiltRmsDegrees(),replay.fallenSeconds);
        }
        System.out.println("FOUR_MUSCLE_WALK_TEST_PASS checks="+checks);
    }
}
