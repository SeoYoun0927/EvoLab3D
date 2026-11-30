import java.util.ArrayList;

/** Editable four-legged morphology. Coordinates are fractions of body dimensions. */
public class BodyDesign {
    public boolean jointLimits=false;
    public int mechanicsVersion=1;
    public final EvoCore.Vec[] joints=new EvoCore.Vec[12];
    public final ArrayList<Connection> connections=new ArrayList<Connection>();
    public static class Connection {
        public int a,b;
        public boolean muscle;
        public double contraction=.35,extension=.25,strength=1;
        public Connection(int a,int b,boolean muscle){this.a=a;this.b=b;this.muscle=muscle;}
        public Connection copy(){Connection c=new Connection(a,b,muscle);c.contraction=contraction;c.extension=extension;c.strength=strength;return c;}
    }
    public BodyDesign copy(){BodyDesign d=new BodyDesign();d.jointLimits=jointLimits;d.mechanicsVersion=mechanicsVersion;for(int i=0;i<12;i++)d.joints[i]=joints[i].copy();for(Connection c:connections)d.connections.add(c.copy());return d;}
    public static BodyDesign standard(EvoCore.BodyPlan p){
        BodyDesign d=new BodyDesign();d.jointLimits=true;d.mechanicsVersion=3;
        for(int i=0;i<4;i++){
            double x=i<2?.5:-.5,z=(i%2==0?-1:1)*.5,side=i%2==0?-1:1;
            d.joints[i]=new EvoCore.Vec(x,0,z);
            // A rearward knee lever and slight foot offset let a single
            // hip-to-foot actuator generate both lift and fore-aft motion.
            d.joints[4+i]=new EvoCore.Vec(x-.30*p.height/p.length,-.49,z+side*.06/p.width);
            d.joints[8+i]=new EvoCore.Vec(x-.10*p.height/p.length,-1,z+side*.12/p.width);
        }
        for(int a=0;a<4;a++)for(int b=a+1;b<4;b++)d.connections.add(new Connection(a,b,false));
        for(int i=0;i<4;i++){
            d.connections.add(new Connection(i,4+i,false));d.connections.add(new Connection(4+i,8+i,false));
            // One basic hip-to-foot actuator per leg; no cross-body actuators.
            d.connections.add(new Connection(i,8+i,true));
        }
        return d;
    }
    public EvoCore.Vec position(int i,EvoCore.BodyPlan p){EvoCore.Vec v=joints[i];return new EvoCore.Vec(v.x*p.length,v.y*p.height,v.z*p.width);}
    public int find(int a,int b){for(int i=0;i<connections.size();i++){Connection c=connections.get(i);if(c.a==a&&c.b==b||c.a==b&&c.b==a)return i;}return -1;}
    public String problem(EvoCore.BodyPlan p){
        if(mechanicsVersion<1||mechanicsVersion>3)return "지원하지 않는 몸 동작 버전입니다.";
        for(int i=0;i<12;i++){
            EvoCore.Vec v=joints[i];
            if(v==null||!Double.isFinite(v.x)||!Double.isFinite(v.y)||!Double.isFinite(v.z)||Math.abs(v.x)>1.1||Math.abs(v.z)>1.1||v.y< -1.3||v.y>.3)return "관절 위치가 설계 범위를 벗어났어요.";
            for(int j=0;j<i;j++)if(position(i,p).distance(position(j,p))<.07)return "겹친 관절을 7cm 이상 떨어뜨려 주세요.";
        }
        if((joints[0].x+joints[1].x-joints[2].x-joints[3].x)*.5<.3||(joints[1].z+joints[3].z-joints[0].z-joints[2].z)*.5<.3)return "몸통의 앞뒤·좌우 순서를 유지해 주세요.";
        for(int i=0;i<4;i++){
            if(joints[i].y-joints[8+i].y<.35)return "발은 연결된 몸통 관절보다 충분히 아래에 있어야 해요.";
            if(position(i,p).distance(position(4+i,p))<.12||position(4+i,p).distance(position(8+i,p))<.12)return "다리 뼈는 12cm 이상이어야 해요.";
        }
        if(connections.size()>66)return "연결이 너무 많아요.";
        boolean[][] edges=new boolean[12][12];int muscles=0;
        for(Connection c:connections){
            if(c.a<0||c.a>=12||c.b<0||c.b>=12||c.a==c.b||edges[c.a][c.b])return "잘못되었거나 중복된 연결이 있어요.";
            edges[c.a][c.b]=edges[c.b][c.a]=true;
            if(!Double.isFinite(c.contraction)||!Double.isFinite(c.extension)||!Double.isFinite(c.strength)||c.contraction<0||c.contraction>.45||c.extension<0||c.extension>.3||c.strength<.1||c.strength>1)return "근육 설정 범위를 확인해 주세요.";
            if(c.muscle)muscles++;
        }
        for(int i=0;i<4;i++){
            int a=find(i,4+i),b=find(4+i,8+i);
            if(a<0||b<0||connections.get(a).muscle||connections.get(b).muscle)return "각 다리의 몸통–무릎–발을 뼈로 연결해 주세요.";
        }
        boolean[] seen=new boolean[12];seen[0]=true;
        for(int pass=0;pass<12;pass++)for(Connection c:connections)if(seen[c.a]||seen[c.b])seen[c.a]=seen[c.b]=true;
        for(boolean s:seen)if(!s)return "모든 관절이 하나의 몸으로 연결되어야 해요.";
        if(muscles==0)return "학습에 사용할 근육을 하나 이상 연결해 주세요.";
        return "";
    }
    public void validate(EvoCore.BodyPlan p){String problem=problem(p);if(!problem.isEmpty())throw new IllegalArgumentException(problem);}
    public static boolean same(BodyDesign a,BodyDesign b){
        if(a==null||b==null)return a==b;if(a.mechanicsVersion!=b.mechanicsVersion||a.jointLimits!=b.jointLimits||a.connections.size()!=b.connections.size())return false;
        for(int i=0;i<12;i++)if(a.joints[i].distance(b.joints[i])>1e-9)return false;
        for(int i=0;i<a.connections.size();i++){Connection x=a.connections.get(i),y=b.connections.get(i);if(x.a!=y.a||x.b!=y.b||x.muscle!=y.muscle||x.contraction!=y.contraction||x.extension!=y.extension||x.strength!=y.strength)return false;}
        return true;
    }
}
