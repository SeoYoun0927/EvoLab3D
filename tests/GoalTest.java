import java.util.Arrays;
public class GoalTest {
 static int checks;
 static void check(boolean b,String s){checks++;if(!b)throw new AssertionError(s);}
 static LabCore.Config config(double goal){EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);return new LabCore.Config(p,0,20261118L,true,true,false,0,goal);}
 public static void main(String[]args){
  for(double goal:new double[]{1,5,10}){
   LabCore.Config cfg=config(goal);EvoCore.Evolution e=cfg.evolution(null);
   while(!e.goalReached&&e.completedGenerations<4)e.step();
   check(e.goalReached&&e.goalWinner.arrived,"Goal reached "+goal);
   check(e.goalWinner.goalProgress()>=goal,"Actual body crosses fixed finish line "+goal);
   check(Math.abs(e.goalWinner.center().z-e.goalWinner.goalZ())<=1.55,"Finish gate width respected");
   check(Arrays.equals(e.champion.genes,e.goalWinner.genome.genes),"Saved champion is the arriving creature");
   double time=e.elapsed,score=e.bestScore;int generations=e.completedGenerations;
   for(int i=0;i<300;i++){e.step();e.advanceGeneration();}
   check(e.elapsed==time&&e.bestScore==score&&e.completedGenerations==generations,"Training remains finished");
   EvoCore.Snapshot r=LabCore.evaluate(cfg,e.champion);
   check(r.score==e.bestScore&&r.duration==e.elapsed,"Exact goal replay including arrival time");
   LabCore.Record record=LabCore.capture("goal","goal","",cfg,e);
   check(record.kind.equals("goal")&&record.config.goalDistance==goal,"Notebook retains completion and goal");
   System.out.printf("GOAL %.0fm generation=%d arrival=%.3fs progress=%.4fm score=%.4f%n",goal,e.completedGenerations,e.elapsed,e.goalWinner.goalProgress(),e.bestScore);
  }
  EvoCore.Evolution stalled=config(1).evolution(null);
  while(stalled.completedGenerations<2){for(EvoCore.Creature c:stalled.population)c.musclesEnabled=false;stalled.step();}
  check(!stalled.goalReached&&stalled.generation==3,"Timeout advances generation without finishing training");
  EvoCore.Creature c=config(5).creature(EvoCore.Genome.starter());
  for(int i=0;i<240;i++)c.step();
  for(EvoCore.Node n:c.nodes){n.p.x+=6;n.p.z+=4;}
  c.step();check(!c.arrived,"Passing outside finish gate does not count");
  c=config(5).creature(EvoCore.Genome.starter());for(int i=0;i<240;i++)c.step();c.failed=true;
  for(EvoCore.Node n:c.nodes)n.p.x+=6;c.step();check(!c.arrived,"Failed creature cannot win");
  EvoCore.Evolution timed=config(0).evolution(null);while(timed.completedGenerations<2)timed.step();
  check(!timed.goalReached&&timed.episodeSeconds()==14,"Timed comparison remains supported");
  try{config(Double.NaN);throw new AssertionError("NaN accepted");}catch(IllegalArgumentException expected){checks++;}
  try{config(21);throw new AssertionError("Out of range accepted");}catch(IllegalArgumentException expected){checks++;}
  System.out.println("GOAL_TEST_PASS checks="+checks);
 }
}
