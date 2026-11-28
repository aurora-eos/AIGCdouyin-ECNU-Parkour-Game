const fs = require('node:fs');
const path = require('node:path');

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8').replace(/^\ufeff/, ''));
}

function modelUri(node) {
  return node.resource?.glbSliceData?.sourceUri ?? node.resource?.aigcModelData?.uri;
}

function catalog(authorWorkspace) {
  const authors = path.join(authorWorkspace, 'wprefabs');
  const assets = new Map();
  for (const author of fs.readdirSync(authors, { withFileTypes: true })) {
    if (!author.isDirectory()) continue;
    const folder = path.join(authors, author.name, 'assets', 'models');
    if (!fs.existsSync(folder)) continue;
    for (const model of fs.readdirSync(folder, { withFileTypes: true })) {
      const dir = path.join(folder, model.name, 'package');
      const metadata = path.join(dir, 'resource.json');
      if (!fs.existsSync(metadata)) continue;
      const { uri, entry } = readJson(metadata);
      if (uri && entry && fs.existsSync(path.join(dir, entry))) {
        assets.set(uri, { file: path.join(dir, entry), name: model.name });
      }
    }
  }
  return assets;
}

function readGlb(file) {
  const handle = fs.openSync(file, 'r');
  try {
    const header = Buffer.alloc(20);
    fs.readSync(handle, header, 0, header.length, 0);
    if (header.toString('ascii', 0, 4) !== 'glTF' || header.readUInt32LE(16) !== 0x4e4f534a) {
      throw new Error('Unexpected GLB header: ' + file);
    }
    const json = Buffer.alloc(header.readUInt32LE(12));
    fs.readSync(handle, json, 0, json.length, 20);
    return JSON.parse(json.toString('utf8'));
  } finally {
    fs.closeSync(handle);
  }
}

function transform(v, node) {
  if (node.matrix) {
    const m = node.matrix;
    return [m[0]*v[0]+m[4]*v[1]+m[8]*v[2]+m[12],
      m[1]*v[0]+m[5]*v[1]+m[9]*v[2]+m[13],
      m[2]*v[0]+m[6]*v[1]+m[10]*v[2]+m[14]];
  }
  const [sx, sy, sz] = node.scale ?? [1, 1, 1];
  const [x, y, z, w] = node.rotation ?? [0, 0, 0, 1];
  const [tx, ty, tz] = node.translation ?? [0, 0, 0];
  const [vx, vy, vz] = [v[0]*sx, v[1]*sy, v[2]*sz];
  const a = 2*(y*vz-z*vy), b = 2*(z*vx-x*vz), c = 2*(x*vy-y*vx);
  return [vx+w*a+y*c-z*b+tx, vy+w*b+z*a-x*c+ty, vz+w*c+x*b-y*a+tz];
}

function extrema(points) {
  if (!points.length) throw new Error('There is no visible mesh geometry');
  const lo = [...points[0]], hi = [...points[0]];
  for (const point of points) {
    for (let axis = 0; axis < 3; axis++) {
      lo[axis] = Math.min(lo[axis], point[axis]);
      hi[axis] = Math.max(hi[axis], point[axis]);
    }
  }
  return { min: lo, max: hi };
}

function corners(min, max) {
  return [min[0], max[0]].flatMap(x => [min[1], max[1]].flatMap(y => [min[2], max[2]].map(z => [x,y,z])));
}

function meshBoundsForNodes(gltf, nodeIds, omitSliceTransform = false) {
  const points = [];
  function add(id, parents, sliceRoot) {
    const node = gltf.nodes[id];
    const chain = sliceRoot ? parents : [node, ...parents];
    for (const part of gltf.meshes?.[node.mesh]?.primitives ?? []) {
      const p = gltf.accessors[part.attributes.POSITION];
      if (!p.min || !p.max) throw new Error('Position bounds are missing in ' + node.name);
      for (const vertex of corners(p.min, p.max)) {
        const [x,y,z] = chain.reduce((v, joint) => transform(v, joint), vertex);
        points.push([-x,y,z]);
      }
    }
    for (const child of node.children ?? []) add(child, chain, false);
  }
  for (const id of nodeIds) add(id, [], omitSliceTransform);
  return extrema(points);
}

function sourceBounds(node, assets, cache) {
  const uri = modelUri(node);
  const asset = assets.get(uri);
  if (!asset) return null;
  if (!cache.has(uri)) cache.set(uri, readGlb(asset.file));
  const gltf = cache.get(uri);
  let ids = gltf.scenes[gltf.scene ?? 0].nodes;
  const slice = node.resource?.glbSliceData;
  const path = slice?.slicePath ?? [];
  for (let i = 0; i < path.length; i++) {
    const next = ids[path[i]];
    if (next === undefined) throw new Error('Saved mesh slice does not exist: ' + node.basic.nodeName);
    ids = i === path.length - 1 ? [next] : (gltf.nodes[next].children ?? []);
  }
  if (slice?.debugSlicePath) {
    const wanted = gltf.nodes.some(n => n.name === slice.debugSlicePath)
      ? slice.debugSlicePath : slice.debugSlicePath.split('/').at(-1);
    if (gltf.nodes[ids[0]]?.name !== wanted) {
      const matches = gltf.nodes.flatMap((n,i) => n.name===wanted ? [i] : []);
      if (matches.length !== 1) throw new Error('Cannot identify named mesh ' + wanted);
      ids = matches;
    }
  }
  return meshBoundsForNodes(gltf, ids, path.length > 0);
}

function worldBounds(node, bounds) {
  const {pos, rot, scale} = node.basic;
  return extrema(corners(bounds.min, bounds.max).map(v => transform(v, {
    translation: [pos.x,pos.y,pos.z], rotation: [rot.x,rot.y,rot.z,rot.w],
    scale: [scale.x,scale.y,scale.z]
  })));
}

module.exports = { catalog, readJson, modelUri, sourceBounds, worldBounds, readGlb, meshBoundsForNodes, corners };
