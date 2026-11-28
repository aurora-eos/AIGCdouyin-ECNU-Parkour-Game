const fs = require('node:fs');
const path = require('node:path');
const { readJson, catalog, modelUri } = require('./campus-art-assets.cjs');
const layout = require('./campus-layout.cjs');

const [workspace,sceneFile] = process.argv.slice(2);
const assets = catalog(workspace);
const scene = readJson(sceneFile);
const plan = readJson(path.join(__dirname,'layout-receipt.json'));
const targets = [];
function add(name, point, diameter) {
  targets.push({ name, point, radius: diameter*.499, intersections: [] });
}
for (const [i,pad] of layout.entry.platforms.entries()) {
  add('first/' + (i+1), pad.p, plan.one.ascent.discDiameter);
}
add('first/bounce',layout.entry.bounce,4);
for (const step of plan.two.steps.filter(s=>s.stations)) {
  step.stations.forEach((p,i)=>add(step.id+'/'+(i+1),p,step.diameter));
  for (const lift of step.ferries) {
    add(lift.id+'/from',lift.from,step.diameter);
    add(lift.id+'/to',lift.to,step.diameter);
  }
}

function verticesInWorld(row, position) {
  const { pos, rot:q, scale } = row.basic;
  const [x,y,z] = position;
  const vx=-x*scale.x,vy=y*scale.y,vz=z*scale.z;
  const a=2*(q.y*vz-q.z*vy), b=2*(q.z*vx-q.x*vz), c=2*(q.x*vy-q.y*vx);
  return [vx+q.w*a+q.y*c-q.z*b+pos.x,vy+q.w*b+q.z*a-q.x*c+pos.y,vz+q.w*c+q.x*b-q.y*a+pos.z];
}
function data(binary, gltf, start, id) {
  const a=gltf.accessors[id], view=gltf.bufferViews[a.bufferView], size=a.type==='VEC3'?3:1;
  const bytes={5121:1,5123:2,5125:4,5126:4}[a.componentType];
  const read={5121:'readUInt8',5123:'readUInt16LE',5125:'readUInt32LE',5126:'readFloatLE'}[a.componentType];
  return Array.from({length:a.count},(_,i)=>{
    const at=start+(view.byteOffset||0)+(a.byteOffset||0)+i*(view.byteStride||bytes*size);
    if (size===1) return binary[read](at);
    return [binary[read](at),binary[read](at+bytes),binary[read](at+bytes*2)];
  });
}
function overlap(a,b,c,x,z) {
  const det=(b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2]);
  if(Math.abs(det)<1e-8) return null;
  const u=((b[2]-c[2])*(x-c[0])+(c[0]-b[0])*(z-c[2]))/det;
  const v=((c[2]-a[2])*(x-c[0])+(a[0]-c[0])*(z-c[2]))/det;
  return u>=0 && v>=0 && u+v<=1 ? u*a[1]+v*b[1]+(1-u-v)*c[1] : null;
}

const receipts=readJson(path.join(__dirname,'candidate','scene-layout.json')).placedModels;
const cached=new Map();
for (const model of receipts) {
  const candidates=targets.filter(t=>t.point.x+t.radius>model.bounds.xMin && t.point.x-t.radius<model.bounds.xMax &&
    t.point.z+t.radius>model.bounds.zMin && t.point.z-t.radius<model.bounds.zMax && t.point.y-.22<model.bounds.yMax);
  if (!candidates.length) continue;
  const row = scene.nodeTransformDatas.find(n=>n.basic.nodeName===model.node);
  const file = assets.get(modelUri(row)).file;
  let cachedFile=cached.get(file);
  if (!cachedFile) {
    const binary=fs.readFileSync(file);
    const length=binary.readUInt32LE(12);
    const gltf=JSON.parse(binary.subarray(20,20+length));
    cachedFile={binary,gltf,start:28+length};
    cached.set(file,cachedFile);
  }
  const { binary,gltf,start }=cachedFile;
  const node=gltf.nodes.find(n=>n.name===row.resource.glbSliceData.debugSlicePath);
  const samples=candidates.map(t=>{
    const points=[];
    for(let dx=-t.radius;dx<=t.radius;dx+=.27)for(let dz=-t.radius;dz<=t.radius;dz+=.27) {
      if (dx*dx+dz*dz<=t.radius*t.radius) points.push([t.point.x+dx,t.point.z+dz]);
    }
    return {t,points,count:0,high:-Infinity};
  });
  function testNode(n) {
    for(const part of gltf.meshes[n.mesh]?.primitives??[]) {
      const xyz=data(binary,gltf,start,part.attributes.POSITION).map(p=>verticesInWorld(row,p));
      const indices=data(binary,gltf,start,part.indices);
      for(let i=0;i<indices.length;i+=3) {
        const a=xyz[indices[i]],b=xyz[indices[i+1]],c=xyz[indices[i+2]];
        const yMax=Math.max(a[1],b[1],c[1]),yMin=Math.min(a[1],b[1],c[1]);
        for(const sample of samples) {
          if(yMax<sample.t.point.y-.21 || yMin>sample.t.point.y+1.70) continue;
          for(const [x,z] of sample.points) {
            const y=overlap(a,b,c,x,z);
            if(y!==null && y>=sample.t.point.y-.21 && y<=sample.t.point.y+1.70) {
              sample.count++;
              sample.high=Math.max(sample.high,y);
            }
          }
        }
      }
    }
    for(const child of n.children??[]) testNode(gltf.nodes[child]);
  }
  testNode(node);
  for(const s of samples) if(s.count) {
    s.t.intersections.push({model:model.node,points:s.count,roof:+s.high.toFixed(4)});
  }
}
const hits=targets.filter(t=>t.intersections.length);
console.log(JSON.stringify({pads:targets.length,hits},null,2));
if (hits.length) process.exitCode=1;
