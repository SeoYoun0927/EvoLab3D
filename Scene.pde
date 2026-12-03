// A native Processing P3D viewport. The simulation uses metres and y points up.
// This renderer converts to Processing's downward y axis without changing physics.
class EvoScene {
  PGraphics canvas;
  PFont sceneFont;
  float yaw = DEFAULT_VIEW_YAW, pitch = DEFAULT_VIEW_PITCH, zoom = 1;
  boolean follow = true;
  final float unit = 110;
  float comparisonLane = 3.05f;
  ComparisonLayout comparisonLayout;
  EvoCore.Creature layoutMain,layoutReference;
  double layoutDuration;
  float focusSpread=0;
  int lastViewTime=-1;
  float focusX = 0, focusZ = 0, focusY = 0.68f;
  boolean focused = false;
  float axisXX, axisXY, axisYX, axisYY, axisZX, axisZY;
  int viewportFrames = 0;
  final int groundColor = #151F2C;
  final int boneColor = #DCE5E7;
  final int jointColor = #52D9CA;
  final int comparisonColor = #809CD0;

  EvoScene(int w, int h) {
    canvas = createGraphics(w, h, P3D);
    canvas.smooth(4);
    sceneFont = createFont("Arial", 11, true);
  }

  void resetCamera() {
    yaw = DEFAULT_VIEW_YAW;
    pitch = DEFAULT_VIEW_PITCH;
    zoom = 1;
    follow = true;
    focused = false;
  }

  void orbit(float dx, float dy) {
    yaw -= dx * 0.008f;
    pitch = constrain(pitch + dy * 0.006f, 0.12f, 1.35f);
  }

  void zoomBy(float steps) {
    zoom = constrain(zoom * exp(-steps * 0.09f), 0.55f, 2.5f);
  }

  void draw(EvoCore.Creature main, EvoCore.Creature comparison,
            EvoCore.Terrain terrain, boolean showMuscles,
            boolean showGhost, boolean showContacts) {
    draw(main,comparison,terrain,showMuscles,showGhost,showContacts,0);
  }

  void prepareComparison(EvoCore.Creature main,EvoCore.Creature comparison,double seconds){
    if(layoutMain==main&&layoutReference==comparison&&layoutDuration==seconds)return;
    if(comparisonLayout==null||!comparisonLayout.matches(main,comparison,seconds)){
      comparisonLayout=new ComparisonLayout(main,comparison,seconds);
      focused=false;
    }
    layoutMain=main;layoutReference=comparison;layoutDuration=seconds;
    comparisonLane=comparisonLayout.offset;
  }

  void draw(EvoCore.Creature main, EvoCore.Creature comparison,
            EvoCore.Terrain terrain, boolean showMuscles,
            boolean showGhost, boolean showContacts,double replayDuration) {
    viewportFrames++;
    boolean compare = showGhost && comparison != null;
    if(compare)prepareComparison(main,comparison,replayDuration);
    int viewTime=millis();
    float cameraDt=lastViewTime<0?1.0f/60:constrain((viewTime-lastViewTime)/1000.0f,0,.1f);
    lastViewTime=viewTime;
    canvas.beginDraw();
    canvas.background(#101925);
    canvas.perspective(PI / 3.5f, (float)canvas.width / canvas.height, 2, 14000);

    // Both worlds keep one fixed placement for the whole replay, including loops.
    float requestedX = 0, requestedZ = 0;
    float requestedY = 0.68f;
    float spread = 0;
    if (main != null) {
      EvoCore.Vec center = main.center();
      requestedX = (float)center.x;
      requestedZ = (float)center.z;
      requestedY = max(0.55f, (float)center.y * 0.80f);
      if (compare) {
        EvoCore.Vec other = comparison.center();
        requestedX = ((float)center.x + (float)other.x) * 0.5f;
        requestedZ = ((float)center.z + (float)other.z + comparisonLane) * 0.5f;
        requestedY = max(requestedY, (float)other.y * 0.8f);
        float separation = abs((float)other.z + comparisonLane - (float)center.z);
        spread = min(10, abs((float)(center.x - other.x))) * 0.35f
          + max(1.0f, separation * 0.30f);
      }
    }
    if (!focused) {
      focusX = requestedX;
      focusZ = requestedZ;
      focusY = requestedY;
      focusSpread = spread;
      focused = true;
    } else if (follow) {
      // CH7: tween only the viewing camera, never the simulated body's position.
      float moveBlend=1-exp(-6.32f*cameraDt),heightBlend=1-exp(-5.0f*cameraDt);
      focusX = lerp(focusX, requestedX, moveBlend);
      focusZ = lerp(focusZ, requestedZ, moveBlend);
      focusY = lerp(focusY, requestedY, heightBlend);
      focusSpread = lerp(focusSpread, spread, moveBlend);
    }

    float distance = (6.1f + focusSpread) * unit / zoom;
    float targetX = focusX * unit;
    float targetY = -focusY * unit;
    float targetZ = focusZ * unit;
    canvas.camera(targetX + cos(yaw) * cos(pitch) * distance,
                  targetY - sin(pitch) * distance,
                  targetZ + sin(yaw) * cos(pitch) * distance,
                  targetX, targetY, targetZ, 0, 1, 0);
    canvas.ambientLight(110, 127, 145);
    canvas.directionalLight(175, 192, 202, -0.5f, 0.8f, -0.4f);
    canvas.directionalLight(60, 100, 112, 0.65f, -0.1f, 0.65f);
    canvas.lightFalloff(1, 0, 0);
    canvas.sphereDetail(12);

    if (compare) {
      drawGround(terrain, focusX, comparisonLayout.mainMin, comparisonLayout.mainMax);
      drawTrack(terrain, comparisonLayout.mainMin, comparisonLayout.mainMax, false);
      canvas.pushMatrix();
      canvas.translate(0, 0, comparisonLane * unit);
      drawGround(terrain, focusX, comparisonLayout.referenceMin, comparisonLayout.referenceMax);
      drawTrack(terrain, comparisonLayout.referenceMin, comparisonLayout.referenceMax, true);
      drawFinish(comparison,terrain);
      drawShadow(comparison, terrain, 0, 0.5f);
      drawCreature(comparison, terrain, 0, true,
                   showMuscles, showContacts);
      canvas.popMatrix();
    } else {
      float groundCenter = floor(focusZ / 2) * 2;
      drawGround(terrain, focusX, groundCenter - 10, groundCenter + 10);
      drawTrack(terrain, -1.55f, 1.55f, false);
    }
    if (main != null) {
      drawFinish(main,terrain);
      drawShadow(main, terrain, 0, 1);
      drawCreature(main, terrain, 0, false, showMuscles, showContacts);
    }
    captureAxes(targetX, targetY, targetZ);
    drawOverlay(compare);
    canvas.endDraw();
  }

  float floorAt(EvoCore.Terrain terrain, float x, float z) {
    return terrain == null ? 0 : (float)terrain.height(x, z);
  }

  void drawFinish(EvoCore.Creature creature,EvoCore.Terrain terrain){
    if(creature==null||creature.goalDistance()<=0)return;
    float x=(float)creature.goalX(),z=(float)creature.goalZ();
    canvas.pushStyle();
    canvas.noLights();canvas.noFill();
    canvas.stroke(creature.arrived?#B8F5DF:#83E8C0);canvas.strokeWeight(3);
    // A single terrain-following line marks the same 3.1m-wide finish gate.
    floorLine(terrain,x,z-1.55f,x,z+1.55f);
    canvas.pushMatrix();
    canvas.translate(x*unit,-(floorAt(terrain,x,z+1.85f)+.025f)*unit,(z+1.85f)*unit);
    canvas.rotateX(HALF_PI);canvas.noStroke();canvas.fill(#83E8C0);
    canvas.textFont(sceneFont);canvas.textSize(14);canvas.textAlign(CENTER,CENTER);
    canvas.text(nf((float)creature.goalDistance(),1,0)+"m",0,0);
    canvas.popMatrix();canvas.popStyle();restoreLights();
  }

  void groundVertex(EvoCore.Terrain terrain, float x, float z, float lift) {
    canvas.vertex(x * unit, -(floorAt(terrain, x, z) + lift) * unit, z * unit);
  }

  void drawGround(EvoCore.Terrain terrain, float centerX, float minZ, float maxZ) {
    // CH4: nested loops traverse the two-dimensional ground mesh.
    // Quarter-metre tessellation keeps the terrain mesh faithful on ramps.
    float originX = floor(centerX / 2) * 2 - 12;
    float originZ = minZ;
    canvas.noStroke();
    canvas.fill(groundColor);
    canvas.ambient(groundColor);
    canvas.specular(0);
    for (float x = originX; x < originX + 24; x += 0.5f) {
      canvas.beginShape(QUAD_STRIP);
      for (float z = originZ; z <= maxZ + 0.01f; z += 0.5f) {
        canvas.normal(0, -1, 0);
        canvas.fill(groundMaterialColor(x,z));
        groundVertex(terrain, x, z, 0);
        canvas.fill(groundMaterialColor(x+.5f,z));
        groundVertex(terrain, x + 0.5f, z, 0);
      }
      canvas.endShape();
    }
    canvas.noLights();
    canvas.noFill();
    canvas.strokeWeight(1);
    for (float x = originX; x <= originX + 24; x += 0.5f) {
      boolean major = abs(x - round(x)) < 0.01f;
      canvas.stroke(major ? #2B3E50 : #1D2C3B);
      canvas.beginShape();
      for (float z = originZ; z <= maxZ + 0.01f; z += 0.5f)
        groundVertex(terrain, x, z, 0.006f);
      canvas.endShape();
    }
    for (float z = originZ; z <= maxZ + 0.01f; z += 0.5f) {
      boolean major = abs(z - round(z)) < 0.01f;
      canvas.stroke(major ? #2B3E50 : #1D2C3B);
      canvas.beginShape();
      for (float x = originX; x <= originX + 24.01f; x += 0.5f)
        groundVertex(terrain, x, z, 0.006f);
      canvas.endShape();
    }
    // Sparse metre markers indicate genuine world travel, not a scrolling backdrop.
    canvas.textFont(sceneFont);
    canvas.textAlign(CENTER, CENTER);
    float markerZ = maxZ - minZ < 10 ? minZ + 0.16f : -2.2f;
    for (int x = (int)originX; x <= originX + 24; x += 2) {
      canvas.pushMatrix();
      canvas.translate(x * unit, -(floorAt(terrain, x, markerZ) + 0.015f) * unit,
                       markerZ * unit);
      canvas.rotateX(HALF_PI);
      canvas.fill(#547085);
      canvas.textSize(12);
      canvas.text(x + "m", 0, 0);
      canvas.popMatrix();
    }
    restoreLights();
  }

  void drawTrack(EvoCore.Terrain terrain, float minZ, float maxZ, boolean reference) {
    canvas.noLights();
    canvas.strokeWeight(1.5f);
    canvas.stroke(reference ? #526E98 : #3E837E);
    canvas.beginShape();
    for (float z = minZ; z <= maxZ; z += 0.1f)
      groundVertex(terrain, 0, z, 0.015f);
    canvas.endShape();
    // A restrained floor arrow communicates the +x evaluation direction.
    canvas.stroke(#518F90);
    canvas.strokeWeight(2);
    float arrowZ = minZ + 0.3f;
    floorLine(terrain, -0.6f, arrowZ, 0.6f, arrowZ);
    floorLine(terrain, 0.6f, arrowZ, 0.38f, arrowZ - 0.14f);
    floorLine(terrain, 0.6f, arrowZ, 0.38f, arrowZ + 0.14f);
    restoreLights();
  }

  void floorLine(EvoCore.Terrain terrain, float x1, float z1, float x2, float z2) {
    canvas.beginShape();
    for (int i = 0; i <= 8; i++)
      groundVertex(terrain, lerp(x1, x2, i / 8.0f), lerp(z1, z2, i / 8.0f), 0.018f);
    canvas.endShape();
  }

  void restoreLights() {
    canvas.ambientLight(110, 127, 145);
    canvas.directionalLight(175, 192, 202, -0.5f, 0.8f, -0.4f);
    canvas.directionalLight(60, 100, 112, 0.65f, -0.1f, 0.65f);
  }

  void drawShadow(EvoCore.Creature creature, EvoCore.Terrain terrain,
                  float laneOffset, float intensity) {
    canvas.noLights();
    canvas.noStroke();
    // Projected translucent discs are an intentionally lightweight contact shadow.
    for (EvoCore.Node node : creature.nodes) {
      float x = (float)node.p.x, z = (float)node.p.z + laneOffset;
      float altitude = max(0, (float)node.p.y - floorAt(terrain, x, z));
      float radius = node.foot ? 0.15f : 0.32f;
      float opacity = (node.foot ? 46 : 18) * intensity / (1 + altitude);
      for (int layer = 2; layer >= 0; layer--) {
        canvas.fill(0, opacity / 3);
        disc(terrain, x, z, radius * (1 + layer * 0.36f), 0.01f, false);
      }
    }
    restoreLights();
  }

  void disc(EvoCore.Terrain terrain, float x, float z, float radius,
            float lift, boolean ring) {
    if (ring) {
      canvas.noFill();
      canvas.beginShape();
    } else {
      canvas.beginShape(TRIANGLE_FAN);
      groundVertex(terrain, x, z, lift);
    }
    for (int i = 0; i <= 24; i++) {
      float a = TWO_PI * i / 24.0f;
      groundVertex(terrain, x + cos(a) * radius, z + sin(a) * radius, lift);
    }
    canvas.endShape();
  }

  void drawCreature(EvoCore.Creature creature, EvoCore.Terrain terrain,
                    float laneOffset, boolean baseline, boolean showMuscles,
                    boolean showContacts) {
    canvas.noStroke();
    canvas.shininess(20);
    canvas.specular(105, 125, 132);
    for (EvoCore.Link link : creature.links) {
      if (!link.visible || link.muscle) continue;
      EvoCore.Vec a = creature.nodes[link.a].p;
      EvoCore.Vec b = creature.nodes[link.b].p;
      int tint = baseline ? #7087AE : boneColor;
      float radius = baseline ? 0.030f : 0.037f;
      rod((float)a.x, (float)a.y, (float)a.z + laneOffset,
          (float)b.x, (float)b.y, (float)b.z + laneOffset, radius, tint);
    }

    if (showMuscles) {
      // Diagnostic colors must match the legend under every camera/light angle.
      // Keep depth testing, so muscles behind the body remain correctly occluded.
      canvas.noLights();
      for (EvoCore.Link link : creature.links) {
        if (!link.visible || !link.muscle) continue;
        EvoCore.Vec a=creature.nodes[link.a].p, b=creature.nodes[link.b].p;
        int tint=muscleActivationColor((float)link.activation);
        float radius=baseline?0.030f:0.037f;
        rod((float)a.x,(float)a.y,(float)a.z+laneOffset,
            (float)b.x,(float)b.y,(float)b.z+laneOffset,radius,tint);
      }
      restoreLights();
    }

    for (int i = 0; i < creature.nodes.length; i++) {
      EvoCore.Node node = creature.nodes[i];
      float x = (float)node.p.x;
      float y = (float)node.p.y;
      float z = (float)node.p.z + laneOffset;
      canvas.pushMatrix();
      canvas.translate(x * unit, -y * unit, z * unit);
      canvas.fill(baseline ? comparisonColor : node.foot ? #70DACC : jointColor);
      canvas.ambient(baseline ? comparisonColor : jointColor);
      canvas.sphere((float)node.radius * unit);
      canvas.popMatrix();
      if (showContacts && node.foot) {
        float contactHeight = floorAt(terrain, x, z);
        if (y - contactHeight < 0.13f) {
          canvas.noLights();
          canvas.stroke(baseline ? #657FA9 : #4CBDAE, 180);
          canvas.strokeWeight(1.4f);
          disc(terrain, x, z, 0.135f, 0.022f, true);
          canvas.noStroke();
          restoreLights();
        }
      }
    }
    canvas.specular(0);
  }

  void rod(float ax, float ay, float az, float bx, float by, float bz,
           float radius, int tint) {
    // A low-poly cylinder along an arbitrary 3D vector; no external mesh assets.
    float dx = (bx - ax) * unit;
    float dy = -(by - ay) * unit;
    float dz = (bz - az) * unit;
    float length = sqrt(dx * dx + dy * dy + dz * dz);
    if (length < 0.0001f || Float.isNaN(length) || Float.isInfinite(length)) return;
    float r = radius * unit;
    canvas.pushMatrix();
    canvas.translate(ax * unit, -ay * unit, az * unit);
    float axisLength = sqrt(dx * dx + dz * dz);
    if (axisLength > 0.0001f)
      canvas.rotate(acos(constrain(dy / length, -1, 1)), dz / axisLength, 0, -dx / axisLength);
    else if (dy < 0) canvas.rotateX(PI);
    canvas.fill(tint);
    canvas.ambient(tint);
    canvas.noStroke();
    final int sides = 10;
    canvas.beginShape(QUAD_STRIP);
    for (int i = 0; i <= sides; i++) {
      float a = TWO_PI * i / sides;
      float x = cos(a), z = sin(a);
      canvas.normal(x, 0, z);
      canvas.vertex(x * r, 0, z * r);
      canvas.vertex(x * r, length, z * r);
    }
    canvas.endShape();
    canvas.beginShape(TRIANGLE_FAN);
    canvas.normal(0, -1, 0);
    canvas.vertex(0, 0, 0);
    for (int i = sides; i >= 0; i--) {
      float a = TWO_PI * i / sides;
      canvas.vertex(cos(a) * r, 0, sin(a) * r);
    }
    canvas.endShape();
    canvas.beginShape(TRIANGLE_FAN);
    canvas.normal(0, 1, 0);
    canvas.vertex(0, length, 0);
    for (int i = 0; i <= sides; i++) {
      float a = TWO_PI * i / sides;
      canvas.vertex(cos(a) * r, length, sin(a) * r);
    }
    canvas.endShape();
    canvas.popMatrix();
  }

  void captureAxes(float x, float y, float z) {
    float sx = canvas.screenX(x, y, z), sy = canvas.screenY(x, y, z);
    axisXX = canvas.screenX(x + unit, y, z) - sx;
    axisXY = canvas.screenY(x + unit, y, z) - sy;
    axisYX = canvas.screenX(x, y - unit, z) - sx;
    axisYY = canvas.screenY(x, y - unit, z) - sy;
    axisZX = canvas.screenX(x, y, z + unit) - sx;
    axisZY = canvas.screenY(x, y, z + unit) - sy;
  }

  void drawOverlay(boolean compare) {
    canvas.noLights();
    canvas.hint(DISABLE_DEPTH_TEST);
    canvas.camera();
    canvas.ortho();
    canvas.textFont(sceneFont);
    canvas.textSize(10);
    canvas.textAlign(CENTER, CENTER);
    float ox = canvas.width - 45, oy = canvas.height - 65;
    canvas.noStroke();
    canvas.fill(#101925, 195);
    canvas.ellipse(ox, oy, 68, 68);
    axisLine(ox, oy, axisXX, axisXY, #E5A091, "X");
    axisLine(ox, oy, axisYX, axisYY, #6ADAC6, "Y");
    axisLine(ox, oy, axisZX, axisZY, #91B0DE, "Z");
    canvas.hint(ENABLE_DEPTH_TEST);
  }

  void axisLine(float ox, float oy, float dx, float dy, int tint, String label) {
    float magnitude = max(0.01f, sqrt(dx * dx + dy * dy));
    float scale = 23 / magnitude;
    canvas.stroke(tint);
    canvas.strokeWeight(1.6f);
    canvas.line(ox, oy, ox + dx * scale, oy + dy * scale);
    canvas.fill(tint);
    canvas.text(label, ox + dx * scale * 1.28f, oy + dy * scale * 1.28f);
  }
}
