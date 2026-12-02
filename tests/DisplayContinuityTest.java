public class DisplayContinuityTest {
    static void check(boolean ok,String message) { if(!ok)throw new AssertionError(message); }
    public static void main(String[] args) {
        for(int fps:new int[]{24,60}) {
            EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);
            EvoCore.Evolution e=new EvoCore.Evolution(20261118L,p,new EvoCore.Terrain(0),true,true,false,0,null,5);
            for(int round=0;round<3;round++) {
                EvoCore.Creature watched=e.observedCreature(),previousLeader=null;
                EvoCore.Vec[] previousPose=null,previousLeaderPose=null;
                double maxMotion=0,maxLeaderJump=0;int leaderChanges=0,frames=0;
                while(!e.goalReached&&frames++<fps*60) {
                    for(int i=0;i<120/fps&&!e.goalReached;i++)e.step();
                    if(e.goalReached)break;
                    check(e.observedCreature()==watched,"Observed identity changed during an attempt");
                    EvoCore.Creature leader=e.goalLeader();
                    if(previousPose!=null) {
                        for(int i=0;i<12;i++)maxMotion=Math.max(maxMotion,watched.nodes[i].p.distance(previousPose[i]));
                        if(leader!=previousLeader){
                            leaderChanges++;
                            for(int i=0;i<12;i++)maxLeaderJump=Math.max(maxLeaderJump,leader.nodes[i].p.distance(previousLeaderPose[i]));
                        }
                    }
                    previousPose=pose(watched);previousLeaderPose=pose(leader);previousLeader=leader;
                }
                check(e.goalReached,"Goal completion was lost");
                check(e.observedCreature()==e.goalWinner,"Finished view must identify the winner");
                // These bounds cover continuous physical motion in the default fixture,
                // and reject the old 0.9m pose jumps caused by switching candidates.
                check(maxMotion<(fps==60?0.15:0.30),"Discontinuous default gait pose");
                if(round==0){
                    check(leaderChanges>20&&maxLeaderJump>0.5,"Fixture must reproduce the original visible switching bug");
                    check(Math.abs(e.elapsed-23.2)<1e-9,"Display selection changed deterministic arrival time");
                }
                System.out.printf("DISPLAY fps=%d attempt=%d identityChanges=0 maxMotion=%.4fm oldLeaderChanges=%d oldMaxJump=%.4fm%n",fps,round+1,maxMotion,leaderChanges,maxLeaderJump);
                check(e.continueAfterGoal(),"Repeat did not restart");
                check(e.observedCreature()!=watched&&e.observedCreature()==e.population[0],"Repeat must observe the new elite");
            }
        }
        System.out.println("DISPLAY_CONTINUITY_TEST_PASS");
    }
    static EvoCore.Vec[] pose(EvoCore.Creature c){
        EvoCore.Vec[] p=new EvoCore.Vec[c.nodes.length];
        for(int i=0;i<p.length;i++)p[i]=c.nodes[i].p.copy();
        return p;
    }
}
