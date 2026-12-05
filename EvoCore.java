import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.Random;

/**
 * Dependency-free, deterministic 3D locomotion experiment.
 * Coordinates: metres, y up, +x forward. This is a simplified position-based
 * particle simulation, not a biomechanical model or a rigid-body engine.
 * Every displacement comes from gravity, internal actuator constraints and
 * contact friction. The optimizer never directly moves the body forwards.
 */
public class EvoCore {
    public static final double DT = 1.0 / 120.0;
    public static final int GENE_COUNT = 13;
    public static final int POPULATION = 24;
    public static final int ROUTE_OBJECTIVE = 3;
    // Body-centre tolerances around the invisible start-to-goal line (metres).
    public static final double ROUTE_MAX_ERROR = .50, ROUTE_RMS_ERROR = .25, ROUTE_FINISH_ERROR = .35;
    private static final double TAU = Math.PI * 2.0;

    public static class Vec {
        public double x, y, z;
        public Vec(double x, double y, double z) { this.x=x; this.y=y; this.z=z; }
        public Vec copy() { return new Vec(x,y,z); }
        public double distance(Vec b) {
            double x=this.x-b.x, y=this.y-b.y, z=this.z-b.z;
            return Math.sqrt(x*x+y*y+z*z);
        }
    }

    public static class Node {
        public double horizontalSpeed(){return Math.hypot(velocity.x,velocity.z);}
        public Vec p;
        public boolean foot;
        public double radius, inverseMass;
        private Vec old, velocity;
        Node(Vec p, boolean foot, double mass, double radius) {
            this.p=p; this.old=p.copy(); this.velocity=new Vec(0,0,0);
            this.foot=foot; this.inverseMass=1.0/mass; this.radius=radius;
        }
    }

    public static class Link {
        public int a,b;
        public boolean muscle;
        public boolean visible;
        /** Signed change of target length, normalized for display. */
        public double activation;
        public double rest;
        public double contraction=.35,extension=.25,strength=1;
        private double target, previousTarget;
        Link(int a,int b,double rest,boolean muscle,boolean visible) {
            this.a=a; this.b=b; this.rest=rest; this.target=rest;
            this.previousTarget=rest; this.muscle=muscle; this.visible=visible;
        }
    }

    public static class BodyPlan {
        public double length=1.8, width=1.05, height=1.15;
        public BodyDesign design;
        public BodyPlan() {}
        public BodyPlan(double length,double width,double height) {
            this.length=length; this.width=width; this.height=height;
        }
        public BodyPlan copy() { BodyPlan p=new BodyPlan(length,width,height);p.design=design==null?null:design.copy();return p; }
        private void validate() {
            if (!Double.isFinite(length) || !Double.isFinite(width) || !Double.isFinite(height)
                    || length<0.8 || length>3.0 || width<0.55 || width>2.0
                    || height<0.55 || height>1.8)
                throw new IllegalArgumentException("Body dimensions outside supported bounds");
            if(design!=null)design.validate(this);
        }
    }

    /** Passive, time-independent joint envelope. No commanded target or energy input. */
    public static class JointStop {
        public final int a,b;
        public final double low,high;
        JointStop(int a,int b,double low,double high){this.a=a;this.b=b;this.low=low;this.high=high;}
    }

    /** Passive knee hinge: constrain sideways foot deviation from the designed
     * hip/knee/torso plane. All four particles receive the constraint reaction;
     * the plane rotates with the body and never follows an animated target. */
    public static class HingeLimit {
        final int[] ids;
        final double[][] g=new double[4][3];
        final double room,rest;
        double value,area;
        HingeLimit(int a,int b,int c,int d,double room,Node[] nodes){ids=new int[]{a,b,c,d};this.room=room;measure(nodes);rest=value;}
        void measure(Node[] nodes){
            Vec a=nodes[ids[0]].p,b=nodes[ids[1]].p,c=nodes[ids[2]].p,d=nodes[ids[3]].p;
            double ux=b.x-a.x,uy=b.y-a.y,uz=b.z-a.z,vx=c.x-a.x,vy=c.y-a.y,vz=c.z-a.z;
            double nx=uy*vz-uz*vy,ny=uz*vx-ux*vz,nz=ux*vy-uy*vx;
            area=Math.sqrt(nx*nx+ny*ny+nz*nz);if(area<1e-8)return;
            nx/=area;ny/=area;nz/=area;
            double wx=d.x-a.x,wy=d.y-a.y,wz=d.z-a.z;
            value=wx*nx+wy*ny+wz*nz;
            // Exact gradients of signed distance, including motion of the plane.
            double qx=(wx-value*nx)/area,qy=(wy-value*ny)/area,qz=(wz-value*nz)/area;
            g[1][0]=vy*qz-vz*qy;g[1][1]=vz*qx-vx*qz;g[1][2]=vx*qy-vy*qx;
            g[2][0]=qy*uz-qz*uy;g[2][1]=qz*ux-qx*uz;g[2][2]=qx*uy-qy*ux;
            g[3][0]=nx;g[3][1]=ny;g[3][2]=nz;
            for(int k=0;k<3;k++)g[0][k]=-g[1][k]-g[2][k]-g[3][k];
        }
        void solve(Node[] nodes){
            measure(nodes);if(area<1e-8)return;
            double error=value-rest;if(Math.abs(error)<=room)return;
            double denom=0;for(int j=0;j<4;j++)for(int k=0;k<3;k++)denom+=nodes[ids[j]].inverseMass*g[j][k]*g[j][k];
            double lambda=(error-Math.copySign(room,error))*.9/denom;
            for(int j=0;j<4;j++){Node n=nodes[ids[j]];double w=lambda*n.inverseMass;n.p.x-=w*g[j][0];n.p.y-=w*g[j][1];n.p.z-=w*g[j][2];}
        }
    }

    public static class Terrain {
        public int mode;
        public static double[] customProfile = new double[64];
        public Terrain(int mode) {
            if (mode<0 || mode>3) throw new IllegalArgumentException("Unknown terrain");
            this.mode=mode;
        }
        public double height(double x,double z) {
            if (mode==1) return x>2.0 ? Math.min(x-2.0,16.0)*0.14 : 0;
            if (mode==2) {
                double ramp=Math.max(0,Math.min(1,(x-1.5)/1.5));
                return ramp*0.075*(Math.sin(2.4*x)+0.45*Math.sin(2.0*z));
            }
            if (mode==3) {
                if (x<=1.0) return 0;
                double t=Math.max(0,Math.min(1,(x-1.0)/12.0))*(customProfile.length-1);
                int i=(int)Math.floor(t);
                int j=Math.min(customProfile.length-1,i+1);
                double f=t-i;
                return customProfile[i]*(1-f)+customProfile[j]*f;
            }
            return 0;
        }
        public Vec normal(double x,double z) {
            double e=0.002;
            double nx=-(height(x+e,z)-height(x-e,z))/(2*e);
            double nz=-(height(x,z+e)-height(x,z-e))/(2*e);
            double k=1.0/Math.sqrt(nx*nx+1+nz*nz);
            return new Vec(nx*k,k,nz*k);
        }
    }

    public static class Genome {
        /** Frequency; 4 phases; 4 stride sizes; 4 foot lift heights. All [0,1]. */
        public double[] genes;
        public Genome(double[] genes) {
            if (genes==null || genes.length!=GENE_COUNT)
                throw new IllegalArgumentException("Expected "+GENE_COUNT+" genes");
            this.genes=genes.clone();
            for (double g:this.genes)
                if (!Double.isFinite(g) || g<0 || g>1)
                    throw new IllegalArgumentException("Genes must be finite numbers in [0,1]");
        }
        public Genome copy() { return new Genome(genes); }
        public static Genome random(Random random) {
            double[] g=new double[GENE_COUNT];
            for (int i=0;i<g.length;i++) g[i]=random.nextDouble();
            return new Genome(g);
        }
        /** A documented starting candidate, not a prerecorded animation. */
        public static Genome starter() {
            return new Genome(new double[]{.28,0,.5,.5,0,.28,.28,.28,.28,.4,.4,.4,.4});
        }
        public double frequency() { return .65+1.45*genes[0]; }
    }

    public static class Creature {
        public Node[] nodes;
        public Link[] links;
        public JointStop[] jointStops=new JointStop[0];
        public final ArrayList<HingeLimit> hingeLimits=new ArrayList<HingeLimit>();
        public Genome genome;
        public BodyPlan plan;
        public Terrain terrain;
        public double time,energy,distance;
        public boolean failed;
        public boolean musclesEnabled=true;
        public double lateralDrift, fallenSeconds;
        public final boolean balanceEnabled;
        public final boolean naturalGait;
        public final boolean freeGait;
        public final int objective;
        public double footSlip,verticalMotion,angularMotion,unsupportedSeconds;
        public final boolean[] stance=new boolean[4];
        private double measuredPitch,measuredRoll;
        /** Measured body pitch/roll in radians, relative to gravity. */
        public double pitch,roll,tiltSquaredTime,balanceActivity;
        public int contactCount;
        public final boolean[] footContact=new boolean[4];
        private double liftReduction;
        private double pitchRate,rollRate,previousPitch,previousRoll;
        private double placementX,placementZ;
        private final Vec[] local=new Vec[12];
        private final Vec[] targets=new Vec[12];
        private final int[] side={-1,1,-1,1};
        private final double[] walkOffsets={0,.5,.25,.75};
        private double startX,startZ;
        private boolean scored;
        private int ticks;
        private double finishDistance,originX,originZ;
        public boolean arrived;
        private double routeError,routeSquaredTime,routeAbsoluteTime,routeMaxError;

        public double routeError(){return routeError;}
        public double routeRms(){return Math.sqrt(routeSquaredTime/Math.max(DT,time));}
        public double routeMaxError(){return routeMaxError;}
        public boolean routeQualified(){
            return Math.abs(routeError)<=ROUTE_FINISH_ERROR&&routeRms()<=ROUTE_RMS_ERROR&&routeMaxError<=ROUTE_MAX_ERROR;
        }

        public Creature withGoal(double metres) {
            validateGoal(metres);
            if(ticks!=0)throw new IllegalStateException("Set finish line before starting");
            finishDistance=metres;originX=center().x;originZ=center().z;return this;
        }
        public double goalDistance(){return finishDistance;}
        public double goalX(){return originX+finishDistance;}
        public double goalZ(){return originZ;}
        public double goalProgress(){return center().x-originX;}

        /** Read-only command phase for display and control; contact is sensed separately. */
        public double gaitCycle(int leg){
            if(leg<0||leg>=4)throw new IllegalArgumentException("Unknown leg");
            double cycle=naturalGait?(.35+.3*genome.genes[0])*Math.max(0,time-.6)
                +(freeGait?genome.genes[1+leg]:walkOffsets[leg]+.02*(genome.genes[1+leg]-.5))
                :genome.frequency()*time+genome.genes[1+leg];
            return cycle-Math.floor(cycle);
        }

        // Three-argument construction retains the original open-loop controller.
        public Creature(Genome genome,BodyPlan plan,Terrain terrain) {
            this(genome,plan,terrain,false);
        }
        public Creature(Genome genome,BodyPlan plan,Terrain terrain,boolean balanceEnabled) {
            this(genome,plan,terrain,balanceEnabled,false);
        }
        public Creature(Genome genome,BodyPlan plan,Terrain terrain,boolean balanceEnabled,boolean naturalGait) {
            this(genome,plan,terrain,balanceEnabled,naturalGait,false,0);
        }
        public Creature(Genome genome,BodyPlan plan,Terrain terrain,boolean balanceEnabled,boolean naturalGait,boolean freeGait,int objective) {
            if(objective<0||objective>ROUTE_OBJECTIVE||(!naturalGait&&(freeGait||objective!=0))) throw new IllegalArgumentException("Unsupported controller settings");
            this.freeGait=freeGait;this.objective=objective;
            if(plan.design!=null&&!naturalGait)throw new IllegalArgumentException("Designed bodies need the current controller");
            plan.validate();
            this.naturalGait=naturalGait;
            this.balanceEnabled=balanceEnabled;
            this.genome=genome.copy(); this.plan=plan.copy();
            this.terrain=new Terrain(terrain.mode);
            nodes=new Node[12];
            for (int i=0;i<4;i++) {
                double x=(i<2?.5:-.5)*plan.length;
                double z=side[i]*plan.width*.5;
                local[i]=new Vec(x,0,z);
                local[8+i]=new Vec(x,-plan.height,z+side[i]*.12);
                local[4+i]=new Vec(x+(naturalGait?(i<2?-1:1)*plan.height*.26:plan.length*.11),-plan.height*.49,z+side[i]*.06);
            }
            double elevation=plan.height+.12;
            if(plan.design!=null) {
                double low=0;
                for(int i=0;i<12;i++){local[i]=plan.design.position(i,plan);low=Math.min(low,local[i].y);}
                elevation=.12-low;
            }
            for (int i=0;i<12;i++) {
                targets[i]=local[i].copy();
                Vec p=new Vec(local[i].x,local[i].y+elevation,local[i].z);
                nodes[i]=new Node(p,i>=8,i<4?1.2:i<8?.12:.22,i<4?.09:i<8?.055:.10);
            }
            ArrayList<Link> ll=new ArrayList<Link>();
            if(plan.design!=null) {
                for(BodyDesign.Connection connection:plan.design.connections) {
                    Link link=new Link(connection.a,connection.b,local[connection.a].distance(local[connection.b]),connection.muscle,true);
                    link.contraction=connection.contraction;link.extension=connection.extension;link.strength=connection.strength;ll.add(link);
                }
            } else {
            for (int a=0;a<4;a++) for (int b=a+1;b<4;b++)
                add(ll,a,b,false,true);
            for (int i=0;i<4;i++) {
                add(ll,i,4+i,false,true);
                add(ll,4+i,8+i,false,true);
                add(ll,i,8+i,true,true);
                add(ll,i^2,8+i,true,false);
                add(ll,i^1,8+i,true,false);
                add(ll,i^2,4+i,false,false);
                add(ll,i^1,4+i,false,false);
            }
            }
            links=ll.toArray(new Link[0]);
            if(plan.design!=null&&plan.design.jointLimits) {
                ArrayList<JointStop> stops=new ArrayList<JointStop>();
                for(int i=0;i<4;i++) {
                    // Constant distance envelopes relative to the torso bound hip
                    // rotation and lateral knee/foot motion, without driving a gait.
                    for(int anchor:new int[]{i^2,i^1}) {
                        double knee=local[anchor].distance(local[4+i]);
                        double foot=local[anchor].distance(local[8+i]);
                        // Allow fore-aft hip flexion while keeping lateral hip play small.
                        double kneeRoom=(plan.design.mechanicsVersion>=3?(anchor==(i^2)?.06:.015):(plan.design.mechanicsVersion>=2?.015:.07))*plan.height,footRoom=.18*plan.height;
                        stops.add(new JointStop(anchor,4+i,Math.max(.05,knee-kneeRoom),knee+kneeRoom));
                        stops.add(new JointStop(anchor,8+i,Math.max(.05,foot-footRoom),foot+footRoom));
                    }
                    // Keep the knee away from complete folding and straight-leg
                    // singularity; accept the user's designed resting bend.
                    double upper=local[i].distance(local[4+i]),lower=local[4+i].distance(local[8+i]);
                    double rest=local[i].distance(local[8+i]);
                    double minimum=Math.sqrt(upper*upper+lower*lower-2*upper*lower*Math.cos(Math.toRadians(65)));
                    double maximum=(upper+lower)*.995;
                    stops.add(new JointStop(i,8+i,Math.min(rest*.95,minimum),Math.max(rest,maximum)));
                }
                jointStops=stops.toArray(new JointStop[0]);
                if(plan.design.mechanicsVersion>=3)for(int i=0;i<4;i++) {
                    HingeLimit h=new HingeLimit(i,4+i,i^2,8+i,.015*plan.height,nodes);
                    if(h.area>=1e-8)hingeLimits.add(h);
                }
            }
            originX=center().x;originZ=center().z;
        }

        private void add(ArrayList<Link> list,int a,int b,boolean muscle,boolean visible) {
            list.add(new Link(a,b,local[a].distance(local[b]),muscle,visible));
        }

        public Vec center() {
            double x=0,y=0,z=0;
            for (int i=0;i<4;i++) { x+=nodes[i].p.x; y+=nodes[i].p.y; z+=nodes[i].p.z; }
            return new Vec(x/4,y/4,z/4);
        }

        /** A bounded external velocity impulse for reproducible balance experiments. */
        public void push(double deltaX,double deltaZ) {
            if(!Double.isFinite(deltaX)||!Double.isFinite(deltaZ)||Math.hypot(deltaX,deltaZ)>3)
                throw new IllegalArgumentException("Push must be finite and at most 3 m/s");
            for(int i=0;i<4;i++) {nodes[i].velocity.x+=deltaX;nodes[i].velocity.z+=deltaZ;}
        }

        public void step() {
            if (failed||arrived) return;
            ticks++; time=ticks*DT;
            senseBalance();
            updateTargets();
            for (Node n:nodes) {
                n.old.x=n.p.x; n.old.y=n.p.y; n.old.z=n.p.z;
                n.velocity.y-=9.81*DT;
                double damping=naturalGait?.98:.9985;
                n.velocity.x*=damping; n.velocity.y*=damping; n.velocity.z*=damping;
                n.p.x+=n.velocity.x*DT; n.p.y+=n.velocity.y*DT; n.p.z+=n.velocity.z*DT;
            }
            // Alternating order reduces systematic directional solver bias.
            for (int iteration=0;iteration<7;iteration++) {
                if ((iteration&1)==0) {
                    for (Link l:links) solve(l);
                } else {
                    for (int j=links.length-1;j>=0;j--) solve(links[j]);
                }
                for(JointStop stop:jointStops)solveStop(stop);
                for(HingeLimit h:hingeLimits)h.solve(nodes);
                for (Node n:nodes) contact(n);
            }
            for (Node n:nodes) {
                n.velocity.x=(n.p.x-n.old.x)/DT;
                n.velocity.y=(n.p.y-n.old.y)/DT;
                n.velocity.z=(n.p.z-n.old.z)/DT;
                double speed2=n.velocity.x*n.velocity.x+n.velocity.y*n.velocity.y+n.velocity.z*n.velocity.z;
                if (!Double.isFinite(speed2) || speed2>2500 || Math.abs(n.p.x)>200
                        || Math.abs(n.p.z)>100 || n.p.y>30 || n.p.y< -10) failed=true;
            }
            Vec c=center();
            // Sample the whole route from the original start, including settling.
            // Returning to the line cannot erase an earlier excursion.
            routeError=c.z-originZ;
            routeAbsoluteTime+=Math.abs(routeError)*DT;
            routeSquaredTime+=routeError*routeError*DT;
            routeMaxError=Math.max(routeMaxError,Math.abs(routeError));
            if (!scored && time>=.8) { startX=c.x; startZ=c.z; scored=true; }
            if (scored) {
                tiltSquaredTime+=(pitch*pitch+roll*roll)*DT;
                if(naturalGait) {
                    double vy=0;
                    for(int i=0;i<4;i++) vy+=nodes[i].velocity.y*.25;
                    verticalMotion+=vy*vy*DT;
                    angularMotion+=((pitch-measuredPitch)*(pitch-measuredPitch)+(roll-measuredRoll)*(roll-measuredRoll))/DT;
                    if(contactCount<2) unsupportedSeconds+=DT;
                    for(int i=0;i<4;i++) if(footContact[i]&&stance[i]) {
                        Vec v=nodes[8+i].velocity;
                        footSlip+=Math.hypot(v.x,v.z)*DT*.25;
                    }
                }
                distance=c.x-startX;
                lateralDrift=c.z-startZ;
                if (c.y-terrain.height(c.x,c.z)<plan.height*.45) fallenSeconds+=DT;
            }
            measuredPitch=pitch;measuredRoll=roll;
            arrived=finishDistance>0&&time>=1.4&&!failed&&c.x>=goalX()&&Math.abs(c.z-originZ)<=1.55
                &&(objective!=ROUTE_OBJECTIVE||routeQualified())
                &&c.y-terrain.height(c.x,c.z)>=plan.height*.55&&contactCount>=2
                &&Math.abs(pitch)<.6&&Math.abs(roll)<.6;
        }

        private static double clamp(double value,double limit) {
            return Math.max(-limit,Math.min(limit,value));
        }

        private void senseBalance() {
            Vec a=nodes[0].p,b=nodes[1].p,c=nodes[2].p,d=nodes[3].p;
            double fx=(a.x+b.x-c.x-d.x)*.5, fy=(a.y+b.y-c.y-d.y)*.5, fz=(a.z+b.z-c.z-d.z)*.5;
            double sx=(b.x+d.x-a.x-c.x)*.5, sy=(b.y+d.y-a.y-c.y)*.5, sz=(b.z+d.z-a.z-c.z)*.5;
            double fh=Math.max(.001,Math.hypot(fx,fz)),sh=Math.max(.001,Math.hypot(sx,sz));
            pitch=Math.atan2(fy,fh);roll=Math.atan2(sy,sh);
            // Filter derivatives: finite-difference contact noise must not drive actuators.
            pitchRate+=.12*(clamp((pitch-previousPitch)/DT,6)-pitchRate);
            rollRate+=.12*(clamp((roll-previousRoll)/DT,6)-rollRate);
            previousPitch=pitch;previousRoll=roll;
            contactCount=0;
            for(int i=0;i<4;i++) {
                Node foot=nodes[8+i];
                double gap=foot.p.y-terrain.height(foot.p.x,foot.p.z)-foot.radius;
                footContact[i]=gap<.025 && foot.velocity.y<.6;
                if(footContact[i]) contactCount++;
            }
            double vx=0,vz=0;
            for(int i=0;i<4;i++) {vx+=nodes[i].velocity.x*.25;vz+=nodes[i].velocity.z*.25;}
            boolean active=balanceEnabled&&musclesEnabled;
            // Recover support under sideways motion; keep forward gait in control of speed.
            double wantedX=active?clamp(-plan.height*(.09*pitch+.008*pitchRate),.06*plan.length):0;
            double wantedZ=active?clamp(-plan.height*(.175*roll+.012*rollRate)+.05*(vx*sx+vz*sz)/sh,.11*plan.width):0;
            placementX+=.08*(wantedX-placementX);placementZ+=.08*(wantedZ-placementZ);
            // Reduce swing height when support is sparse or attitude is unsafe.
            // Smooth all commands; instantaneous leg-length corrections destabilized
            // this approximate constraint solver, so recovery uses foot placement.
            double wantedLift=active?Math.min(.325,Math.hypot(pitch,roll)*(contactCount<2?.8:.4)):0;
            liftReduction+=.1*(wantedLift-liftReduction);
            balanceActivity=active?Math.min(1,(Math.abs(placementX)/(.06*plan.length)
                    +Math.abs(placementZ)/(.11*plan.width)+liftReduction/.325)/3):0;
        }

        /** RMS roll/pitch during the scored part of this episode, in degrees. */
        public double tiltRmsDegrees() {
            return Math.toDegrees(Math.sqrt(tiltSquaredTime/Math.max(DT,time-.8)));
        }

        private void updateTargets() {
            double warm=musclesEnabled?Math.min(1,time/.6):0;
            double meanStride=0,meanLift=0;
            if(naturalGait) for(int j=0;j<4;j++) {
                meanStride+=genome.genes[5+j]*.25;meanLift+=genome.genes[9+j]*.25;
            }
            for (int i=0;i<4;i++) {
                double phase=TAU*(genome.frequency()*time+genome.genes[1+i]);
                double stride=(.04+.42*genome.genes[5+i])*plan.length/1.8*warm;
                double lift=(.03+.40*genome.genes[9+i])*plan.height*warm;
                double dx=-stride*Math.cos(phase);
                double dy=lift*Math.max(0,Math.sin(phase));
                double swing=Math.max(0,Math.sin(phase));
                if(naturalGait) {
                    // Lateral-sequence four-beat walk: hind foot, then the forefoot
                    // on the same side. Bounded phase variations preserve coordination.
                    double cycle=gaitCycle(i);
                    stride=(.12+.12*meanStride)*(1+.12*(genome.genes[5+i]-meanStride))*plan.length/1.8*warm;
                    lift=(.045+.045*meanLift)*(1+.16*(genome.genes[9+i]-meanLift))*plan.height*warm;
                    if(freeGait) {
                        stride=(.12+.12*genome.genes[5+i])*plan.length/1.8*warm;
                        lift=(.045+.045*genome.genes[9+i])*plan.height*warm;
                    }
                    // Four-actuator bodies need enough retraction to actually
                    // clear the ground; preserve saved earlier controllers.
                    if(plan.design!=null&&plan.design.mechanicsVersion>=2)lift*=2;
                    double support=.78;
                    stance[i]=cycle<support || time<.6;
                    if(time<.6) {dx=0;dy=0;swing=0;}
                    else if(stance[i]) {dx=stride*(1-2*cycle/support);dy=0;swing=0;}
                    else {
                        double u=(cycle-support)/(1-support),u2=u*u,u3=u2*u;
                        // Match horizontal stance speed at both ends of swing;
                        // vertical lift has zero velocity at takeoff and landing.
                        double tangent=-2*stride*(1-support)/support;
                        dx=-stride+2*stride*(3*u2-2*u3)+tangent*(2*u3-3*u2+u);
                        swing=16*u2*(1-u)*(1-u);dy=lift*swing;
                    }
                    // Ease into walking without a target jump after settling.
                    double ramp=Math.max(0,Math.min(1,(time-.6)/.8));
                    ramp=ramp*ramp*(3-2*ramp);dx*=ramp;dy*=ramp;
                }
                targets[8+i].x=local[8+i].x+dx;
                targets[8+i].y=local[8+i].y+dy;
                if(balanceEnabled && musclesEnabled) {
                    targets[8+i].x+=placementX*warm;
                    targets[8+i].y=local[8+i].y+dy*(1-liftReduction);
                    targets[8+i].z=local[8+i].z+placementZ*(.3+.7*swing)*warm;
                }
                // Two-segment inverse geometry keeps the visible bones rigid.
                // It specifies internal target distances, not a world-space pose.
                double upper=local[i].distance(local[4+i]);
                double lower=local[4+i].distance(local[8+i]);
                double vx=targets[8+i].x-local[i].x;
                double vy=targets[8+i].y-local[i].y;
                double vz=targets[8+i].z-local[i].z;
                double reach=(upper+lower)*.995;
                if (vx*vx+vy*vy+vz*vz>reach*reach) {
                    vy=-Math.sqrt(Math.max(.01,reach*reach-vx*vx-vz*vz));
                    targets[8+i].y=local[i].y+vy;
                }
                double d2=vx*vx+vy*vy+vz*vz;
                double along=(upper*upper-lower*lower+d2)/(2*d2);
                double bend=Math.sqrt(Math.max(0,upper*upper-along*along*d2));
                double xy=Math.sqrt(vx*vx+vy*vy);
                double bendSide=naturalGait&&i<2?-1:1;
                if(plan.design!=null) {
                    double rx=local[8+i].x-local[i].x,ry=local[8+i].y-local[i].y;
                    bendSide=(-ry*(local[4+i].x-local[i].x)+rx*(local[4+i].y-local[i].y))<0?-1:1;
                }
                targets[4+i].x=local[i].x+along*vx-vy/xy*bend*bendSide;
                targets[4+i].y=local[i].y+along*vy+vx/xy*bend*bendSide;
                targets[4+i].z=local[i].z+along*vz;
            }
            for (Link l:links) {
                l.previousTarget=l.target;
                l.target=targets[l.a].distance(targets[l.b]);
                if(plan.design!=null) {
                    if(!l.muscle||!musclesEnabled)l.target=l.rest;
                    else l.target=Math.max(l.rest*(1-l.contraction),Math.min(l.rest*(1+l.extension),l.target));
                }
                l.activation=(l.rest-l.target)/Math.max(.01,l.rest)*3;
                if (l.muscle) {
                    double rate=(l.target-l.previousTarget)/DT;
                    // Effort proxy, in arbitrary units; not measured metabolic energy.
                    energy+=rate*rate*DT/3.0;
                }
            }
        }

        private void solve(Link l) {
            Node a=nodes[l.a],b=nodes[l.b];
            double dx=b.p.x-a.p.x,dy=b.p.y-a.p.y,dz=b.p.z-a.p.z;
            double length=Math.sqrt(dx*dx+dy*dy+dz*dz);
            if (length<1e-10) return;
            double stiffness=(l.a<4&&l.b<4)?.99:.68;
            if(plan.design!=null&&l.muscle)stiffness=.68*l.strength;
            double correction=(length-l.target)/length*stiffness/(a.inverseMass+b.inverseMass);
            a.p.x+=dx*correction*a.inverseMass;
            a.p.y+=dy*correction*a.inverseMass;
            a.p.z+=dz*correction*a.inverseMass;
            b.p.x-=dx*correction*b.inverseMass;
            b.p.y-=dy*correction*b.inverseMass;
            b.p.z-=dz*correction*b.inverseMass;
        }

        private void solveStop(JointStop stop) {
            Node a=nodes[stop.a],b=nodes[stop.b];
            double dx=b.p.x-a.p.x,dy=b.p.y-a.p.y,dz=b.p.z-a.p.z;
            double length=Math.sqrt(dx*dx+dy*dy+dz*dz);
            if(length<1e-10||length>=stop.low&&length<=stop.high)return;
            double target=Math.max(stop.low,Math.min(stop.high,length));
            double correction=(length-target)/length*.85/(a.inverseMass+b.inverseMass);
            a.p.x+=dx*correction*a.inverseMass;a.p.y+=dy*correction*a.inverseMass;a.p.z+=dz*correction*a.inverseMass;
            b.p.x-=dx*correction*b.inverseMass;b.p.y-=dy*correction*b.inverseMass;b.p.z-=dz*correction*b.inverseMass;
        }

        private void contact(Node n) {
            double height=terrain.height(n.p.x,n.p.z)+n.radius;
            if (n.p.y>=height) return;
            Vec normal=terrain.mode==0?null:terrain.normal(n.p.x,n.p.z);
            double nx=normal==null?0:normal.x;
            double ny=normal==null?1:normal.y;
            double nz=normal==null?0:normal.z;
            double penetration=(height-n.p.y)*ny;
            n.p.x+=nx*penetration; n.p.y+=ny*penetration; n.p.z+=nz*penetration;
            double dx=n.p.x-n.old.x,dy=n.p.y-n.old.y,dz=n.p.z-n.old.z;
            double normalMove=dx*nx+dy*ny+dz*nz;
            double tx=dx-nx*normalMove,ty=dy-ny*normalMove,tz=dz-nz*normalMove;
            double tangent=Math.sqrt(tx*tx+ty*ty+tz*tz);
            double friction=n.foot?(naturalGait?1.25:.95):.38;
            if (tangent>1e-12) {
                double ratio=Math.min(1,friction*penetration/tangent);
                n.p.x-=tx*ratio; n.p.y-=ty*ratio; n.p.z-=tz*ratio;
            }
        }

        public double score() {
            if (failed) return objective==ROUTE_OBJECTIVE?-100000:-50;
            double base=distance-.015*energy-.12*Math.abs(lateralDrift)-.55*fallenSeconds;
            if(!naturalGait) return base;
            double smooth=.65*footSlip+.6*tiltSquaredTime+.15*verticalMotion
                    +.015*angularMotion+1.5*unsupportedSeconds+2*fallenSeconds;
            if(objective==ROUTE_OBJECTIVE) {
                double progress=finishDistance>0?Math.min(finishDistance,goalProgress()):goalProgress();
                // Time and cumulative cross-track error penalize waiting and detours.
                // Progress keeps incomplete attempts learnable; only valid finishes earn the bonus.
                return Math.max(-99999,4*progress-.12*time-3*routeAbsoluteTime-6*routeSquaredTime
                    -2*routeMaxError-.015*energy-smooth+(arrived?100:0));
            }
            if(objective==1) return .6*distance-.015*energy-.25*Math.abs(lateralDrift)
                    -1.3*footSlip-2.4*tiltSquaredTime-.4*verticalMotion-.04*angularMotion
                    -3*unsupportedSeconds-5*fallenSeconds;
            if(objective==2) return base-smooth-.105*energy;
            return base-smooth;
        }
    }

    /** An immutable measured generation result, independent of the next population. */
    public static class Snapshot {
        public final int generation;
        public final Genome genome;
        public final double score,distance,tilt,fallen,cost,slip;
        public final double duration;
        public final String outcome;
        public final double finishDistance;
        public Snapshot(int generation,Creature c) {
            this(generation,c.genome,c.score(),c.goalDistance()>0?c.goalProgress():c.distance,c.tiltRmsDegrees(),c.fallenSeconds,c.energy,c.footSlip,c.time);
        }
        public Snapshot(int generation,Genome genome,double score,double distance,double tilt,double fallen,double cost,double slip) {
            this(generation,genome,score,distance,tilt,fallen,cost,slip,0);
        }
        public Snapshot(int generation,Genome genome,double score,double distance,double tilt,double fallen,double cost,double slip,double duration) {
            this(generation,genome,score,distance,tilt,fallen,cost,slip,duration,"",0);
        }
        public Snapshot(int generation,Creature c,String outcome,double goal,double duration) {
            this(generation,c.genome,c.score(),c.goalProgress(),c.tiltRmsDegrees(),c.fallenSeconds,c.energy,c.footSlip,duration,outcome,goal);
        }
        public Snapshot(int generation,Genome genome,double score,double distance,double tilt,double fallen,double cost,double slip,double duration,String outcome,double goal) {
            this.generation=generation;this.genome=genome.copy();this.score=score;this.distance=distance;
            this.tilt=tilt;this.fallen=fallen;this.cost=cost;this.slip=slip;this.duration=duration;
            this.outcome=outcome;this.finishDistance=goal;
        }
    }

    /** Uses simulation time, not frame count. Progress is measured from the best
     * previous position, so rocking in place does not keep an attempt alive. */
    public static class AttemptWatch {
        public double progressMark,lastProgress,downSince=-1;
        public String update(double time,double progress,boolean down,boolean failed) {
            if(failed)return "failed";
            if(time<=4){progressMark=progress;lastProgress=time;downSince=-1;return "";}
            if(progress>=progressMark+.03){progressMark=progress;lastProgress=time;}
            if(down){if(downSince<0)downSince=time;}else downSince=-1;
            if(downSince>=0&&time-downSince>=3)return "fallen";
            if(time>=12&&time-lastProgress>=8)return "stalled";
            return "";
        }
    }

    public static class RecentStats {
        public int count,successes;
        public double speed,fallen,costRate;
        public RecentStats(java.util.List<Snapshot> history) {
            for(int i=history.size()-1;i>=0&&count<10;i--){
                Snapshot s=history.get(i);
                if(s.finishDistance<=0||s.outcome.length()==0||s.duration<=0)continue;
                count++;if(s.outcome.equals("goal"))successes++;
                speed+=s.distance/s.duration;fallen+=s.fallen;costRate+=s.cost/s.duration;
            }
            if(count>0){speed/=count;fallen/=count;costRate/=count;}
        }
    }

    public static class Evolution {
        public static final double EPISODE_SECONDS=7.0;
        public static final double WALK_EPISODE_SECONDS=14.0;
        public Creature[] population;
        public int generation=1, completedGenerations;
        private int firstGeneration=1;
        public double elapsed;
        public Genome champion,baseline;
        public double bestScore,lastMean;
        public boolean championEvaluated;
        public ArrayList<Double> bestHistory=new ArrayList<Double>();
        public ArrayList<Double> meanHistory=new ArrayList<Double>();
        public BodyPlan plan;
        public Terrain terrain;
        public final boolean balanceEnabled;
        public final boolean naturalGait;
        public final boolean freeGait;
        public final int objective;
        public final double goalDistance;
        public boolean goalReached;
        public Creature goalWinner;
        public static final int STABLE_GOALS_REQUIRED=3;
        public static final double STABLE_TILT_DEGREES=8, MAX_TRAINING_GOAL=20;
        private int stableGoalCompletions;
        public final ArrayList<Snapshot> snapshots=new ArrayList<Snapshot>();
        public final ArrayList<Snapshot> recentAttempts=new ArrayList<Snapshot>();
        public String lastTermination="";
        private AttemptWatch[] watches;
        private final Random random;
        private int ticks;

        public Evolution(long seed,BodyPlan plan,Terrain terrain) {
            this(seed,plan,terrain,false);
        }
        public Evolution(long seed,BodyPlan plan,Terrain terrain,boolean balanceEnabled) {
            this(seed,plan,terrain,balanceEnabled,false);
        }
        public Evolution(long seed,BodyPlan plan,Terrain terrain,boolean balanceEnabled,boolean naturalGait) {
            this(seed,plan,terrain,balanceEnabled,naturalGait,false,0,null);
        }
        public Evolution(long seed,BodyPlan plan,Terrain terrain,boolean balanceEnabled,boolean naturalGait,boolean freeGait,int objective,Genome ancestor) {
            this(seed,plan,terrain,balanceEnabled,naturalGait,freeGait,objective,ancestor,0);
        }
        public Evolution(long seed,BodyPlan plan,Terrain terrain,boolean balanceEnabled,boolean naturalGait,boolean freeGait,int objective,Genome ancestor,double goalDistance) {
            validateGoal(goalDistance);this.goalDistance=goalDistance;
            this.freeGait=freeGait;this.objective=objective;
            this.balanceEnabled=balanceEnabled;
            this.naturalGait=naturalGait;
            plan.validate(); this.plan=plan.copy(); this.terrain=new Terrain(terrain.mode);
            random=new Random(seed); baseline=ancestor==null?Genome.starter():ancestor.copy(); champion=baseline.copy();
            population=new Creature[POPULATION];
            for (int i=0;i<POPULATION;i++) {
                Genome genome=i==0?baseline:ancestor!=null&&i<12?nearAncestor(ancestor):Genome.random(random);
                population[i]=new Creature(genome,this.plan,this.terrain,balanceEnabled,naturalGait,freeGait,objective).withGoal(goalDistance);
            }
            resetWatches();
        }

        private void resetWatches(){watches=new AttemptWatch[POPULATION];for(int i=0;i<POPULATION;i++)watches[i]=new AttemptWatch();}
        private void rememberAttempt(Snapshot s){
            lastTermination=s.outcome;
            if(s.finishDistance<=0)return;
            recentAttempts.add(s);if(recentAttempts.size()>10)recentAttempts.remove(0);
        }
        private String earlyTermination(){
            if(goalDistance<=0)return "";
            boolean allDone=true,allFailed=true,anyStalled=false,anyOffRoute=false;
            for(int i=0;i<POPULATION;i++){
                Creature c=population[i];Vec center=c.center();
                String reason=watches[i].update(elapsed,c.goalProgress(),center.y-terrain.height(center.x,center.z)<plan.height*.45,c.failed);
                if(objective==ROUTE_OBJECTIVE&&elapsed>=12&&!c.failed&&c.routeMaxError()>ROUTE_MAX_ERROR)reason="offroute";
                if(reason.length()==0)allDone=false;
                if(!reason.equals("failed"))allFailed=false;
                if(reason.equals("stalled"))anyStalled=true;
                if(reason.equals("offroute"))anyOffRoute=true;
            }
            return !allDone?"":allFailed?"failed":anyOffRoute?"offroute":anyStalled?"stalled":"fallen";
        }

        private Genome nearAncestor(Genome ancestor) {
            double[] genes=ancestor.genes.clone();
            for(int j=0;j<genes.length;j++) {
                double g=genes[j]+random.nextGaussian()*.07;
                genes[j]=j>=1&&j<=4?g-Math.floor(g):Math.max(0,Math.min(1,g));
            }
            return new Genome(genes);
        }

        public double episodeSeconds() {return trialSeconds(naturalGait,goalDistance);}

        public void step() {
            if(goalReached)return;
            for (Creature c:population) c.step();
            ticks++; elapsed=ticks*DT;
            for(Creature c:population)if(c.arrived&&(goalWinner==null||c.score()>goalWinner.score()))goalWinner=c;
            if(goalWinner!=null){
                goalReached=true;champion=goalWinner.genome.copy();bestScore=goalWinner.score();championEvaluated=true;
                stableGoalCompletions=isStableArrival(goalWinner)?Math.min(STABLE_GOALS_REQUIRED,stableGoalCompletions+1):0;
                double total=0;for(Creature c:population)total+=c.score();lastMean=total/POPULATION;
                Snapshot result=new Snapshot(generation,goalWinner,"goal",goalDistance,elapsed);
                snapshots.add(result);rememberAttempt(result);bestHistory.add(bestScore);meanHistory.add(lastMean);
                completedGenerations++;return;
            }
            String early=earlyTermination();
            if(early.length()>0)finishGeneration(early);
            else if (ticks>=Math.round(episodeSeconds()/DT)) advanceGeneration();
        }

        /** Keep one physical creature on screen for the whole attempt. Rank changes
         * must not splice unrelated poses together; show the winner only at arrival. */
        public Creature observedCreature() {
            return goalReached && goalWinner!=null ? goalWinner : population[0];
        }

        public Creature goalLeader() {
            if(goalWinner!=null)return goalWinner;
            Creature best=population[0];for(Creature c:population)if(!c.failed&&(best.failed||c.goalProgress()>best.goalProgress()))best=c;
            return best;
        }

        public static boolean isStableArrival(Creature c) {
            return c.arrived&&!c.failed&&c.fallenSeconds==0&&c.tiltRmsDegrees()<=STABLE_TILT_DEGREES;
        }
        public int stableGoalCompletions() {return stableGoalCompletions;}
        /** Only propose a new target after an actual stable completion. The caller
         * archives this target before starting a separate inherited experiment. */
        public double nextGoalDistance() {
            return goalReached&&stableGoalCompletions>=STABLE_GOALS_REQUIRED
                ? Math.min(MAX_TRAINING_GOAL,goalDistance+1) : goalDistance;
        }

        /** Preserve the training lineage while keeping each distance's scores separate. */
        public Evolution nextGoalStage(long seed) {
            double next=nextGoalDistance();
            if(next<=goalDistance)return null;
            Evolution stage=new Evolution(seed,plan,terrain,balanceEnabled,naturalGait,freeGait,objective,goalWinner.genome,next);
            stage.firstGeneration=generation+1;
            stage.generation=stage.firstGeneration;
            stage.recentAttempts.addAll(recentAttempts);
            stage.lastTermination=lastTermination;
            return stage;
        }

        /** Begin another attempt from the successful controller, retaining history. */
        public boolean continueAfterGoal() {
            if(!goalReached)return false;
            Genome winner=goalWinner.genome.copy();
            for(int i=0;i<POPULATION;i++){
                Genome g=i==0?winner:i>=POPULATION-2?Genome.random(random):nearAncestor(winner);
                population[i]=new Creature(g,plan,terrain,balanceEnabled,naturalGait,freeGait,objective).withGoal(goalDistance);
            }
            generation=firstGeneration+completedGenerations;elapsed=0;ticks=0;goalReached=false;goalWinner=null;
            resetWatches();
            return true;
        }

        public Creature leader() {
            Creature best=population[0];
            for (Creature c:population) if (c.score()>best.score()) best=c;
            return best;
        }

        public void advanceGeneration() {
            if(goalReached)return;
            // An incomplete episode must never be recorded as a completed evaluation.
            if (ticks<Math.round(episodeSeconds()/DT)) return;
            finishGeneration(goalDistance>0?"timeout":"");
        }
        private void finishGeneration(String reason) {
            stableGoalCompletions=0; // A timeout breaks consecutive successful attempts.
            Creature[] ranked=population.clone();
            Arrays.sort(ranked,new Comparator<Creature>() {
                public int compare(Creature a,Creature b) { return Double.compare(b.score(),a.score()); }
            });
            double total=0;
            for (Creature c:ranked) total+=c.score();
            lastMean=total/POPULATION;
            if (!championEvaluated || ranked[0].score()>bestScore) {
                bestScore=ranked[0].score(); champion=ranked[0].genome.copy(); championEvaluated=true;
            }
            Snapshot result=goalDistance>0?new Snapshot(generation,ranked[0],reason,goalDistance,elapsed):new Snapshot(generation,ranked[0]);
            snapshots.add(result);rememberAttempt(result);
            bestHistory.add(bestScore); meanHistory.add(lastMean);
            completedGenerations++; generation++; elapsed=0; ticks=0;
            Genome[] next=new Genome[POPULATION];
            for (int i=0;i<3;i++) next[i]=ranked[i].genome.copy();
            for (int i=3;i<POPULATION;i++) {
                if (i>=POPULATION-2) { next[i]=Genome.random(random); continue; }
                Genome a=ranked[tournament(8)].genome, b=ranked[tournament(8)].genome;
                double[] genes=new double[GENE_COUNT];
                for (int j=0;j<GENE_COUNT;j++) {
                    double g=random.nextBoolean()?a.genes[j]:b.genes[j];
                    if (random.nextDouble()<.38) g+=random.nextGaussian()*.12;
                    if (j>=1 && j<=4) g=g-Math.floor(g);
                    else g=Math.max(0,Math.min(1,g));
                    genes[j]=g;
                }
                next[i]=new Genome(genes);
            }
            for (int i=0;i<POPULATION;i++) population[i]=new Creature(next[i],plan,terrain,balanceEnabled,naturalGait,freeGait,objective).withGoal(goalDistance);
            resetWatches();
        }

        private int tournament(int n) {
            return Math.min(random.nextInt(n),random.nextInt(n));
        }
    }

    public static void validateGoal(double metres){
        if(!Double.isFinite(metres)||(metres!=0&&(metres<1||metres>20)))throw new IllegalArgumentException("Goal must be 1–20 metres, or zero for a timed comparison");
    }
    public static double trialSeconds(boolean natural,double goal){return goal>0?Math.max(14,goal*8+4):natural?14:7;}
}
