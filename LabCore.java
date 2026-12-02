import java.util.ArrayList;
import java.util.List;

/** Experiment orchestration. No UI, files, fabricated metrics or background threads. */
public class LabCore {
    public static class Config {
        public final EvoCore.BodyPlan body;
        public final int terrain,objective;
        public final long seed;
        public final boolean balance,natural,free;
        public final double goalDistance;
        public Config(EvoCore.BodyPlan body,int terrain,long seed,boolean balance,boolean natural,boolean free,int objective) {
            this(body,terrain,seed,balance,natural,free,objective,0);
        }
        public Config(EvoCore.BodyPlan body,int terrain,long seed,boolean balance,boolean natural,boolean free,int objective,double goalDistance) {
            EvoCore.validateGoal(goalDistance);this.goalDistance=goalDistance;
            if(body==null||terrain<0||terrain>2||objective<0||objective>EvoCore.ROUTE_OBJECTIVE||(!natural&&(free||objective!=0)))
                throw new IllegalArgumentException("Invalid experiment settings");
            if(!Double.isFinite(body.length)||!Double.isFinite(body.width)||!Double.isFinite(body.height)
                ||body.length<1.3-1e-6||body.length>2.5+1e-6||body.width<.7-1e-6||body.width>1.5+1e-6||body.height<.8-1e-6||body.height>1.7+1e-6)
                throw new IllegalArgumentException("Invalid body dimensions");
            this.body=new EvoCore.BodyPlan(Math.max(1.3,Math.min(2.5,body.length)),Math.max(.7,Math.min(1.5,body.width)),Math.max(.8,Math.min(1.7,body.height)));
            this.body.design=body.design==null?null:body.design.copy();
            if(this.body.design!=null){if(!natural)throw new IllegalArgumentException("Designed body needs current physics");this.body.design.validate(this.body);}
            this.terrain=terrain;this.seed=seed;this.balance=balance;
            this.natural=natural;this.free=free;this.objective=objective;
        }
        public Config at(int terrain,boolean balance) {return new Config(body,terrain,seed,balance,natural,free,objective);}
        public Config with(long seed,boolean free) {return new Config(body,terrain,seed,balance,true,free,objective,goalDistance);}
        public Config withGoal(double distance) {return new Config(body,terrain,seed,balance,natural,free,objective,distance);}
        public EvoCore.Creature creature(EvoCore.Genome genome) {
            return new EvoCore.Creature(genome,body,new EvoCore.Terrain(terrain),balance,natural,free,objective).withGoal(goalDistance);
        }
        public EvoCore.Evolution evolution(EvoCore.Genome ancestor) {
            return new EvoCore.Evolution(seed,body,new EvoCore.Terrain(terrain),balance,natural,free,objective,ancestor,goalDistance);
        }
        public int ticks() {return (int)Math.round(EvoCore.trialSeconds(natural,goalDistance)/EvoCore.DT);}
    }
    public static class Record {
        public final String id,label,kind,sourceId,batchId,group;
        public final Config config;
        public final Config evaluationConfig;
        public final EvoCore.Genome champion,baseline;
        public final EvoCore.Snapshot result;
        public final ArrayList<EvoCore.Snapshot> timeline;
        public final ArrayList<Double> best,mean;
        public final int generations;
        public Record(String id,String label,String kind,String sourceId,String batchId,String group,
                      Config config,EvoCore.Genome champion,EvoCore.Genome baseline,EvoCore.Snapshot result,
                      List<EvoCore.Snapshot> timeline,List<Double> best,List<Double> mean,int generations) {
            this(id,label,kind,sourceId,batchId,group,config,champion,baseline,result,timeline,best,mean,generations,config);
        }
        public Record(String id,String label,String kind,String sourceId,String batchId,String group,
                      Config config,EvoCore.Genome champion,EvoCore.Genome baseline,EvoCore.Snapshot result,
                      List<EvoCore.Snapshot> timeline,List<Double> best,List<Double> mean,int generations,Config evaluationConfig) {
            if(config.seed!=evaluationConfig.seed||config.terrain!=evaluationConfig.terrain||config.balance!=evaluationConfig.balance||config.natural!=evaluationConfig.natural||config.free!=evaluationConfig.free||config.objective!=evaluationConfig.objective
                ||config.body.length!=evaluationConfig.body.length||config.body.width!=evaluationConfig.body.width||config.body.height!=evaluationConfig.body.height||!BodyDesign.same(config.body.design,evaluationConfig.body.design))
                throw new IllegalArgumentException("Evaluation must preserve training body and conditions");
            this.id=id;this.label=label;this.kind=kind;this.sourceId=sourceId;this.batchId=batchId;this.group=group;
            this.config=config;this.champion=champion.copy();this.baseline=baseline.copy();this.result=result;
            this.timeline=new ArrayList<EvoCore.Snapshot>(timeline);this.best=new ArrayList<Double>(best);
            this.mean=new ArrayList<Double>(mean);this.generations=generations;
            this.evaluationConfig=evaluationConfig;
        }
    }
    public static EvoCore.Snapshot evaluate(Config config,EvoCore.Genome genome) {
        EvoCore.Creature c=config.creature(genome);
        for(int i=0;i<config.ticks();i++) c.step();
        return new EvoCore.Snapshot(0,c);
    }
    public static Record capture(String id,String label,String source,Config config,EvoCore.Evolution evolution) {
        if(evolution.completedGenerations<1) throw new IllegalStateException("No completed generation");
        EvoCore.Snapshot result=null;
        if(config.goalDistance>0)for(int i=evolution.snapshots.size()-1;i>=0;i--){
            EvoCore.Snapshot s=evolution.snapshots.get(i);
            if(s.score==evolution.bestScore&&java.util.Arrays.equals(s.genome.genes,evolution.champion.genes)){result=s;break;}
        }
        if(result==null)result=evaluate(config,evolution.champion);
        return new Record(id,label,evolution.goalReached?"goal":"training",source,"","",config,evolution.champion,evolution.baseline,result,
            evolution.snapshots,evolution.bestHistory,evolution.meanHistory,evolution.completedGenerations);
    }
    public static class Task {
        public final Config config;
        public final Config evaluationConfig;
        public final String label,kind,source,group;
        public final int generations;
        public final EvoCore.Genome ancestor;
        public Task(Config config,String label,String kind,String source,String group,int generations,EvoCore.Genome ancestor) {
            this(config,label,kind,source,group,generations,ancestor,config);
        }
        public Task(Config config,String label,String kind,String source,String group,int generations,EvoCore.Genome ancestor,Config evaluationConfig) {
            if(generations<0||generations>100) throw new IllegalArgumentException("Invalid generation budget");
            this.config=config;this.label=label;this.kind=kind;this.source=source;this.group=group;this.generations=generations;
            this.ancestor=ancestor==null?null:ancestor.copy();
            this.evaluationConfig=evaluationConfig;
            if(generations==0&&ancestor==null) throw new IllegalArgumentException("Test needs an existing controller");
        }
    }
    /** Incremental runner: the app gives it a small wall-clock slice each frame. */
    public static class Batch {
        public final String id;
        public final ArrayList<Task> tasks;
        public final ArrayList<Record> completed=new ArrayList<Record>();
        public boolean cancelled;
        public int index;
        public EvoCore.Evolution training;
        public EvoCore.Creature evaluation;
        private int evaluationTicks;
        public Batch(String id,List<Task> tasks) {
            if(tasks.isEmpty()) throw new IllegalArgumentException("Empty batch");
            this.id=id;this.tasks=new ArrayList<Task>(tasks);
        }
        public boolean done() {return cancelled||index>=tasks.size();}
        public void cancel() {cancelled=true;training=null;evaluation=null;}
        public double progress() {
            if(index>=tasks.size()) return 1;
            Task task=tasks.get(index);
            double units=task.generations+1;
            double partial=training==null?0:training.completedGenerations+training.elapsed/training.episodeSeconds();
            if(evaluation!=null) partial=task.generations+(double)evaluationTicks/task.evaluationConfig.ticks();
            return (index+Math.min(units,partial)/units)/tasks.size();
        }
        public void step() {
            if(done())return;
            Task task=tasks.get(index);
            if(training==null&&evaluation==null) {
                if(task.generations>0) training=task.config.evolution(task.ancestor);
                else evaluation=task.evaluationConfig.creature(task.ancestor);
            }
            if(evaluation==null) {
                if(!training.goalReached&&training.completedGenerations<task.generations) {training.step();return;}
                evaluation=task.evaluationConfig.creature(training.champion);evaluationTicks=0;
            }
            evaluation.step();evaluationTicks++;
            if(evaluationTicks<task.evaluationConfig.ticks()) return;
            ArrayList<EvoCore.Snapshot> timeline=training==null?new ArrayList<EvoCore.Snapshot>():training.snapshots;
            ArrayList<Double> best=training==null?new ArrayList<Double>():training.bestHistory;
            ArrayList<Double> mean=training==null?new ArrayList<Double>():training.meanHistory;
            EvoCore.Genome baseline=training==null?task.ancestor:training.baseline;
            int actualGenerations=training==null?0:training.completedGenerations;
            EvoCore.Snapshot result=task.kind.equals("body-comparison")
                ?new EvoCore.Snapshot(actualGenerations,evaluation,evaluation.arrived?"goal":evaluation.failed?"failed":"timeout",task.evaluationConfig.goalDistance,evaluation.arrived?evaluation.time:evaluationTicks*EvoCore.DT)
                :new EvoCore.Snapshot(actualGenerations,evaluation);
            completed.add(new Record(id+"-"+index,task.label,training!=null&&training.goalReached?"goal":task.kind,task.source,id,task.group,task.config,
                evaluation.genome,baseline,result,timeline,best,mean,actualGenerations,task.evaluationConfig));
            index++;training=null;evaluation=null;evaluationTicks=0;
        }
    }
    public static ArrayList<Task> strategyComparison(Config config,int generations) {
        ArrayList<Task> tasks=new ArrayList<Task>();
        for(int seed=0;seed<3;seed++) for(int strategy=0;strategy<2;strategy++) {
            boolean free=strategy==1;String group=free?"free":"four-beat";
            tasks.add(new Task(config.with(config.seed+97L*seed,free).withGoal(0),group+" / seed "+(seed+1),"strategy","",group,generations,null));
        }
        return tasks;
    }
    /** Body is the only changed variable. Training uses full 14s episodes with
     * identical initial genomes; the final goal trial is separate from training. */
    public static ArrayList<Task> bodyComparison(Config common,EvoCore.BodyPlan a,EvoCore.BodyPlan b,int generations,double goal) {
        if(!common.natural||goal<=0)throw new IllegalArgumentException("Body comparison needs current physics and a finish distance");
        EvoCore.validateGoal(goal);
        if(a.design==null||b.design==null||a.design.mechanicsVersion!=b.design.mechanicsVersion)throw new IllegalArgumentException("두 몸의 물리 버전이 같아야 합니다. 기본 몸을 복원한 뒤 편집하세요.");
        ArrayList<Task> tasks=new ArrayList<Task>();
        for(int seed=0;seed<3;seed++)for(int side=0;side<2;side++){
            Config config=new Config(side==0?a:b,common.terrain,common.seed+97L*seed,common.balance,true,common.free,common.objective,0);
            String group=side==0?"body-a":"body-b";
            tasks.add(new Task(config,(side==0?"몸 A":"몸 B")+" · 시드 "+(seed+1),"body-comparison","",group,generations,null,config.withGoal(goal)));
        }
        return tasks;
    }
    public static boolean bodyComparable(Record a,Record b){
        if(a==null||b==null||!a.kind.equals("body-comparison")||!b.kind.equals("body-comparison")||a.batchId.isEmpty()||!a.batchId.equals(b.batchId))return false;
        if(!(a.group.equals("body-a")&&b.group.equals("body-b")||a.group.equals("body-b")&&b.group.equals("body-a")))return false;
        Config x=a.evaluationConfig,y=b.evaluationConfig;
        return x.seed==y.seed&&x.terrain==y.terrain&&x.goalDistance==y.goalDistance&&x.balance==y.balance&&x.natural==y.natural&&x.free==y.free&&x.objective==y.objective&&a.generations==b.generations;
    }
    public static class BodySummary {
        public int count,successes;
        public double speed,fallen,costRate;
        public BodySummary(List<Record> records,String batch,String group){
            for(Record r:records)if(r.kind.equals("body-comparison")&&r.batchId.equals(batch)&&r.group.equals(group)){
                count++;if(r.result.outcome.equals("goal"))successes++;
                double duration=Math.max(EvoCore.DT,r.result.duration);
                speed+=r.result.distance/duration;fallen+=r.result.fallen;costRate+=r.result.cost/duration;
            }
            if(count>0){speed/=count;fallen/=count;costRate/=count;}
        }
    }
    public static ArrayList<Task> transferTests(Record source) {
        ArrayList<Task> tasks=new ArrayList<Task>();
        for(int terrain=0;terrain<3;terrain++) for(int feedback=0;feedback<2;feedback++) {
            Config config=source.config.at(terrain,feedback==1);
            tasks.add(new Task(config,"terrain "+terrain+" / balance "+feedback,"transfer",source.id,
                feedback==1?"balance-on":"balance-off",0,source.champion));
        }
        return tasks;
    }
    public static ArrayList<Task> adaptationComparison(Record source,int terrain,int generations) {
        ArrayList<Task> tasks=new ArrayList<Task>();
        for(int seed=0;seed<3;seed++) for(int warm=0;warm<2;warm++) {
            Config original=source.config;
            Config config=new Config(original.body,terrain,original.seed+97L*seed,original.balance,original.natural,original.free,original.objective);
            String group=warm==1?"adapt":"fresh";
            tasks.add(new Task(config,group+" / seed "+(seed+1),"adaptation",source.id,group,generations,warm==1?source.champion:null));
        }
        return tasks;
    }
    public static double mean(List<Record> records,String group) {
        double sum=0;int n=0;for(Record r:records)if(r.group.equals(group)){sum+=r.result.score;n++;}
        return n==0?Double.NaN:sum/n;
    }
    public static double deviation(List<Record> records,String group) {
        double mean=mean(records,group),sum=0;int n=0;
        for(Record r:records)if(r.group.equals(group)){double d=r.result.score-mean;sum+=d*d;n++;}
        return n<2?0:Math.sqrt(sum/(n-1));
    }
}
