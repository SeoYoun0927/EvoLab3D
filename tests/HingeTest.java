import java.util.Random;
/** Geometric regression: actual particle poses, not controller target poses. */
public class HingeTest {
    static int checks;
    static void check(boolean ok,String name){checks++;if(!ok)throw new AssertionError(name);}
    static double offset(EvoCore.Vec a,EvoCore.Vec b,EvoCore.Vec c,EvoCore.Vec d){
        double ux=b.x-a.x,uy=b.y-a.y,uz=b.z-a.z,vx=c.x-a.x,vy=c.y-a.y,vz=c.z-a.z;
        double nx=uy*vz-uz*vy,ny=uz*vx-ux*vz,nz=ux*vy-uy*vx;
        return ((d.x-a.x)*nx+(d.y-a.y)*ny+(d.z-a.z)*nz)/Math.sqrt(nx*nx+ny*ny+nz*nz);
    }
    static double error(EvoCore.Creature c,int i){
        EvoCore.BodyPlan p=c.plan;BodyDesign d=p.design;
        return Math.abs(offset(c.nodes[i].p,c.nodes[4+i].p,c.nodes[i^2].p,c.nodes[8+i].p)
            -offset(d.position(i,p),d.position(4+i,p),d.position(i^2,p),d.position(8+i,p)));
    }
    static double bend(EvoCore.Creature c,int i){return offset(c.nodes[i].p,c.nodes[8+i].p,c.nodes[i^1].p,c.nodes[4+i].p);}
    static EvoCore.Creature make(int version){
        EvoCore.BodyPlan p=new EvoCore.BodyPlan();p.design=BodyDesign.standard(p);p.design.mechanicsVersion=version;
        return new EvoCore.Creature(EvoCore.Genome.starter(),p,new EvoCore.Terrain(0),true,true);
    }
    static EvoCore.Vec massCenter(EvoCore.Node[] nodes){
        double x=0,y=0,z=0,m=0;for(EvoCore.Node n:nodes){double w=1/n.inverseMass;m+=w;x+=w*n.p.x;y+=w*n.p.y;z+=w*n.p.z;}
        return new EvoCore.Vec(x/m,y/m,z/m);
    }
    public static void main(String[] args){
        EvoCore.Creature old=make(2),fixed=make(3);double before=0,after=0;
        check(old.hingeLimits.isEmpty()&&fixed.hingeLimits.size()==4,"Versioned passive hinge per leg");
        for(int t=0;t<7200;t++){old.step();fixed.step();for(int i=0;i<4;i++){before=Math.max(before,error(old,i));after=Math.max(after,error(fixed,i));}}
        check(before>.4,"Reproduce large sideways twist in previous walking model");
        check(after<.03&&after<before*.1,"Sideways twist stays bounded during sixty second walk");
        check(Math.abs(old.distance-9.693454)<.0001,"Earlier saved walking mechanics remain reproducible");
        check(fixed.distance>6&&fixed.fallenSeconds==0,"Hinge does not freeze walking or collapse the body");
        System.out.printf("HINGE 60s max sideways deviation before=%.4f after=%.4f m; distance=%.4f m%n",before,after,fixed.distance);
        // A passive hinge reacts internally and follows the body's orientation.
        EvoCore.Creature c=make(3);EvoCore.HingeLimit h=c.hingeLimits.get(0);
        for(EvoCore.Node n:c.nodes){double x=n.p.x,y=n.p.y,z=n.p.z;n.p.x=.6*x+.8*z+3;n.p.z=-.8*x+.6*z-2;n.p.y=y+1;}
        h.measure(c.nodes);check(Math.abs(h.value-h.rest)<1e-12,"Hinge follows rotated and translated body");
        c.nodes[8].p.z+=.25;h.measure(c.nodes);double displaced=Math.abs(h.value-h.rest);
        EvoCore.Vec center=massCenter(c.nodes);for(int i=0;i<20;i++)h.solve(c.nodes);h.measure(c.nodes);
        check(displaced>.1&&Math.abs(h.value-h.rest)<=h.room+1e-9,"Passive hinge recovers lateral perturbation");
        check(massCenter(c.nodes).distance(center)<1e-12,"Hinge reactions conserve center of mass");
        int episodes=0;double maxRelative=0,minBend=1;
        for(int terrain=0;terrain<3;terrain++)for(int shape=0;shape<3;shape++)for(int seed=0;seed<2;seed++)for(boolean free:new boolean[]{false,true}){
            EvoCore.BodyPlan p=shape==0?new EvoCore.BodyPlan():shape==1?new EvoCore.BodyPlan(1.3,.7,.8):new EvoCore.BodyPlan(2.5,1.5,1.7);
            p.design=BodyDesign.standard(p);
            c=new EvoCore.Creature(EvoCore.Genome.random(new Random(2301+seed)),p,new EvoCore.Terrain(terrain),true,true,free,0);
            double[] sign=new double[4];for(int i=0;i<4;i++)sign[i]=Math.signum(bend(c,i));
            for(int t=0;t<3600;t++){
                if(t==360)c.push(0,.35);if(t==720)c.push(0,-.35);c.step();
                for(int i=0;i<4;i++){
                    double e=error(c,i)/p.height,b=sign[i]*bend(c,i)/p.height;
                    maxRelative=Math.max(maxRelative,e);minBend=Math.min(minBend,b);
                    if(!Double.isFinite(e)||e>.035||b<=0)throw new AssertionError("Twisted or reversed knee in stress episode "+episodes);
                }
            }
            check(!c.failed&&c.fallenSeconds==0,"Stressed hinge body remains upright "+episodes);episodes++;
        }
        System.out.printf("HINGE_STRESS episodes=%d max deviation/height=%.4f minimum signed knee bend/height=%.4f%n",episodes,maxRelative,minBend);
        System.out.println("HINGE_TEST_PASS checks="+checks);
    }
}
