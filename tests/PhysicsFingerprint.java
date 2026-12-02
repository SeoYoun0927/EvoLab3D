import java.security.MessageDigest;
import java.util.Random;
/** Can compile against the previous core too; used to compare exact trajectories. */
public class PhysicsFingerprint {
    static MessageDigest digest;
    static void add(double value){long bits=Double.doubleToLongBits(value);for(int i=0;i<8;i++)digest.update((byte)(bits>>>(8*i)));}
    public static void main(String[] args)throws Exception{
        digest=MessageDigest.getInstance("SHA-256");
        for(int terrain=0;terrain<3;terrain++)for(int gait=0;gait<3;gait++)for(int balance=0;balance<2;balance++){
            EvoCore.BodyPlan plan=new EvoCore.BodyPlan();if(gait!=0)plan.design=BodyDesign.standard(plan);
            EvoCore.Creature c=new EvoCore.Creature(EvoCore.Genome.random(new Random(17)),plan,new EvoCore.Terrain(terrain),balance==1,gait!=0,gait==2,0);
            for(int tick=0;tick<1680;tick++){
                c.step();for(EvoCore.Node n:c.nodes){add(n.p.x);add(n.p.y);add(n.p.z);}
                add(c.energy);add(c.score());add(c.footSlip);
            }
        }
        EvoCore.BodyPlan plan=new EvoCore.BodyPlan();plan.design=BodyDesign.standard(plan);
        EvoCore.Evolution e=new EvoCore.Evolution(71,plan,new EvoCore.Terrain(0),true,true,false,0,null,0);
        while(e.completedGenerations<2)e.step();
        for(double value:e.champion.genes)add(value);add(e.bestScore);
        StringBuilder hex=new StringBuilder();for(byte b:digest.digest())hex.append(String.format("%02x",b));
        System.out.println(hex);
    }
}
