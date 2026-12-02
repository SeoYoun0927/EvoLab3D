import java.util.Random;

/** Matched-controller comparisons, including held-out seeds and lateral impulses. */
public class BalanceTest {
    static void require(boolean ok,String message) {
        if(!ok) throw new AssertionError(message);
    }
    static EvoCore.Creature episode(EvoCore.Genome genome,EvoCore.BodyPlan body,int terrain,boolean feedback,boolean push) {
        EvoCore.Creature c=new EvoCore.Creature(genome,body,new EvoCore.Terrain(terrain),feedback);
        for(int tick=0;tick<840;tick++) {
            if(push&&(tick==240||tick==480)) c.push(0,tick==240?1:-1);
            c.step();
            require(Double.isFinite(c.pitch)&&Double.isFinite(c.roll),"Attitude sensor became non-finite");
            require(c.contactCount>=0&&c.contactCount<=4,"Invalid contact count");
            require(c.balanceActivity>=0&&c.balanceActivity<=1,"Unbounded feedback output");
        }
        require(!c.failed&&Double.isFinite(c.score()),"Feedback simulation became unstable");
        return c;
    }
    public static void main(String[] args) {
        EvoCore.BodyPlan body=new EvoCore.BodyPlan();
        EvoCore.Genome starter=EvoCore.Genome.starter();
        EvoCore.Creature off=episode(starter,body,0,false,false),on=episode(starter,body,0,true,false);
        require(Math.abs(off.distance-1.866983)<.000001,"Legacy controller changed");
        require(on.tiltRmsDegrees()<off.tiltRmsDegrees(),"Starter balance did not reduce tilt");
        System.out.printf("STARTER OFF/ON tilt=%.3f/%.3f degrees distance=%.3f/%.3f m%n",off.tiltRmsDegrees(),on.tiltRmsDegrees(),off.distance,on.distance);
        EvoCore.Creature repeat=episode(starter,body,0,true,false);
        require(on.score()==repeat.score()&&on.tiltSquaredTime==repeat.tiltSquaredTime,"Feedback not deterministic");
        EvoCore.Creature pushed=episode(starter,body,0,true,true),pushedAgain=episode(starter,body,0,true,true);
        require(pushed.score()==pushedAgain.score(),"Impulse replay not deterministic");
        EvoCore.Creature passive=new EvoCore.Creature(starter,body,new EvoCore.Terrain(0),true);
        passive.musclesEnabled=false;
        for(int i=0;i<840;i++) passive.step();
        require(Math.abs(passive.distance)<.1&&passive.energy<1e-12&&passive.balanceActivity==0,"Feedback bypassed disabled muscles");
        EvoCore.Creature airborne=new EvoCore.Creature(starter,body,new EvoCore.Terrain(0),true);
        for(EvoCore.Node n:airborne.nodes) n.p.y+=3;
        airborne.step();require(airborne.contactCount==0,"Airborne feet reported support");
        boolean rejected=false;
        try {on.push(Double.NaN,0);} catch(IllegalArgumentException e) {rejected=true;}
        require(rejected,"Invalid external impulse accepted");
        // These genomes were not used to choose gains. No promise of improvement
        // on each individual: report both failures and the aggregate tradeoff.
        for(boolean disturbance:new boolean[]{false,true}) {
            double[] tilt=new double[2],fallen=new double[2],distance=new double[2];int wins=0,count=0;
            for(int terrain=0;terrain<3;terrain++) for(int shape=0;shape<3;shape++) for(int seed=600;seed<608;seed++) {
                EvoCore.BodyPlan p=shape==0?body:shape==1?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);
                EvoCore.Genome genome=EvoCore.Genome.random(new Random(seed));
                EvoCore.Creature a=episode(genome,p,terrain,false,disturbance),b=episode(genome,p,terrain,true,disturbance);
                EvoCore.Creature[] pair={a,b};
                for(int i=0;i<2;i++) {tilt[i]+=pair[i].tiltRmsDegrees();fallen[i]+=pair[i].fallenSeconds;distance[i]+=pair[i].distance;}
                if(b.tiltRmsDegrees()<a.tiltRmsDegrees()) wins++;
                count++;
            }
            System.out.printf("HELD_OUT push=%s pairs=%d OFF/ON tilt=%.3f/%.3f fallen=%.3f/%.3f distance=%.3f/%.3f tiltWins=%d%n",disturbance,count,tilt[0]/count,tilt[1]/count,fallen[0]/count,fallen[1]/count,distance[0]/count,distance[1]/count,wins);
        }
        EvoCore.Evolution training=new EvoCore.Evolution(20261118L,body,new EvoCore.Terrain(0),true);
        while(training.completedGenerations<12) training.step();
        EvoCore.Creature champion=episode(training.champion,body,0,true,false);
        require(Math.abs(champion.score()-training.bestScore)<1e-10,"Balanced champion replay differs from training");
        require(training.bestScore>training.bestHistory.get(0),"Feedback evolution did not improve");
        for(EvoCore.Creature c:training.population) require(c.balanceEnabled,"Next generation lost feedback setting");
        System.out.printf("BALANCED_EVOLUTION first=%.3f best=%.3f tilt=%.3f distance=%.3f%n",training.bestHistory.get(0),training.bestScore,champion.tiltRmsDegrees(),champion.distance);
        System.out.println("BALANCE_TEST_PASS");
    }
}
