import java.util.ArrayList;
import java.util.List;
import java.util.TreeMap;

/** Read-only analysis of completed body trials. Never changes training or its RNG. */
public class BodyAnalysis {
    public static final double MIN_DISTANCE=.25, SLIP_SPEED=.08;
    public static double speed(EvoCore.Snapshot s){return s.duration>0?s.distance/s.duration:Double.NaN;}
    public static double costPerMetre(EvoCore.Snapshot s){return s.distance>=MIN_DISTANCE?s.cost/s.distance:Double.NaN;}
    public static class Stats {
        public int n;
        public double mean,m2;
        public void add(double value){if(!Double.isFinite(value))return;n++;double delta=value-mean;mean+=delta/n;m2+=delta*(value-mean);}
        public double sd(){return n>1?Math.sqrt(Math.max(0,m2/(n-1))):Double.NaN;}
    }
    public static class Summary {
        public int count,successes;
        public final Stats speed=new Stats(),tilt=new Stats(),fallen=new Stats(),slip=new Stats(),cost=new Stats();
        public void add(LabCore.Record r){
            count++;if(r.result.outcome.equals("goal"))successes++;
            speed.add(BodyAnalysis.speed(r.result));tilt.add(r.result.tilt);fallen.add(r.result.fallen);slip.add(r.result.slip);cost.add(costPerMetre(r.result));
        }
    }
    public static class Pair {
        public final long seed;
        public LabCore.Record a,b;
        Pair(long seed){this.seed=seed;}
        public boolean complete(){return LabCore.bodyComparable(a,b);}
    }
    public static class Report {
        public final ArrayList<Pair> pairs=new ArrayList<Pair>();
        public final Summary a=new Summary(),b=new Summary();
        public final Stats speedDelta=new Stats(),fallenDelta=new Stats(),costDelta=new Stats();
        public int matched,successDelta;
        public Report(List<LabCore.Record> records,String batch){
            TreeMap<Long,Pair> bySeed=new TreeMap<Long,Pair>();
            for(LabCore.Record r:records)if(r.kind.equals("body-comparison")&&r.batchId.equals(batch)&&(r.group.equals("body-a")||r.group.equals("body-b"))){
                Pair p=bySeed.get(r.config.seed);if(p==null){p=new Pair(r.config.seed);bySeed.put(p.seed,p);}
                if(r.group.equals("body-a"))p.a=r;else p.b=r;
            }
            pairs.addAll(bySeed.values());
            for(Pair p:pairs){
                if(p.a!=null)a.add(p.a);if(p.b!=null)b.add(p.b);
                if(!p.complete())continue;matched++;
                speedDelta.add(speed(p.b.result)-speed(p.a.result));fallenDelta.add(p.b.result.fallen-p.a.result.fallen);
                costDelta.add(costPerMetre(p.b.result)-costPerMetre(p.a.result));
                successDelta+=(p.b.result.outcome.equals("goal")?1:0)-(p.a.result.outcome.equals("goal")?1:0);
            }
        }
    }
    /** A stride is forward displacement between confirmed touchdowns of the
     * same foot, after a real swing. Debounce contact chatter at physics rate. */
    public static class Strides {
        private final double[] downSince={-1,-1,-1,-1},upSince={-1,-1,-1,-1},landing=new double[4],lastLanding=new double[4];
        private final boolean[] confirmed=new boolean[4],hasLanding=new boolean[4],swung=new boolean[4];
        public final Stats left=new Stats(),right=new Stats();
        public void observe(double time,boolean[] contact,double[] x){
            if(time<.8)return;
            for(int i=0;i<4;i++){
                if(contact[i]){
                    if(downSince[i]<0){downSince[i]=time;landing[i]=x[i];}
                    if(!confirmed[i]&&time-downSince[i]>=.05-1e-9){
                        if(hasLanding[i]&&swung[i])(i%2==0?left:right).add(landing[i]-lastLanding[i]);
                        if(!hasLanding[i]||swung[i]){lastLanding[i]=landing[i];hasLanding[i]=true;}
                        confirmed[i]=true;swung[i]=false;
                    }
                    upSince[i]=-1;
                }else{
                    downSince[i]=-1;if(upSince[i]<0)upSince[i]=time;
                    if(time-upSince[i]>=.08-1e-9){confirmed[i]=false;swung[i]=true;}
                }
            }
        }
        public double difference(){return left.n>0&&right.n>0?Math.abs(left.mean-right.mean):Double.NaN;}
    }
    public static class Frame {
        public final double time,tilt,slip,strideDifference,leftStride,rightStride;
        public final int contacts,sliding,leftCount,rightCount;
        Frame(EvoCore.Creature c,Strides strides){
            time=c.time;tilt=Math.toDegrees(Math.hypot(c.pitch,c.roll));slip=c.footSlip;
            strideDifference=strides.difference();leftCount=strides.left.n;rightCount=strides.right.n;
            leftStride=leftCount>0?strides.left.mean:Double.NaN;rightStride=rightCount>0?strides.right.mean:Double.NaN;
            int contactBits=0,slipBits=0;
            for(int i=0;i<4;i++){
                if(c.footContact[i])contactBits|=1<<i;
                if(c.time>=.8&&c.footContact[i]&&c.stance[i]&&c.nodes[8+i].horizontalSpeed()>SLIP_SPEED)slipBits|=1<<i;
            }
            contacts=contactBits;sliding=slipBits;
        }
    }
    /** 20 Hz plot samples from the original 120 Hz solver; incremental and bounded. */
    public static class Trace {
        public final LabCore.Record record;
        public final EvoCore.Creature creature;
        public final ArrayList<Frame> frames=new ArrayList<Frame>();
        public final Strides strides=new Strides();
        public final int targetTicks;
        public int ticks;
        public boolean done,matches;
        private final double[] feetX=new double[4];
        public Trace(LabCore.Record record){
            this.record=record;creature=record.evaluationConfig.creature(record.champion);
            double duration=record.result.duration>0?record.result.duration:record.evaluationConfig.ticks()*EvoCore.DT;
            targetTicks=Math.max(1,Math.min(21600,(int)Math.round(duration/EvoCore.DT)));
            frames.add(new Frame(creature,strides));
        }
        public void step(){
            if(done)return;
            creature.step();ticks++;
            for(int i=0;i<4;i++)feetX[i]=creature.nodes[8+i].p.x;
            strides.observe(creature.time,creature.footContact,feetX);
            done=ticks>=targetTicks||creature.arrived||creature.failed;
            if(ticks%6==0||done)frames.add(new Frame(creature,strides));
            if(done)matches=Math.abs(creature.score()-record.result.score)<1e-7
                &&Math.abs(creature.footSlip-record.result.slip)<1e-7
                &&Math.abs(creature.tiltRmsDegrees()-record.result.tilt)<1e-7;
        }
        public Frame at(double seconds){
            int lo=0,hi=frames.size()-1;
            while(lo<hi){int mid=(lo+hi+1)/2;if(frames.get(mid).time<=seconds+1e-9)lo=mid;else hi=mid-1;}
            return frames.get(lo);
        }
        public double end(){return frames.get(frames.size()-1).time;}
    }
}
