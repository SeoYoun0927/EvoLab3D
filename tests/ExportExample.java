import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;

/** Generates the shipped example by actually evaluating the finish line. */
public class ExportExample {
    public static void main(String[] args) throws Exception {
        if (args.length!=1) {
            System.err.println("Usage: java ExportExample /absolute/path/example_result.json");
            System.exit(2);
        }
        final long seed=20261118L;
        final double goal=5;
        EvoCore.BodyPlan body=new EvoCore.BodyPlan();
        body.design=BodyDesign.standard(body);
        EvoCore.Terrain terrain=new EvoCore.Terrain(0);
        EvoCore.Evolution experiment=new EvoCore.Evolution(seed,body,terrain,true,true,false,0,null,goal);
        while (!experiment.goalReached&&experiment.completedGenerations<50) experiment.step();
        if(!experiment.goalReached)throw new AssertionError("Example failed to reach finish");
        int generations=experiment.completedGenerations;

        EvoCore.Creature replay=new EvoCore.Creature(experiment.champion,body,terrain,true,true).withGoal(goal);
        for (int i=0;i<Math.round(experiment.episodeSeconds()/EvoCore.DT);i++) replay.step();
        if (Math.abs(replay.score()-experiment.bestScore)>1e-10)
            throw new AssertionError("Champion score did not reproduce before export");

        Path path=Path.of(args[0]).toAbsolutePath();
        if (path.getParent()!=null) Files.createDirectories(path.getParent());
        try (PrintWriter out=new PrintWriter(Files.newBufferedWriter(path,StandardCharsets.UTF_8))) {
            out.println("{");
            out.println("  \"format\": \"evolab3d-result-v6\",");
            out.println("  \"controller\": \"experiment-walk-v1\",");
            out.println("  \"naturalGait\": true, \"freeGait\": false, \"objective\": 0,");
            out.println("  \"finishDistance\": "+goal+", \"goalReached\": true,");
            writeBody(out,body.design);
            out.println("  \"snapshots\": [");
            for(int i=0;i<experiment.snapshots.size();i++){
                EvoCore.Snapshot s=experiment.snapshots.get(i);
                out.println("    {\"duration\":"+s.duration+",\"generation\":"+s.generation+",\"score\":"+s.score+",\"distance\":"+s.distance+",\"tilt\":"+s.tilt+",\"fallen\":"+s.fallen+",\"cost\":"+s.cost+",\"slip\":"+s.slip+",");
                writeArray(out,"genome",s.genome.genes,false);
                out.println("    }"+(i+1<experiment.snapshots.size()?",":""));
            }
            out.println("  ],");
            out.println("  \"balanceEnabled\": true,");
            out.println("  \"description\": \"Actual default-seed training to a 5m finish line; arrival replay verified. Simplified 3D particle physics.\",");
            out.println("  \"seed\": "+seed+",");
            out.println("  \"terrain\": "+terrain.mode+",");
            out.println("  \"length\": "+body.length+",");
            out.println("  \"width\": "+body.width+",");
            out.println("  \"height\": "+body.height+",");
            out.println("  \"bestScore\": "+experiment.bestScore+",");
            writeArray(out,"champion",experiment.champion.genes,true);
            writeArray(out,"baseline",experiment.baseline.genes,true);
            writeArray(out,"bestHistory",toArray(experiment.bestHistory),true);
            writeArray(out,"meanHistory",toArray(experiment.meanHistory),false);
            out.println("}");
            if (out.checkError()) throw new IllegalStateException("Could not write example result");
        }
        System.out.println("Exported actual "+generations+"-generation result: "+path);
        System.out.println("fitness="+experiment.bestScore+", distance="+replay.goalProgress()+" m");
    }

    private static void writeBody(PrintWriter out,BodyDesign d){
        out.println("  \"bodyDesign\": {\"format\":\"body-design-v3\",\"jointLimits\":"+d.jointLimits+",\"mechanicsVersion\":"+d.mechanicsVersion+",\"joints\":[");
        for(int i=0;i<12;i++){EvoCore.Vec v=d.joints[i];out.println("    ["+v.x+","+v.y+","+v.z+"]"+(i<11?",":""));}
        out.println("  ],\"connections\":[");
        for(int i=0;i<d.connections.size();i++){
            BodyDesign.Connection c=d.connections.get(i);
            out.println("    {\"a\":"+c.a+",\"b\":"+c.b+",\"muscle\":"+c.muscle+",\"contraction\":"+c.contraction+",\"extension\":"+c.extension+",\"strength\":"+c.strength+"}"+(i+1<d.connections.size()?",":""));
        }
        out.println("  ]},");
    }

    private static double[] toArray(ArrayList<Double> values) {
        double[] result=new double[values.size()];
        for(int i=0;i<result.length;i++) result[i]=values.get(i);
        return result;
    }

    private static void writeArray(PrintWriter out,String name,double[] values,boolean comma) {
        out.print("  \""+name+"\": [");
        for (int i=0;i<values.length;i++) {
            if(!Double.isFinite(values[i])) throw new IllegalStateException("Non-finite result");
            if(i>0) out.print(", ");
            out.print(Double.toString(values[i]));
        }
        out.println("]"+(comma?",":""));
    }
}
