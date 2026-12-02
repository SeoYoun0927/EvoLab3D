import java.util.Arrays;

/** Whole-path scoring, route qualification, real training and deterministic replay. */
public class RouteGoalTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    static LabCore.Config config(long seed,double goal){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
        return new LabCore.Config(p,0,seed,true,true,false,EvoCore.ROUTE_OBJECTIVE,goal);
    }
    static void move(EvoCore.Creature c,double x,double z){for(EvoCore.Node n:c.nodes){n.p.x+=x;n.p.z+=z;}}
    public static void main(String[] args){
        LabCore.Config cfg=config(20261118L,5);
        EvoCore.Creature straight=cfg.creature(EvoCore.Genome.starter()),detour=cfg.creature(EvoCore.Genome.starter());
        // Flat ground is translation-invariant; only the second route is displaced.
        move(detour,0,.7);
        for(int i=0;i<240;i++){straight.step();detour.step();}
        check(detour.score()<straight.score(),"Equal forward motion with an offset earns less reward");
        check(detour.routeMaxError()>.65&&!detour.routeQualified(),"Large route departure disqualifies a finish");
        move(detour,0,-.7);detour.step();
        check(Math.abs(detour.routeError())<.1&&detour.routeMaxError()>.65,"Returning to centre does not erase maximum deviation");
        check(detour.routeRms()>.6&&!detour.routeQualified(),"Returning to centre preserves cumulative deviation");
        move(detour,6,0);detour.step();
        check(!detour.arrived,"A shortcut back to the finish cannot bypass whole-route qualification");
        double fast=straight.score();straight.time+=2;
        check(straight.score()<fast,"Longer time with otherwise identical measurements earns less reward");
        straight.failed=true;check(straight.score()<detour.score(),"Numerical failure cannot outrank a valid but poor route");
        EvoCore.Creature old=new LabCore.Config(cfg.body,0,1,true,true,false,0,5).creature(EvoCore.Genome.starter());
        move(old,0,.7);for(int i=0;i<240;i++)old.step();move(old,6,0);old.step();
        check(old.arrived,"Saved legacy objectives retain the original finish gate");
        EvoCore.Creature newMode=cfg.creature(EvoCore.Genome.starter());
        EvoCore.Creature legacy=new LabCore.Config(cfg.body,0,1,true,true,false,0,5).creature(EvoCore.Genome.starter());
        for(int i=0;i<240;i++){newMode.step();legacy.step();}
        for(int i=0;i<12;i++)check(newMode.nodes[i].p.distance(legacy.nodes[i].p)==0,"Scoring does not constrain or drive physics");
        for(long seed:new long[]{20261118L,20261215L,20261312L})for(double goal:new double[]{1,5,10}){
            cfg=config(seed,goal);EvoCore.Evolution e=cfg.evolution(null);
            while(!e.goalReached&&e.completedGenerations<5)e.step();
            check(e.goalReached,"Actual route goal reached, seed="+seed+" goal="+goal);
            check(e.goalWinner.routeQualified()&&e.goalWinner.goalProgress()>=goal,"Winner actually crosses goal within route tolerances");
            EvoCore.Creature replay=cfg.creature(e.champion);
            for(int i=0;i<cfg.ticks();i++)replay.step();
            check(replay.arrived&&replay.time==e.elapsed&&replay.score()==e.bestScore,"Saved winner exactly replays goal time and score");
            check(replay.routeRms()==e.goalWinner.routeRms()&&replay.routeMaxError()==e.goalWinner.routeMaxError(),"Route measurements reproduce exactly");
            System.out.printf("ROUTE seed=%d goal=%.0fm generation=%d time=%.3fs rms=%.4fm max=%.4fm score=%.3f%n",seed,goal,e.generation,e.elapsed,replay.routeRms(),replay.routeMaxError(),e.bestScore);
            EvoCore.Genome winner=e.champion.copy();check(e.continueAfterGoal(),"A successful route starts the next attempt");
            check(e.population[0].routeRms()==0&&e.population[0].routeMaxError()==0&&e.population[0].time==0,"Route metrics reset per attempt");
            check(Arrays.equals(winner.genes,e.population[0].genome.genes),"Next attempt retains successful genes");
        }
        EvoCore.Evolution repeated=config(20261118L,5).evolution(null);
        for(int attempt=0;attempt<3;attempt++){
            int steps=0;while(!repeated.goalReached&&steps++<30000)repeated.step();
            check(repeated.goalReached,"Repeated route training finishes");
            if(attempt<2)repeated.continueAfterGoal();
        }
        check(repeated.stableGoalCompletions()==3&&repeated.nextGoalDistance()==6,"Stable route finishes preserve progressive goals");
        check(repeated.nextGoalStage(71).objective==EvoCore.ROUTE_OBJECTIVE,"Promoted goal retains route objective");
        EvoCore.Evolution offRoute=config(71,5).evolution(null);
        for(EvoCore.Creature c:offRoute.population)move(c,0,.7);
        while(offRoute.completedGenerations==0)offRoute.step();
        check(offRoute.lastTermination.equals("offroute")&&!offRoute.goalReached,"All disqualified routes advance to the next generation");
        check(offRoute.snapshots.get(0).duration==12,"Disqualified population exits after the minimum observation window");
        System.out.println("ROUTE_GOAL_TEST_PASS checks="+checks);
    }
}
