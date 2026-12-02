import java.util.Arrays;

/** Immutable display-only placement for a complete pair of deterministic replays. */
public final class ComparisonLayout {
    public final float mainMin,mainMax,referenceMin,referenceMax,offset;
    public final double seconds;
    private final Settings main,reference;

    public ComparisonLayout(EvoCore.Creature a,EvoCore.Creature b,double seconds){
        if(a==null||b==null||!Double.isFinite(seconds)||seconds<=0||seconds>180)
            throw new IllegalArgumentException("Invalid comparison interval");
        this.seconds=seconds;main=new Settings(a);reference=new Settings(b);
        float[] first=extent(main,seconds),second=extent(reference,seconds);
        mainMin=first[0];mainMax=first[1];referenceMin=second[0];referenceMax=second[1];
        offset=mainMax-referenceMin+.65f;
    }

    public boolean matches(EvoCore.Creature a,EvoCore.Creature b,double duration){
        return seconds==duration&&main.matches(a)&&reference.matches(b);
    }

    private static float[] extent(Settings settings,double seconds){
        // Separate creatures: measuring display bounds never steps the visible simulation.
        EvoCore.Creature probe=settings.create();
        double low=probe.goalZ()-1.9,high=probe.goalZ()+1.9; // Include finish line and label.
        int ticks=(int)Math.ceil(seconds/EvoCore.DT);
        for(int t=0;t<=ticks;t++){
            for(EvoCore.Node n:probe.nodes)if(Double.isFinite(n.p.z)){
                low=Math.min(low,n.p.z-.75);high=Math.max(high,n.p.z+.75);
            }
            if(t==ticks||probe.failed||probe.arrived)break;
            probe.step();
        }
        // Round once for a regular ground mesh, never again while feet are moving.
        return new float[]{(float)(Math.floor(low*2)*.5),(float)(Math.ceil(high*2)*.5)};
    }

    private static final class Settings {
        final EvoCore.Genome genome;
        final EvoCore.BodyPlan plan;
        final int terrain,objective;
        final boolean balance,natural,free,muscles;
        final double goal;
        Settings(EvoCore.Creature c){
            genome=c.genome.copy();plan=c.plan.copy();terrain=c.terrain.mode;
            objective=c.objective;balance=c.balanceEnabled;natural=c.naturalGait;
            free=c.freeGait;muscles=c.musclesEnabled;goal=c.goalDistance();
        }
        EvoCore.Creature create(){
            EvoCore.Creature c=new EvoCore.Creature(genome,plan,new EvoCore.Terrain(terrain),balance,natural,free,objective).withGoal(goal);
            c.musclesEnabled=muscles;return c;
        }
        boolean matches(EvoCore.Creature c){
            return c!=null&&terrain==c.terrain.mode&&objective==c.objective&&balance==c.balanceEnabled
                &&natural==c.naturalGait&&free==c.freeGait&&muscles==c.musclesEnabled&&goal==c.goalDistance()
                &&plan.length==c.plan.length&&plan.width==c.plan.width&&plan.height==c.plan.height
                &&Arrays.equals(genome.genes,c.genome.genes)&&BodyDesign.same(plan.design,c.plan.design);
        }
    }
}
