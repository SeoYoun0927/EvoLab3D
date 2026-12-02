// CH3 / CH9: a returning function maps a measured muscle command to an HSB color.
// Positive activation means target shortening (contraction), not measured force.
int muscleActivationColor(float activation){
  float amount=constrain(activation,-1,1);
  pushStyle();colorMode(HSB,360,100,100,255);
  int result=color(map(amount,-1,1,210,20),70,95);
  popStyle();return result;
}

// CH6: world-space noise changes material color only. All physics and saved
// terrain heights still come from EvoCore.Terrain. Both comparison lanes use
// the same local world coordinates, so their ground patterns match.
int groundMaterialColor(float x,float z){
  float grain=noise(1000+x*.45f,1000+z*.45f);
  return lerpColor(#172631,#20333F,constrain(grain,0,1));
}

// CH2 / CH7 / CH8: draw one command cycle using arc, sin/cos and a local origin.
void drawGaitCycle(float x,float y,float radius,float cycle,boolean stance,String name){
  pushStyle();pushMatrix();translate(x,y);
  noFill();stroke(LINE);strokeWeight(3);ellipse(0,0,radius*2,radius*2);
  int ink=stance?TEAL:CORAL;float angle=constrain(cycle,0,1)*TWO_PI;
  stroke(ink);if(angle>.001)arc(0,0,radius*2,radius*2,-HALF_PI,-HALF_PI+angle);
  noStroke();fill(ink);circle(cos(angle-HALF_PI)*radius,sin(angle-HALF_PI)*radius,4);
  textFont(uiFont);textSize(9);textAlign(CENTER,TOP);fill(MUTED);text(name,0,radius+6);
  popMatrix();popStyle();
}

// CH10: wrapping and line spacing belong to the text block, not to manual
// coordinates for every line. Restore style so other labels retain alignment.
void paragraph(String value,float x,float y,float w,float h,float fontSize,float leading,int ink){
  pushStyle();textFont(uiFont);textSize(fontSize);textLeading(leading);
  textAlign(LEFT,TOP);fill(ink);noStroke();text(value,x,y,w,h);popStyle();
}

// CH4 / CH5 / CH13: rasterize the measured foot-by-time table into pixels[].
// This is generated image processing; it does not load an external photograph.
// Rebuild only when samples, duration, or tint change; cursor dragging reuses it.
class ContactRaster {
  BodyAnalysis.Trace source;
  PImage picture;
  int count=-1,ink;
  double duration=-1;
  PImage imageFor(BodyAnalysis.Trace trace,double seconds,int contactColor){
    if(source==trace&&count==trace.frames.size()&&duration==seconds&&ink==contactColor)return picture;
    source=trace;count=trace.frames.size();duration=seconds;ink=contactColor;
    if(picture==null)picture=createImage(504,66,ARGB);
    picture.loadPixels();
    for(int y=0;y<picture.height;y++)for(int x=0;x<picture.width;x++)
      picture.pixels[x+y*picture.width]=y%18<12?BG:0x00000000;
    for(int i=0;i<trace.frames.size()-1;i++){
      BodyAnalysis.Frame frame=trace.frames.get(i),next=trace.frames.get(i+1);
      int from=constrain(floor((float)(frame.time/seconds)*picture.width),0,picture.width);
      int to=constrain(ceil((float)(next.time/seconds)*picture.width),0,picture.width);
      for(int foot=0;foot<4;foot++){
        if((frame.contacts&(1<<foot))==0)continue;
        int shade=(frame.sliding&(1<<foot))!=0?CORAL:contactColor;
        for(int y=foot*18;y<foot*18+12;y++)for(int x=from;x<to;x++){
          int pixel=x+y*picture.width;
          // When samples share a pixel, retain any measured slip event.
          if(picture.pixels[pixel]!=CORAL)picture.pixels[pixel]=shade;
        }
      }
    }
    picture.updatePixels();return picture;
  }
}
ContactRaster bodyContactRasterA=new ContactRaster(),bodyContactRasterB=new ContactRaster();
