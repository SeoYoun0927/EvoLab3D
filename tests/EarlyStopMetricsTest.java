import java.util.*;
public class EarlyStopMetricsTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    static LabCore.Config config(boolean locked,double goal){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
        if(locked)for(BodyDesign.Connection c:p.design.connections)if(c.muscle){c.contraction=0;c.extension=0;}
        return new LabCore.Config(p,0,20261118L,true,true,false,0,goal);
    }
    public static void main(String[] args){
        EvoCore.AttemptWatch w=new EvoCore.AttemptWatch();
        check(w.update(4,0,true,false).isEmpty(),"Startup grace allows settling");
        w.update(5,0,true,false);w.update(7,0,false,false);
        check(w.update(8,0,true,false).isEmpty(),"Brief recovery resets continuous fall timer");
        check(w.update(11,0,true,false).equals("fallen"),"Three seconds continuously down ends recovery window");
        w=new EvoCore.AttemptWatch();w.update(4,0,false,false);
        check(w.update(11.99,0,false,false).isEmpty(),"No premature stall before twelve seconds");
        check(w.update(12,0,false,false).equals("stalled"),"Eight seconds without progress detects stall");
        w=new EvoCore.AttemptWatch();
        for(int i=0;i<=6000;i++)check(w.update(i*.01,i*.0001,false,false).isEmpty(),"Slow 1cm/s forward motion remains eligible");
        w=new EvoCore.AttemptWatch();w.update(4,0,false,false);
        for(int i=5;i<=20;i++)w.update(i,i%2==0?.04:0,false,false);
        check(w.update(21,0,false,false).equals("stalled"),"Rocking in place is not forward progress");
        LabCore.Config cfg=config(true,5);EvoCore.Evolution e=cfg.evolution(null);
        int steps=0;while(e.generation==1&&steps++<4000)e.step();
        check(e.generation==2&&e.completedGenerations==1&&!e.goalReached,"Stalled population breeds a new generation");
        EvoCore.Snapshot s=e.snapshots.get(0);
        check(s.outcome.equals("stalled")&&s.duration>=12&&s.duration<20,"Stall records real early stopping time and cause");
        check(e.elapsed==0&&e.stableGoalCompletions()==0,"New generation resets clock and stability streak");
        EvoCore.Creature replay=cfg.creature(s.genome);for(int i=0;i<Math.round(s.duration/EvoCore.DT);i++)replay.step();
        check(Math.abs(replay.score()-s.score)<1e-10,"Early result replays exactly at saved duration");
        LabCore.Record record=LabCore.capture("early","early","",cfg,e);
        check(record.result.duration==s.duration&&record.result.score==e.bestScore,"Notebook preserves measured early result rather than reevaluating longer");
        e=config(false,5).evolution(null);
        for(EvoCore.Creature c:e.population)c.musclesEnabled=false;
        e.population[23]=config(false,5).creature(EvoCore.Genome.starter());
        for(int i=0;i<2400;i++)e.step();
        check(e.generation==1&&e.population[23].goalProgress()>2,"One progressing candidate prevents the entire generation ending early");
        e=config(true,0).evolution(null);for(int i=0;i<1560;i++)e.step();
        check(e.generation==1,"Timed comparisons retain their full evaluation budget");
        ArrayList<EvoCore.Snapshot> history=new ArrayList<EvoCore.Snapshot>();
        check(new EvoCore.RecentStats(history).count==0,"No invented statistics before completion");
        for(int i=1;i<=12;i++)history.add(new EvoCore.Snapshot(i,EvoCore.Genome.starter(),1,2,1,2,30,0,10,i%2==0?"goal":"stalled",5));
        EvoCore.RecentStats stats=new EvoCore.RecentStats(history);
        check(stats.count==10&&stats.successes==5,"Success rate uses only most recent ten completed attempts");
        check(Math.abs(stats.speed-.2)<1e-10&&stats.fallen==2&&stats.costRate==3,"Measured speed, fall time and effort rate aggregate correctly");
        history.add(new EvoCore.Snapshot(13,EvoCore.Genome.starter(),1,2,1,2,30,0,10));
        check(new EvoCore.RecentStats(history).count==10,"Legacy records with unknown outcome are excluded");
        e=config(false,1).evolution(null);
        for(int i=0;i<12;i++){
            int guard=0;while(!e.goalReached&&guard++<20000)e.step();check(e.goalReached,"Live attempt finishes");
            check(e.recentAttempts.size()==Math.min(i+1,10),"Live history is bounded to ten");
            if(i<11)e.continueAfterGoal();
        }
        EvoCore.Evolution promoted=e.nextGoalStage(20261118L);
        check(promoted!=null&&promoted.recentAttempts.size()==10&&promoted.recentAttempts.get(0).generation==3,"Rolling statistics carry across goal changes");
        System.out.printf("EARLY_STOP duration=%.3fs originalBudget=44s outcome=%s%n",s.duration,s.outcome);
        System.out.println("EARLY_STOP_METRICS_TEST_PASS checks="+checks);
    }
}
