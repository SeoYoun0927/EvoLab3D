import java.util.*;

public class LabTest {
    static int checks;
    static void check(boolean ok,String name){if(!ok)throw new AssertionError(name);checks++;}
    static boolean same(EvoCore.Genome a,EvoCore.Genome b){return Arrays.equals(a.genes,b.genes);}
    static void finish(LabCore.Batch b){double p=0;while(!b.done()){b.step();double n=b.progress();check(n+1e-10>=p,"Monotonic batch progress");p=n;}check(b.progress()==1,"Completed progress");}
    public static void main(String[] args){
        LabCore.Config c=new LabCore.Config(new EvoCore.BodyPlan(),0,20261118L,true,true,false,0);
        new LabCore.Config(new EvoCore.BodyPlan(1.3f,.7f,1.7f),0,1,true,true,false,0);
        ArrayList<LabCore.Task> tasks=LabCore.strategyComparison(c,2);
        for(int i=0;i<6;i+=2){
            LabCore.Task a=tasks.get(i),b=tasks.get(i+1);
            check(a.config.seed==b.config.seed&&a.generations==b.generations&&a.config.ticks()==b.config.ticks(),"Matched strategy budgets");
            EvoCore.Evolution x=a.config.evolution(null),y=b.config.evolution(null);
            for(int j=0;j<x.population.length;j++)check(same(x.population[j].genome,y.population[j].genome),"Identical initial genomes");
        }
        double[] genes=EvoCore.Genome.starter().genes.clone();Arrays.fill(genes,1,5,.5);
        EvoCore.Creature free=c.with(1,true).creature(new EvoCore.Genome(genes));
        int maximum=0;for(int i=0;i<1680;i++){free.step();int swing=0;for(boolean stance:free.stance)if(!stance)swing++;maximum=Math.max(maximum,swing);}
        check(maximum>1,"Free gait permits independent phases");
        LabCore.Batch strategy=new LabCore.Batch("strategy",tasks);finish(strategy);
        check(strategy.completed.size()==6,"Six strategy runs");
        for(LabCore.Record r:strategy.completed){
            check(r.timeline.size()==2&&r.best.size()==2&&r.generations==2,"Real per-generation snapshots");
            check(LabCore.evaluate(r.config,r.champion).score==r.result.score,"Champion exact replay");
            for(EvoCore.Snapshot s:r.timeline)check(LabCore.evaluate(r.config,s.genome).score==s.score,"Timeline exact replay");
        }
        LabCore.Record source=strategy.completed.get(1);double[] original=source.champion.genes.clone();
        LabCore.Batch transfer=new LabCore.Batch("transfer",LabCore.transferTests(source));finish(transfer);
        for(LabCore.Record r:transfer.completed){check(same(r.champion,source.champion),"Transfer preserves genotype");check(r.generations==0&&r.timeline.isEmpty()&&r.best.isEmpty(),"Transfer creates no training history");check(r.sourceId.equals(source.id),"Source provenance");check(LabCore.evaluate(r.config,r.champion).score==r.result.score,"Transfer exact replay");}
        ArrayList<LabCore.Task> adaptation=LabCore.adaptationComparison(source,1,2);
        for(int i=0;i<6;i+=2){
            check(adaptation.get(i).config.seed==adaptation.get(i+1).config.seed,"Matched adaptation seed");
            check(adaptation.get(i).ancestor==null&&same(adaptation.get(i+1).ancestor,source.champion),"Fresh versus seeded initialization");
            check(same(adaptation.get(i+1).config.evolution(adaptation.get(i+1).ancestor).population[0].genome,source.champion),"Ancestor survives initial population");
        }
        LabCore.Batch adapted=new LabCore.Batch("adaptation",adaptation);finish(adapted);
        check(Arrays.equals(original,source.champion.genes)&&source.timeline.size()==2,"Experiments preserve source record");
        for(LabCore.Record r:adapted.completed)check(LabCore.evaluate(r.config,r.champion).score==r.result.score,"Adaptation exact replay");
        LabCore.Batch cancel=new LabCore.Batch("cancel",tasks);cancel.step();cancel.cancel();cancel.step();check(cancel.done()&&cancel.completed.isEmpty(),"Cancel stops without fabricated results");
        EvoCore.Snapshot normal=LabCore.evaluate(c,source.champion);
        EvoCore.Snapshot efficiency=LabCore.evaluate(new LabCore.Config(c.body,0,c.seed,true,true,false,2),source.champion);
        check(normal.distance==efficiency.distance&&efficiency.score<normal.score,"Objective affects reward, not forces");
        check(Double.isFinite(LabCore.mean(strategy.completed,"free"))&&LabCore.deviation(strategy.completed,"free")>=0,"Repeated-seed summary");
        for(int terrain=0;terrain<3;terrain++)for(int objective=0;objective<3;objective++)for(int shape=0;shape<2;shape++)for(boolean balance:new boolean[]{false,true}){
            LabCore.Config random=new LabCore.Config(shape==0?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7),terrain,1,balance,true,true,objective);
            EvoCore.Creature body=random.creature(EvoCore.Genome.random(new Random(840+terrain*10+objective)));
            for(int i=0;i<random.ticks();i++)body.step();check(!body.failed&&Double.isFinite(body.score()),"Free gait finite across shape/terrain/objective/feedback");
        }
        System.out.printf("LAB_STRATEGY 2 generations x 3 seeds: four-beat %.3f ± %.3f; free %.3f ± %.3f%n",LabCore.mean(strategy.completed,"four-beat"),LabCore.deviation(strategy.completed,"four-beat"),LabCore.mean(strategy.completed,"free"),LabCore.deviation(strategy.completed,"free"));
        System.out.println("LAB_TEST_PASS checks="+checks);
    }
}
