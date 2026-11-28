// World-space layout measured from the current island's native BornPoint.
// Keep this layout independent of the imported WPrefab's wrapper origin.
const origin = { x: 128, y: 78.7, z: 128 };
const nativeSpawn = { x: 144.59, y: 78.93, z: 120.45 };
const playableBounds = { minX: 48, maxX: 207, minZ: 93, maxZ: 205 };
const point = (x, y, z) => ({ x, y, z });
const onGround = (x, z, h = 0.33) => point(x, origin.y + h, z);
const rise = (x, z, h) => point(x, origin.y + h, z);
const xyz = ({ x, y, z }) => [x, y, z];

const entry = {
  gate: onGround(150.7, 120.45), roadEnd: onGround(162, 120.45),
  trackEnd: onGround(188, 120.45), rampEnd: rise(191.1, 123.5, 1.65),
  platforms: [
    { p: rise(192.6, 125.5, 1.65) },
    { p: rise(193, 129.4, 2.15), motion: 'lateral' },
    { p: rise(193, 133.3, 2.72) },
    { p: rise(193, 137.3, 2.84), motion: 'lift' },
    { p: rise(193, 141.5, 3.53) },
  ],
  bounce: rise(193, 145.1, 3.53), roof: rise(193, 158.8, 10.97),
};

const riverShift = point(-17, -16.4, 17);
const riverPoint = (x, y, z) => point(x + riverShift.x, y + riverShift.y, z + riverShift.z);
const bridgeCenter = riverPoint(151.94, 96.04, 105.75);
const riverBanks = [
  [116.5,133.2,99],[111.8,134.6,109],[109,136.7,122.75],[108.8,140.3,133],
  [107.6,149.3,140],[107.5,146.4,154],[105.2,140.5,168],[111.3,133.7,177],[117.6,127.6,184],
];
function bankAt(z, side) {
  const index = riverBanks.findIndex((row,i) => i > 0 && z <= row[2]);
  if (index < 1 || z < riverBanks[0][2]) throw new RangeError('Outside the measured shore');
  const before = riverBanks[index-1];
  const after = riverBanks[index];
  const t = (z-before[2])/(after[2]-before[2]);
  return before[side]+(after[side]-before[side])*t*t*(3-2*t);
}
const riverExit = onGround(110, 168.8, .922);
const mealDoor = onGround(86, 181, 0.85);
const mealShift = point(mealDoor.x - 482.449, mealDoor.y - 96.438, mealDoor.z + 272.212);
const mealPoint = (x, y, z) => point(x + mealShift.x, y + mealShift.y, z + mealShift.z);

const roofDoors = {
  groupEnd: rise(184, 175, 10.97), bridgeEnd: rise(170, 175, 12.1),
  foodStart: rise(151.4, 175, 14.35), foodEnd: rise(127, 175, 14.35),
  fragmentLanding: rise(108.5, 173, 9.7),
  libraryCrossing: rise(105, 153, 9.4),
  libraryEntrance: rise(105, 133, 7.5),
  glideStart: rise(106, 117.4, 7.45),
};

const flight = {
  hover: rise(112, 166, 10.8), stadium: onGround(87, 132),
  landing: mealPoint(493, 96.022, -270), points: [],
};
flight.points = [
  flight.hover, rise(106, 156, 16.3), rise(91, 139, 17),
  rise(78, 129, 17.2), rise(73, 144, 17.2), rise(83, 163, 16.4),
  rise(95, 175, 14.6), rise(flight.landing.x, flight.landing.z, 12.4),
];

function line(points) {
  let length = 0;
  const curve = [{ ...points[0], s: 0 }];
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1], b = points[i];
    const span = Math.hypot(b.x - a.x, b.z - a.z);
    const count = Math.max(2, Math.ceil(span / 0.56));
    for (let j = 1; j <= count; j++) {
      const t = j / count;
      curve.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t,
        z: a.z + (b.z - a.z) * t, s: length + span * t });
    }
    length += span;
  }
  return { curve, length };
}

function localPoint(p) { return { x: origin.x - p.x, z: origin.z - p.z, height: p.y - origin.y }; }
const gate = (s, ...items) => ({ id: `island-gate-${s}`, s, items: items.map(([lane, kind]) => ({ lane, kind })) });

function stageOne(previous) {
  const from = localPoint(entry.roadEnd), to = localPoint(entry.trackEnd);
  const { curve, length } = line([entry.roadEnd, entry.trackEnd]);
  return {
    ...previous, version: 'island-zaizai', source: 'inner island from native BornPoint',
    length, lapLength: length, duration: length / previous.nominalSpeed,
    height: from.height, curve: curve.map(p => ({ ...localPoint(p), s: p.s })),
    lawnPolygon: [[from.x, from.z - 6], [to.x, to.z - 6], [to.x, to.z + 6], [from.x, from.z + 6]],
    gates: [gate(6, [0, 'low']), gate(13, [0, 'high'], [-1, 'moving']), gate(21, [1, 'low'])],
    entryBlend: { from: localPoint(onGround(160, 120.45)), control: from,
      to: localPoint(onGround(164, 120.45)), endProgress: 2, speed: 2.8 },
    ascent: { rampEnd: localPoint(entry.rampEnd), platforms: entry.platforms.map(({p, motion}) => ({
      ...localPoint(p), motion, moving: !!motion })), bounce: localPoint(entry.bounce),
      discDiameter: 3.48, movingAmplitude: 1.03, liftAmplitude: 0.52 },
    roof: localPoint(entry.roof), next: localPoint(roofDoors.groupEnd),
    endingLines: ['仔仔，跑得漂亮！', '沿着金边走，下一段是屋顶跑酷。', '我去丽虹桥等你！'],
  };
}

function runner(old, points, gates, width = 8.4) {
  const path = line(points);
  return { ...old, ...path, points, width, laneWidth: width >= 6.3 ? 2.15 : 0,
    widthProfile: [{s:0,width:5.2},{s:2.7,width:5.2},{s:5,width},{s:path.length,width}],
    originalRoof: false, starCount: Math.max(7, Math.floor(path.length / 2)),
    bridgeFrom: undefined, gates };
}

function stageTwo(previous) {
  const old = previous.steps;
  const d = roofDoors;
  const group = runner(old[0], [entry.roof, rise(193, 167, 10.97), rise(190, 172, 10.97), d.groupEnd],
    [gate(7, [0, 'low']), gate(15, [-1, 'moving'])]);
  group.widthProfile.splice(-1,1,{s:group.length-3,width:group.width},{s:group.length,width:4.8});
  const bridge = { ...old[1], ...line([d.groupEnd, d.bridgeEnd]), from: d.groupEnd, to: d.bridgeEnd,
    pieces: 6, stableIndices: [1, 2, 3, 4, 6], solidSeconds: 5.5, warningSeconds: 1.7, hiddenSeconds: 0.8 };
  const hop = { ...old[2], stations: [d.bridgeEnd, rise(166.3, 175, 12.55), rise(158.8, 175, 13.87), d.foodStart],
    discSequence: undefined, discRewards: { 1: 'dock/1', 3: 'ferry/1', 4: 'dock/2', 6: 'dock/3' },
    ferries: [
      { id: '02-04-horizontal', from: rise(162.6, 174.4, 13.05), to: rise(162.6, 175.6, 13.05),
        travelSeconds: 2.2, dwellSeconds: 0.6, minRide: 0, stationAfter: 3 },
      { id: '02-04-elevator', from: rise(155.2, 175, 14.46), to: rise(155.2, 175, 14.84),
        travelSeconds: 1.9, dwellSeconds: 0.6, minRide: 0, stationAfter: 4 },
    ] };
  const food = runner(old[3], [d.foodStart, d.foodEnd], [gate(7, [0, 'low']), gate(15, [1, 'moving'])]);
  food.boost = { from: 10, to: 15, speed: 6 };
  food.widthProfile.splice(-1,0,{s:8,width:8.4},{s:11.3,width:12.8},{s:13.7,width:12.8},{s:17,width:8.4});
  const shard = { ...old[4], from: d.foodEnd, to: d.fragmentLanding,
    fragment: { ...old[4].fragment, time: 0.68, lateral: 1.15, radius: 1.70 },
    caption: '跳向右前方，触碰星图碎片' };
  const traverse = runner(old[5], [d.fragmentLanding, rise(105, 167, 9.65), d.libraryCrossing],
    [gate(7.6, [0, 'low']), gate(14, [1, 'moving'])]);
  const cross = { ...old[6], stations: [d.libraryCrossing, rise(105, 149, 9.65),
    rise(105, 145, 9.2), rise(105, 137, 8.15), d.libraryEntrance], discSequence: undefined,
    discRewards: { 2: 'dock/1', 4: 'ferry/1', 6: 'dock/2' }, ferries: [
      { id: 'river-ferry-1', from: rise(104.45, 141, 8.8), to: rise(105.55, 141, 8.8),
        travelSeconds: 2.4, dwellSeconds: 0.6, minRide: 0, stationAfter: 4 },
    ] };
  const library = runner(old[7], [d.libraryEntrance, rise(105, 124, 7.45), d.glideStart], [], 5);
  const glide = { ...old[8], from: d.glideStart, to: bridgeCenter,
    parachute: { ...old[8].parachute, control: point(121, 0, 116), maxFlightSeconds: 24 } };
  const {x, y, z} = bridgeCenter;
  const bridgeLanding = { ...previous.bridgeLanding, center: bridgeCenter, surfaceY: y, margin: 0.9,
    polygon: [[x - 4.8, z - 2.6], [x + 4.8, z - 2.6], [x + 4.8, z + 2.6], [x - 4.8, z + 2.6]] };
  return { ...previous, version: 'island-zaizai', source: 'compact island layout',
    start: entry.roof, plaza: bridgeCenter, endpoint: bridgeCenter, bridgeLanding, roofWashes: [],
    targetSeconds: 105, steps: [group, bridge, hop, food, shard, traverse, cross, library, glide],
    nextStage: { ...previous.nextStage, entry: bridgeCenter },
    endingLines: ['仔仔，丽虹桥到了！', '有动静在桥下，先到商店挑件顺手的武器。', '准备好，从桥上跳进丽娃河吧。'],
  };
}

function smoothFlight(points) {
  const result = [xyz(points[0])];
  for (let i = 1; i < points.length; i++) {
    const a = points[Math.max(0,i-2)], b = points[i-1], c = points[i], d = points[Math.min(i+1,points.length-1)];
    const count = Math.max(4, Math.ceil(Math.hypot(c.x-b.x,c.y-b.y,c.z-b.z)));
    for (let n = 1; n <= count; n++) {
      const t = n/count;
      result.push(['x','y','z'].map(k => 0.5*((2*b[k])+(-a[k]+c[k])*t+
        (2*a[k]-5*b[k]+4*c[k]-d[k])*t*t+(-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t)));
    }
  }
  return result;
}

function stageFour(previous) {
  const waypoints = smoothFlight(flight.points);
  return { ...previous, version: 'island-zaizai', source: 'continuous inner island flight',
    waypoints, hover: xyz(flight.hover), stadium: xyz(flight.stadium), landing: xyz(flight.landing),
    startYaw: Math.atan2(waypoints[1][0] - waypoints[0][0], waypoints[1][2] - waypoints[0][2]) * 180 / Math.PI,
    clearance: { ...previous.clearance, centerlineSamples: waypoints.length, surveyRouteLength: undefined } };
}

module.exports = { origin, nativeSpawn, playableBounds, entry, riverShift, riverExit, bridgeCenter, riverBanks, bankAt,
  mealDoor, mealShift, mealPoint, roofDoors, flight, onGround, rise, stageOne, stageTwo, stageFour };
