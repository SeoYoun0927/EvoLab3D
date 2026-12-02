import java.util.Arrays;
public class RepeatTest {
 static int checks;
 static void check(boolean ok,String s){checks++;if(!ok)throw new AssertionError(s);}
 public static void main(String[]args){
  EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
  LabCore.Config cfg=new LabCore.Config(p,0,20261118L,true,true,false,0,5);
  EvoCore.Evolution e=cfg.evolution(null);
  check(!e.continueAfterGoal(),"Incomplete attempt cannot be restarted by repeat");
  for(int round=0;round<3;round++){
   int limit=0;while(!e.goalReached&&limit++<12000)e.step();
   check(e.goalReached,"Repeated attempt reaches goal");
   int completed=e.completedGenerations;EvoCore.Genome winner=e.champion.copy();double score=e.bestScore;
   check(LabCore.evaluate(cfg,winner).score==score,"Each saved winner replays exactly");
   System.out.printf("REPEAT round=%d generation=%d time=%.3f progress=%.4f%n",round+1,e.generation,e.elapsed,e.goalWinner.goalProgress());
   check(e.continueAfterGoal(),"Finished attempt restarts");
   check(!e.goalReached&&e.goalWinner==null&&e.elapsed==0&&e.generation==completed+1,"Restart clears arrival and clock");
   check(e.completedGenerations==completed&&e.snapshots.size()==completed&&e.bestHistory.size()==completed,"History retained across repeats");
   check(Arrays.equals(winner.genes,e.population[0].genome.genes)&&e.bestScore==score,"Successful elite and saved score retained");
   boolean varied=false;for(EvoCore.Creature c:e.population){check(c.time==0&&!c.arrived&&Math.abs(c.goalProgress())<1e-12&&c.goalDistance()==5,"New physical starting state and same goal");if(!Arrays.equals(winner.genes,c.genome.genes))varied=true;}
   check(varied,"Next attempt explores new candidates");
   check(!e.continueAfterGoal(),"Repeated restart call is a no-op");
  }
  for(int i=0;i<e.snapshots.size();i++)check(e.snapshots.get(i).generation==i+1,"Timeline generation order retained");
  System.out.println("REPEAT_TEST_PASS checks="+checks);
 }
}
