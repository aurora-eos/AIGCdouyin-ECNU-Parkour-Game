const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { readJson, catalog, modelUri, sourceBounds, worldBounds } = require('./campus-art-assets.cjs');
const { origin, entry, flight, bankAt } = require('./campus-layout.cjs');

const [workspace, savedScene, output, mode] = process.argv.slice(2);
if (!workspace || !savedScene || !output) throw new Error('Pass the authoring workspace, current scene JSON and draft JSON');
const old = readJson(path.join(__dirname, 'candidate', 'home-before.json'));
const draft = readJson(savedScene);
const assets = catalog(workspace);
const modelCache = new Map();
const sceneRoot = -216959373;
const main = draft.nodeTransformDatas.find(n => n.id === sceneRoot);
assert.equal(main?.basic.nodeName, '丽娃星图 · 中北校区');
assert.equal(draft.nodeTransformDatas.filter(n => n.basic.tag === 'BornPoint').length, 1);
const original = new Map(old.nodeTransformDatas.map(n => [n.id, n]));
const descendants = new Map();
for (const n of old.nodeTransformDatas) {
  const siblings = descendants.get(n.basic.parentId) ?? [];
  siblings.push(n);
  descendants.set(n.basic.parentId, siblings);
}
const artName = '岛内校园 · 原场景恢复';
const installedArt = draft.nodeTransformDatas.find(n => n.basic.nodeName === artName && n.basic.parentId === sceneRoot);
if (installedArt) {
  assert.equal(mode,'--refresh','Refreshing the generated art needs an explicit target');
  const previousArtIds = new Set([installedArt.id]);
  let before;
  do {
    before = previousArtIds.size;
    for (const n of draft.nodeTransformDatas) if (previousArtIds.has(n.basic.parentId)) previousArtIds.add(n.id);
  } while (previousArtIds.size > before);
  draft.nodeTransformDatas = draft.nodeTransformDatas.filter(n=>!previousArtIds.has(n.id));
}
const occupied = new Set(draft.nodeTransformDatas.map(n => n.id));
let nextId = -2010432100;
function id() {
  while (occupied.has(nextId)) nextId++;
  occupied.add(nextId);
  return nextId++;
}
function group(name, parentId) {
  const node = {
    id: id(),
    basic: {...main.basic, nodeName: name, parentId, pos: {...origin}},
    editor: {...main.editor, isExpand: false},
    physics: { physicsColliderData: null, triggerData: [] }
  };
  draft.nodeTransformDatas.push(node);
  return node.id;
}
const art = group(artName, sceneRoot);
const lawn = group('校门与大草坪', art);
const buildings = group('群贤堂、思群堂与校园建筑群', art);
const river = group('丽娃河与丽虹桥 · 原有水岸资产', art);
const field = group('共青场与食堂前庭', art);
const templates = group('校园学生 · 远近分区模板', art);

const ground = 78.28;
const restored = [];
const usedAssets = new Set();
function yaw(r, angle) {
  const sin = Math.sin(angle/2), cos = Math.cos(angle/2);
  return { x:cos*r.x+sin*r.z, y:cos*r.y+sin*r.w, z:cos*r.z-sin*r.x, w:cos*r.w-sin*r.y };
}
function rotate(v, a) {
  const c=Math.cos(a), s=Math.sin(a);
  return [c*v[0]+s*v[2],v[1],c*v[2]-s*v[0]];
}
function mul(a,b) { return [a[0]*b[0],a[1]*b[1],a[2]*b[2]]; }

function place(sourceId, parent, name, x, z, options = {}) {
  const src = original.get(sourceId);
  assert(src, 'Cannot find saved original ' + sourceId);
  const bounds = sourceBounds(src, assets, modelCache);
  assert(bounds, 'The original asset is unavailable: ' + src.basic.nodeName);
  const scale = Array.isArray(options.scale) ? options.scale : Array(3).fill(options.scale ?? 1);
  const angle = options.angle ?? 0;
  const rotated = yaw(src.basic.rot, angle);
  const oldScale = [src.basic.scale.x,src.basic.scale.y,src.basic.scale.z];
  const [sx,sy,sz] = mul(oldScale, scale);
  const turned = worldBounds({basic: {pos: {x:0,y:0,z:0},rot:rotated,scale:{x:sx,y:sy,z:sz}}}, bounds);
  const y = options.y ?? ground;
  const newOrigin = {x:x-(turned.min[0]+turned.max[0])*.5,
    y:y-turned.min[1], z:z-(turned.min[2]+turned.max[2])*.5};
  const points = worldBounds({basic:{...src.basic,pos:newOrigin,rot:rotated,scale:{x:sx,y:sy,z:sz}}}, bounds);
  assert(points.min[0]>=6 && points.min[2]>=6 && points.max[0]<=250 && points.max[2]<=250, name+' extends outside the island');
  function clone(n, parentId) {
    const record = structuredClone(n);
    record.id = id();
    record.basic.parentId = parentId;
    const p=n.basic.pos, q=src.basic.pos;
    const shift = rotate(mul([p.x-q.x,p.y-q.y,p.z-q.z],scale),angle);
    record.basic.pos = {x:newOrigin.x+shift[0], y:newOrigin.y+shift[1], z:newOrigin.z+shift[2]};
    record.basic.rot = yaw(n.basic.rot,angle);
    record.basic.scale = {x:n.basic.scale.x*scale[0], y:n.basic.scale.y*scale[1], z:n.basic.scale.z*scale[2]};
    delete record.runtimeScriptBindings;
    if (record.physics?.physicsColliderData && !options.collision) {
      record.physics.physicsColliderData.enableCollision = false;
    }
    if (n === src) {
      record.basic.nodeName = name;
      record.basic.isActive = options.hidden !== true;
    }
    if (modelUri(n)) usedAssets.add(modelUri(n));
    draft.nodeTransformDatas.push(record);
    if (options.children !== false) for (const child of descendants.get(n.id) ?? []) clone(child, record.id);
  }
  clone(src, parent);
  restored.push({name, source:src.basic.nodeName, bounds:points, renderOnly:options.collision!==true});
}

// The original grass and guard plaza keep their patterned paving and baked color.
place(223436322, lawn, '大草坪 · 原有草皮与花叶', 180.8, 120.4, {scale:[.43,1,.40],y:78.285});
place(223436322, buildings, '礼堂后侧草地 · 原有草皮', 176.5, 205, {scale:[.38,1,.27],y:78.284,angle:Math.PI});
place(223436322, field, '河西前庭与共青场外绿地', 84.5, 169.3, {scale:[.36,1,.50],y:78.282,angle:Math.PI/2});
place(1521499448, lawn, '校门前 · 原浅色石材铺装', 146.5, entry.gate.z, {scale:[1.26,1,.99],y:78.289});
place(-299953396, lawn, '大草坪 · 原有野餐毯', 174.5, 132.4, {scale:[.43,1,.65],y:78.36});

place(317800722, buildings, '思群堂', 211.5, 103.2, {scale:[.60,.80,.60],collision:true});
place(2104433799, buildings, '大夏大学旧址西侧配楼', 169.5, 95, {scale:[.46,.65,.49],collision:true});
place(-121901831, buildings, '大夏大学旧址东侧配楼', 218.5, 188, {scale:[.47,.62,.49],collision:true});
place(-1200552699, buildings, '校史风貌区 · 办公楼', 171.5, 193.8, {scale:[.56,.83,.57],collision:true});
place(619400929, buildings, '老图书馆', 201.5, 202.5, {scale:[.45,.67,.46],collision:true});
place(1791630307, buildings, '俊秀楼', 124.1, 95, {scale:[.48,.54,.49],collision:true});
place(-21447206, buildings, '科学会堂', 154, 212, {scale:[.45,.62,.46],collision:true});
place(-1200552699, buildings, '林荫道远景 · 校园配楼', 231.2, 119, {scale:[.38,.70,.67],collision:true});
place(1153114615, field, '体育馆 · 共青场西侧', 48.5, 135, {scale:[.20,.50,.28],collision:true});
place(885575077, field, '理科大楼', 67, 222, {scale:[.40,.50,.36],collision:true});
place(1731938459, field, '理科三馆', 48, 185, {scale:[.36,.48,.44],collision:true});
place(442361980, field, '三馆前校园纪念雕塑', 70, 213, {scale:[.45,.61,.45],collision:true});
place(-703078153, buildings, '教学区 · 原有自行车铺地', 169, 108, {scale:.78,y:78.296});
place(1688670610, field, '图书馆西侧停车铺装', 103, 106, {scale:.83,y:78.297});

// Keep the original river material available without laying the old rectangular extent on the campus.
place(-2090217472, river, '丽娃河 · 原有水面样式', 32, 56, {scale:.5,hidden:true,y:78.27});
place(1566704298, river, '丽虹桥 · 原石栏与桥边铺装', 129.5, 122.75, {scale:[.73,.55,.54],y:79});

const avenueTrees = [1222201136, 743717420, 1685204807, -444688622];
const gardenTrees = [536698305, -644102721, 257083331, -734285446, 785552608];
const willows = [-1916751283, -2022234549, 1510031306, 2083202755, -1264618598, 1650745630];
function trees(parent, models, name, points) {
  points.forEach(([x,z,f],i) => place(models[i%models.length],parent,name+' '+(i+1),x,z,
    {scale:f, angle:((i*79)%360)*Math.PI/180}));
}
trees(lawn, avenueTrees, '校门林荫道 · 悬铃木', [
  [137,105,.62],[144,137.8,.60],[159,105.5,.71],[165.5,135.1,.57],[173,106,.57],
  [178.8,139.4,.69],[190.5,104.6,.62],[200.8,136.1,.57],[145.5,100.1,.49]
]);
trees(buildings, gardenTrees, '礼堂庭院 · 原有树种', [
  [174.9,148.4,.64],[176.3,164.6,.56],[205,143.1,.67],[213.2,153,.69],
  [215,166.4,.63],[195.5,188.9,.52],[153.5,195.9,.51],[166.7,210,.54],
  [208,219,.54],[225,132,.62],[230,162,.58],[156.2,205.2,.56]
]);
trees(river, willows, '丽娃河 · 垂柳与水杉', [
  [bankAt(139.3,0)-2.4,139.3,.62],[bankAt(153.2,0)-2.1,153.2,.65],
  [bankAt(163,0)-1.9,163,.58],[149.7,133.6,.62],
  [153.3,145.4,.71],[151.4,165.1,.57],[106.4,132.8,.56],
  [bankAt(111,0)-2.0,111,.54],[141,105.1,.62],[bankAt(175.6,0)-1.9,175.6,.59]
]);
trees(field, gardenTrees, '共青场与河西 · 校园庭荫', [
  [67,106,.47],[73,101,.50],[85.4,101,.49],[97.8,101,.45],[64,127,.48],
  [59,156,.54],[71,160,.49],[93.8,160.8,.53],[102.7,169,.47],[49.2,174,.55],
  [63.5,197,.49],[87.5,215.1,.54],[101,190,.48],[102,201,.44]]
);

const benches = [
  [lawn,155,113.4],[lawn,168,128.2],[lawn,178.7,111.9],[buildings,200.7,143.5],
  [buildings,211.1,169.3],[river,150.3,141.5],[river,145.8,166.7],
  [field,76.7,161.6],[field,93.2,177],[field,96.2,192]
];
for (const [i,[parent,x,z]] of benches.entries()) {
  place(2026181262,parent,'校园长椅 '+(i+1),x,z,{scale:.93,angle:i%2===0?0:Math.PI/2,y:78.31});
  for (const side of [-1,1]) {
    place(845014283,parent,'长椅边花坛灌木 '+(i+1)+'/'+side,x+side*1.48,z+.31,
      {scale:1.12+((i+side+2)%3)*.20,y:78.30});
  }
}
const railSites = [[137,1],[143,1],[152,1],[162,1],[164,0],[149,0],[143,0]];
for (const [i,[z,side]] of railSites.entries()) {
  const x = bankAt(z,side)+(side===1 ? 1.05 : -1.05);
  const angle = Math.atan2(bankAt(z+1,side)-bankAt(z-1,side),2);
  place(1610478226,river,'河岸原有护栏 '+(i+1),x,z,{angle,scale:[1.15,.75,1.0],y:78.30,collision:true});
}

const cast = [
  [907014760,'象牙开衫'],[-1298792735,'燕麦卫衣'],[1212580308,'蓝灰背包'],
  [2104370232,'薄荷运动服'],[-1565265864,'砖红运动服'],[-810120656,'珊瑚卫衣']
];
for (const [i,[source,name]] of cast.entries()) {
  place(source,templates,'校园生活模板 '+(i+1)+' · '+name,32+i*3,32,{hidden:true, y:78.30});
}
place(2006164925,templates,'星光师生模板 · 藕紫衬衣女教师',51,32,{hidden:true,y:78.30});

assert.equal(draft.nodeTransformDatas.filter(n=>n.basic.tag==='BornPoint').length,1);
assert.equal(new Set(draft.nodeTransformDatas.map(n=>n.id)).size,draft.nodeTransformDatas.length);
const allIds = new Set(draft.nodeTransformDatas.map(n=>n.id));
for (const n of draft.nodeTransformDatas) assert(n.basic.parentId===0 || allIds.has(n.basic.parentId), n.basic.nodeName);
fs.writeFileSync(output,JSON.stringify(draft));
const uniqueInstalled = [...usedAssets].map(uri=>assets.get(uri)).filter(Boolean);
const receipt = {phase:'restored original campus art on the avatar island',sourceProject:'12278338795522',
  staticNodes:draft.nodeTransformDatas.length,restoredPlacements:restored.length,
  originalModelFiles:uniqueInstalled.length,sourceModelMegabytes:+(uniqueInstalled.reduce((n,a)=>n+fs.statSync(a.file).size,0)/1048576).toFixed(1),
  categories:{buildings:12,trees:45,benches:10,hedgeClusters:20,studentTemplates:cast.length},restored};
fs.writeFileSync(path.join(path.dirname(output),'art-restore-receipt.json'),JSON.stringify(receipt,null,2)+'\n');
console.log(JSON.stringify({...receipt,restored:undefined}));
