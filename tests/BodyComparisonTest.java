import java.util.*;
public class BodyComparisonTest {
    static int checks;
    static void check(boolean ok,String message){checks++;if(!ok)throw new AssertionError(message);}
    public static void main(String[] args){
        EvoCore.BodyPlan a=new EvoCore.BodyPlan();a.design=BodyDesign.standard(a);
        EvoCore.BodyPlan b=a.copy();for(BodyDesign.Connection c:b.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
        LabCore.Config common=new LabCore.Config(a,0,20261118L,true,true,false,0,5);
        ArrayList<LabCore.Task> tasks=LabCore.bodyComparison(common,a,b,2,5);
        check(tasks.size()==6,"Three matched seeds and two bodies");
        for(int i=0;i<6;i+=2){
            LabCore.Task x=tasks.get(i),y=tasks.get(i+1);
            check(x.config.seed==y.config.seed&&x.generations==2&&y.generations==2,"Matched seeds and fixed generation budget");
            check(x.config.goalDistance==0&&y.config.goalDistance==0&&x.config.ticks()==1680,"Full fourteen second learning trials without early goal stopping");
            check(x.evaluationConfig.goalDistance==5&&x.evaluationConfig.ticks()==y.evaluationConfig.ticks(),"Equal final goal and evaluation budget");
            EvoCore.Evolution ex=x.config.evolution(null),ey=y.config.evolution(null);
            for(int n=0;n<EvoCore.POPULATION;n++)check(Arrays.equals(ex.population[n].genome.genes,ey.population[n].genome.genes),"Paired identical initial genomes");
        }
        b.design.connections.get(0).strength=.5;
        check(tasks.get(1).config.body.design.connections.get(0).strength!=.5,"Tasks snapshot designs independently");
        LabCore.Batch batch=new LabCore.Batch("body-test",tasks);double previous=0;int limit=0;
        while(!batch.done()&&limit++<100000){batch.step();check(batch.progress()>=previous&&batch.progress()<=1,"Progress is monotonic and bounded");previous=batch.progress();}
        check(batch.done()&&batch.completed.size()==6,"Actual comparison finishes all six trials");
        for(LabCore.Record r:batch.completed){
            check(r.kind.equals("body-comparison")&&r.generations==2&&r.timeline.size()==2,"Each body receives the complete training budget");
            for(EvoCore.Snapshot s:r.timeline)check(Math.abs(LabCore.evaluate(r.config,s.genome).score-s.score)<1e-9,"Training timeline replays with its own fourteen second settings");
            EvoCore.Snapshot finalTrial=LabCore.evaluate(r.evaluationConfig,r.champion);
            check(Math.abs(finalTrial.score-r.result.score)<1e-9,"Final controller exactly replays on its own body and goal");
        }
        check(LabCore.bodyComparable(batch.completed.get(0),batch.completed.get(1)),"Different bodies from matched pair can replay together");
        check(!LabCore.bodyComparable(batch.completed.get(0),batch.completed.get(3)),"Different seeds cannot masquerade as a matched pair");
        LabCore.BodySummary sa=new LabCore.BodySummary(batch.completed,batch.id,"body-a"),sb=new LabCore.BodySummary(batch.completed,batch.id,"body-b");
        check(sa.count==3&&sb.count==3&&sb.successes==0,"Success counts include all three final trials");
        check(sa.speed>sb.speed&&sb.costRate==0,"Changing muscle range produces measured outcome differences");
        LabCore.Batch partial=new LabCore.Batch("partial",tasks);
        while(partial.completed.size()<1)partial.step();partial.cancel();partial.step();
        check(partial.done()&&partial.completed.size()==1,"Cancellation preserves completed records only");
        check(new LabCore.BodySummary(partial.completed,"partial","body-b").count==0,"Incomplete side is not reported as a failed trial");
        System.out.printf("BODY_COMPARE A success=%d/3 speed=%.4f costRate=%.4f; B success=%d/3 speed=%.4f costRate=%.4f%n",sa.successes,sa.speed,sa.costRate,sb.successes,sb.speed,sb.costRate);
        System.out.println("BODY_COMPARISON_TEST_PASS checks="+checks);
    }
}
