import java.util.Arrays;
public class ProgressiveGoalTest {
    static int checks;
    static void check(boolean ok,String message){checks++;if(!ok)throw new AssertionError(message);}
    static void finish(EvoCore.Evolution e){
        int limit=0;while(!e.goalReached&&limit++<25000)e.step();
        check(e.goalReached,"Fixture reaches its goal");
    }
    static EvoCore.Evolution create(double distance,EvoCore.Genome ancestor){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
        return new EvoCore.Evolution(20261118L,p,new EvoCore.Terrain(0),true,true,false,0,ancestor,distance);
    }
    public static void main(String[] args){
        EvoCore.Evolution e=create(5,null);
        for(int stage=5;stage<=6;stage++){
            for(int attempt=1;attempt<=3;attempt++){
                finish(e);
                check(e.generation==(stage-5)*3+attempt,"Repeated attempts retain global generation across targets");
                check(e.snapshots.get(attempt-1).generation==e.generation,"Saved snapshot uses continuous generation");
                check(e.stableGoalCompletions()==attempt,"Count each stable arrival once");
                check(e.nextGoalDistance()==(attempt==3?stage+1:stage),"Only promote after three consecutive stable arrivals");
                for(int i=0;i<20;i++)e.step();
                check(e.stableGoalCompletions()==attempt,"Completed frames cannot double count");
                System.out.printf("PROGRESS goal=%dm streak=%d time=%.3fs tilt=%.3f fallen=%.3f next=%.0fm%n",stage,attempt,e.elapsed,e.goalWinner.tiltRmsDegrees(),e.goalWinner.fallenSeconds,e.nextGoalDistance());
                if(attempt<3)e.continueAfterGoal();
            }
            EvoCore.Genome winner=e.goalWinner.genome.copy();
            EvoCore.Evolution next=e.nextGoalStage(20261118L);
            check(next!=null&&next.generation==e.generation+1,"Promotion continues generation numbering");
            check(Arrays.equals(next.population[0].genome.genes,winner.genes),"Next target inherits learned gait");
            check(next.stableGoalCompletions()==0&&next.elapsed==0&&!next.goalReached,"New target starts fresh physical state and stability count");
            check(e.snapshots.size()==3&&e.goalDistance==stage,"Previous target history retains original meaning");
            e=next;
        }
        e=create(1,null);finish(e);e.continueAfterGoal();
        for(EvoCore.Creature c:e.population)c.fallenSeconds=EvoCore.DT;
        finish(e);check(e.stableGoalCompletions()==0&&e.nextGoalDistance()==1,"Any recorded fall resets streak");
        e.continueAfterGoal();finish(e);check(e.stableGoalCompletions()==1,"Clean arrival starts a new streak");
        e.continueAfterGoal();for(EvoCore.Creature c:e.population)c.tiltSquaredTime=1000;
        finish(e);check(e.stableGoalCompletions()==0,"Excessive RMS tilt resets streak even when arriving upright");
        e.continueAfterGoal();finish(e);e.continueAfterGoal();
        for(EvoCore.Creature c:e.population)c.failed=true;
        int generation=e.generation;while(e.generation==generation)e.step();
        check(e.stableGoalCompletions()==0&&e.nextGoalDistance()==1,"Timeout resets streak without promotion");
        check(e.generation==generation+1,"Timeout advances exactly one generation");
        check(e.nextGoalStage(20261118L)==null,"Incomplete attempts cannot promote");
        e=create(20,null);
        for(int attempt=0;attempt<3;attempt++){finish(e);if(attempt<2)e.continueAfterGoal();}
        check(e.stableGoalCompletions()==3&&e.nextGoalDistance()==20,"Maximum target stays at 20m");
        e.continueAfterGoal();check(!e.goalReached&&e.goalDistance==20,"Training continues at maximum distance");
        System.out.println("PROGRESSIVE_GOAL_TEST_PASS checks="+checks);
    }
}
