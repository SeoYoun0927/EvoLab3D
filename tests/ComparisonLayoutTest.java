public class ComparisonLayoutTest {
    static int checks;
    static void check(boolean ok,String why){checks++;if(!ok)throw new AssertionError(why);}
    static float[] oldBounds(EvoCore.Creature c){
        float low=Float.POSITIVE_INFINITY,high=Float.NEGATIVE_INFINITY;
        for(EvoCore.Node n:c.nodes){low=Math.min(low,(float)n.p.z);high=Math.max(high,(float)n.p.z);}
        return new float[]{(float)Math.floor((low-.6f)*2)*.5f,(float)Math.ceil((high+.6f)*2)*.5f};
    }
    static void contains(ComparisonLayout layout,EvoCore.Creature a,EvoCore.Creature b){
        for(EvoCore.Node n:a.nodes)if(!a.failed)check(n.p.z>=layout.mainMin&&n.p.z<=layout.mainMax,"Main ground covers measured trajectory");
        for(EvoCore.Node n:b.nodes)if(!b.failed)check(n.p.z>=layout.referenceMin&&n.p.z<=layout.referenceMax,"Reference ground covers measured trajectory");
        check(layout.referenceMin+layout.offset-layout.mainMax>.64,"Two fixed tracks stay separated");
    }
    public static void main(String[] args){
        EvoCore.BodyPlan body=new EvoCore.BodyPlan();body.design=BodyDesign.standard(body);
        LabCore.Config cfg=new LabCore.Config(body,0,20261118L,true,true,false,EvoCore.ROUTE_OBJECTIVE,5);
        EvoCore.Evolution e=cfg.evolution(null);while(!e.goalReached)e.step();
        EvoCore.Creature a=cfg.creature(e.champion),b=cfg.creature(e.baseline);
        long start=System.nanoTime();ComparisonLayout layout=new ComparisonLayout(a,b,e.elapsed);
        double ms=(System.nanoTime()-start)/1e6;
        check(a.time==0&&b.time==0,"Preparing bounds never advances visible creatures");
        check(layout.matches(cfg.creature(e.champion),cfg.creature(e.baseline),e.elapsed),"Equivalent repeat can reuse layout");
        check(!layout.matches(a,b,e.elapsed+1),"Different duration invalidates bounds");
        check(!layout.matches(b,a,e.elapsed),"Different genome order invalidates bounds");
        float oldOffset=oldBounds(a)[1]-oldBounds(b)[0]+.65f;
        double maxJump=0,maxDisplayDelta=0,maxPhysicalDelta=0;int jumps=0;
        for(int i=0;i<Math.round(e.elapsed/EvoCore.DT);i++){
            EvoCore.Vec prev=b.center();double previousDisplay=prev.z+layout.offset;
            a.step();b.step();contains(layout,a,b);
            float next=oldBounds(a)[1]-oldBounds(b)[0]+.65f;
            if(a.time>=7.7&&a.time<=20&&next!=oldOffset){jumps++;maxJump=Math.max(maxJump,Math.abs(next-oldOffset));}
            oldOffset=next;
            double physical=b.center().z-prev.z,display=b.center().z+layout.offset-previousDisplay;
            check(Math.abs(physical-display)<1e-12,"Display translation adds no discontinuity to physical movement");
            maxPhysicalDelta=Math.max(maxPhysicalDelta,Math.abs(physical));maxDisplayDelta=Math.max(maxDisplayDelta,Math.abs(display));
        }
        check(jumps==16&&maxJump==.5,"Fixture reproduces the user's recorded comparison jitter");
        check(a.score()==e.bestScore,"Presentation measurement preserves saved winner score");
        System.out.printf("RECORDED_COMPARISON oldJumps=%d oldMaxJump=%.2fm fixedOffset=%.2fm artificialJumps=0 maxPhysicalDelta=%.6fm maxDisplayDelta=%.6fm prepare=%.1fms%n",jumps,maxJump,layout.offset,maxPhysicalDelta,maxDisplayDelta,ms);
        for(int terrain=0;terrain<3;terrain++)for(int objective:new int[]{0,3}){
            LabCore.Config c=new LabCore.Config(body,terrain,71,true,true,false,objective,0);
            EvoCore.BodyPlan other=body.copy();other.width=1.5;
            a=c.creature(EvoCore.Genome.starter());b=new LabCore.Config(other,terrain,71,false,true,true,objective,0).creature(EvoCore.Genome.starter());
            ComparisonLayout test=new ComparisonLayout(a,b,14);
            check(!test.matches(a,c.creature(EvoCore.Genome.starter()),14),"Body and controller changes invalidate cached layout");
            for(int i=0;i<1680;i++){a.step();b.step();contains(test,a,b);}
        }
        System.out.println("COMPARISON_LAYOUT_TEST_PASS checks="+checks);
    }
}
