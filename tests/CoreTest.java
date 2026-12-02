import java.util.Random;

public class CoreTest {
    private static void require(boolean condition,String message) {
        if (!condition) throw new AssertionError(message);
    }
    private static EvoCore.Creature evaluate(EvoCore.Genome g,EvoCore.BodyPlan b,int terrain) {
        EvoCore.Creature c=new EvoCore.Creature(g,b,new EvoCore.Terrain(terrain));
        for (int i=0;i<840;i++) c.step();
        return c;
    }
    public static void main(String[] args) {
        EvoCore.BodyPlan plan=new EvoCore.BodyPlan();
        EvoCore.Creature starter=evaluate(EvoCore.Genome.starter(),plan,0);
        System.out.printf("STARTER distance=%.6f score=%.6f effort=%.3f center=(%.2f, %.2f, %.2f) failed=%s%n",
                starter.distance,starter.score(),starter.energy,starter.center().x,starter.center().y,starter.center().z,starter.failed);
        require(!starter.failed,"Starter physics failed");
        EvoCore.Creature passive=new EvoCore.Creature(EvoCore.Genome.starter(),plan,new EvoCore.Terrain(0));
        passive.musclesEnabled=false;
        for(int i=0;i<840;i++) passive.step();
        require(Math.abs(passive.distance)<.10,"Passive body gained unexplained propulsion");
        require(passive.energy<1e-12,"Disabled actuators consumed effort");
        System.out.printf("PASSIVE displacement=%.6f m (no forward force or animation)%n",passive.distance);
        for (int mode=0;mode<3;mode++) {
            Random rng=new Random(12);
            double min=1e9,max=-1e9;
            for (int j=0;j<12;j++) {
                EvoCore.BodyPlan p=j<4?plan:j<8?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);
                EvoCore.Creature c=evaluate(EvoCore.Genome.random(rng),p,mode);
                require(!c.failed,"Physics failed on mode="+mode+" creature="+j);
                require(Double.isFinite(c.score()),"Non-finite score");
                for(EvoCore.Node n:c.nodes) require(n.p.y>=c.terrain.height(n.p.x,n.p.z)+n.radius-.012,"Ground penetration");
                min=Math.min(min,c.score()); max=Math.max(max,c.score());
            }
            System.out.printf("STABILITY terrain=%d scores=[%.3f, %.3f] 12 creatures PASS%n",mode,min,max);
        }
        EvoCore.Creature repeat=evaluate(EvoCore.Genome.starter(),plan,0);
        require(Double.doubleToLongBits(starter.score())==Double.doubleToLongBits(repeat.score()),"Simulation not reproducible");
        boolean rejected=false;
        try { new EvoCore.Genome(new double[]{1,2}); } catch(IllegalArgumentException e){ rejected=true; }
        require(rejected,"Invalid genome accepted");
        double[] invalid=EvoCore.Genome.starter().genes.clone(); invalid[0]=Double.NaN;
        rejected=false;
        try { new EvoCore.Genome(invalid); } catch(IllegalArgumentException e){ rejected=true; }
        require(rejected,"Non-finite gene accepted");
        EvoCore.Evolution twinA=new EvoCore.Evolution(81L,plan,new EvoCore.Terrain(0));
        EvoCore.Evolution twinB=new EvoCore.Evolution(81L,plan,new EvoCore.Terrain(0));
        for(int i=0;i<1680;i++) { twinA.step(); twinB.step(); }
        require(twinA.bestScore==twinB.bestScore,"Seeded optimizer not reproducible");
        for(int i=0;i<EvoCore.GENE_COUNT;i++)
            require(twinA.champion.genes[i]==twinB.champion.genes[i],"Seeded champion genes differ");
        EvoCore.Evolution evolution=new EvoCore.Evolution(20261118L,plan,new EvoCore.Terrain(0));
        long start=System.nanoTime();
        int generations=args.length>0?Integer.parseInt(args[0]):12;
        double initial=0,previous=-1e9;
        while(evolution.completedGenerations<generations) {
            int old=evolution.completedGenerations;
            evolution.step();
            if(old!=evolution.completedGenerations) {
                double current=evolution.bestScore;
                if(old==0) initial=current;
                require(current>=previous-1e-10,"Elitism regressed"); previous=current;
                System.out.printf("GENERATION %d best=%.6f mean=%.6f%n",evolution.completedGenerations,current,evolution.lastMean);
            }
        }
        EvoCore.Creature best=evaluate(evolution.champion,plan,0);
        require(Math.abs(best.score()-evolution.bestScore)<1e-10,"Champion replay differs from training");
        if(generations>=10) require(evolution.bestScore>initial+.05,"No optimizer improvement");
        System.out.printf("CHAMPION distance=%.6f score=%.6f effort=%.3f drift=%.3f fallen=%.3f%n",best.distance,best.score(),best.energy,best.lateralDrift,best.fallenSeconds);
        System.out.printf("PASS elapsed=%.2fs generations=%d%n",(System.nanoTime()-start)/1e9,generations);
    }
}
