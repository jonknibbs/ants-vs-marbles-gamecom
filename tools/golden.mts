// Record the original game's states at a fixed 1/60 s step, for the port to compare with
// (docs/rules.md, "Golden traces"). It imports the original's own code from a clone of
// jonknibbs/PVZ-clone at b7ae664; nothing of it is copied here.
//
//   npx tsx tools/golden.mts PATH-TO-PVZ-CLONE > tests/fixtures/golden-60hz.json
//
// Every run is a campaign level 1 game (the port climbs at campaign speed), seeded as the
// original's tests seed it, with the schedule and falling crumbs switched off (one spawn
// far off, so that a run is never won and stopped early). Snapshot n
// is the state after n updates: the port's play tick n (its script spawns before the tick).
import { pathToFileURL } from 'node:url';
import { resolve } from 'node:path';

const root = process.argv[2];
if (!root) {
  console.error('usage: tsx tools/golden.mts PATH-TO-PVZ-CLONE');
  process.exit(2);
}
const load = (file: string) => import(pathToFileURL(resolve(root, 'src/game', file)).href);
const { createGame, startGame, buildCampaignSchedule } = await load('game.ts');
const { CAMPAIGN_LEVELS } = await load('definitions.ts');
const { updateGame } = await load('simulation.ts');
const { spawnAnt } = await load('combat.ts');
const { placeItem, callAnteater } = await load('actions.ts');

const STEP = 1 / 60;

function seededRandom(initialSeed = 123456) {
  let seed = initialSeed;
  const next = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
  next.state = () => seed; // where the port's test cart starts its generator (OP_SEED)
  return next;
}

function campaignGame() {
  const game = createGame({ random: seededRandom() });
  startGame(game, 'campaign', 0);
  game.state.screen = 'play'; // the level intro's Start button
  game.state.spawnQueue = [[1e9, 'basic']]; // never won, as the port's runs (OP_END at 30000)
  game.state.nextCrumbIn = 1e9;
  game.state.crumbs = 99999;
  return game;
}

// Free play's (the port's LEVEL_FREE): the free-play speeds and full HP, for the mite, the
// digger and the Queen, which have no campaign speed.
function freeGame() {
  const game = createGame({ random: seededRandom() });
  startGame(game, 'free', 0);
  game.state.spawnQueue = [[1e9, 'basic']];
  game.state.nextCrumbIn = 1e9;
  game.state.crumbs = 99999;
  return game;
}

let recordCrumbs = false; // boardRun with crumbs: each snapshot has the crumb count too
function snap(game: any) {
  const s = game.state;
  return {
    ...(recordCrumbs ? { crumbCount: s.crumbs } : {}),
    ants: s.ants.map((a: any) => ({
      type: a.type,
      lane: a.lane,
      x: a.x,
      y: a.y,
      health: a.health,
      armor: a.armor,
      slow: a.slowRemaining,
      emerging: !!a.emergence,
      spit: a.spitCooldown,
    })),
    marbles: s.marbles.map((m: any) => ({
      type: m.type,
      lane: m.lane,
      y: m.y,
      health: m.health,
      velocityY: m.velocityY,
      fallDistance: m.fallDistance,
      falling: m.isFalling,
      poison: m.poisonRemaining,
    })),
    shots: s.projectiles.map((p: any) => ({ lane: p.lane, y: p.y, ice: p.ice })),
    crumbs: s.crumbDrops.map((c: any) => ({ x: c.x, y: c.y, targetY: c.targetY, life: c.lifeRemaining })),
    shards: s.shards.map((h: any) => ({ lane: h.lane, x: h.x, y: h.y, life: h.lifeRemaining,
      wear: h.durability })),
    eater: s.anteater ? s.anteater.y : null,
    eaterCooldown: s.anteaterCooldown,
    gloveCooldown: s.gloveCooldown,
  };
}

// The generator's state once the last run's setup is done: its test cart starts from it
// (OP_SEED after the setup's entries), so that shards fall where the original's do. And
// its state before the setup (runSeed0): a board run's cart starts from that too, so that
// its ants draw their first spit times as the original's do.
// before(game, tick), if given, runs before each update: the player's moves.
let runSeed = 0;
let runSeed0 = 0;
function run(setup: (game: any) => void, at: number[], game = campaignGame(),
  before?: (game: any, tick: number) => void) {
  runSeed0 = game.random.state();
  setup(game);
  runSeed = game.random.state();
  const out: Record<string, unknown> = {};
  const last = Math.max(...at);
  for (let tick = 1; tick <= last; tick++) {
    before?.(game, tick);
    updateGame(game, STEP);
    if (at.includes(tick)) out[tick] = snap(game);
  }
  return out;
}

const climb: Record<string, unknown> = {};
for (const type of ['basic', 'fast', 'tank', 'jumper', 'armored', 'spitter', 'red', 'swarm',
  'boss']) {
  climb[type] = run((game) => spawnAnt(game, type, 2), [1, 12, 60, 216]);
}
// Every type climbs in a free-play game too (climb_free: the port's LEVEL_FREE), at free
// play's speeds.
const climbFree: Record<string, unknown> = {};
for (const type of ['basic', 'fast', 'tank', 'jumper', 'armored', 'spitter', 'red', 'swarm',
  'boss', 'mite', 'digger']) {
  climbFree[type] = run((game) => spawnAnt(game, type, 2), [1, 12, 60, 216], freeGame());
}
// The Queen emerges over 1.8 s, at its end on update 108 and out on 109 (her float progress
// reaches 1 a tick late), then climbs.
climbFree.queen = run((game) => spawnAnt(game, 'queen', 2), [1, 60, 107, 108, 109, 110, 216],
  freeGame());

// A basic ant out of the hill at y 455 (port stored y 124) with 3000 HP in lane 0, and an
// item placed at y 155 (port 44) the same tick. ITEM_TYPE (steel_armored) drops it on
// that ant type instead: an armored ant's armor stays whole, since a drop's damage
// ignores it. A shot spawns within reach of the ant and
// hits it in the update that fires it, so no shot is ever seen in flight here: ticks 83 and
// 84 pin the first shot's tick through the ant's HP instead.
const drop: Record<string, unknown> = {};
// The Twin's run adds ticks 93-95 around its second shot (10 updates after the first).
for (const name of ['gold', 'red', 'blue', 'steel', 'steel_armored', 'twin', 'bomb', 'glass']) {
  const [item, target = 'basic'] = name.split('_');
  const snaps = run(
    (game) => {
      spawnAnt(game, target, 0);
      const ant = game.state.ants[0];
      ant.emergence = null;
      ant.y = 455;
      ant.health = 3000;
      if (!placeItem(game, item, 0, 155)) throw new Error(`could not place ${item}`);
    },
    name === 'twin' ? [1, 60, 83, 84, 93, 94, 95, 180, 360, 720] : [1, 60, 83, 84, 180, 720],
  );
  drop[name] = { seed: runSeed, snaps };
}

// A board set up by hand: ants out of the hill [type, lane, y, HP] (y 0: from the hill,
// emerging, as spawned) and items placed the
// same tick [item, lane, y], a track piece's with a spring strength after them if not 4
// (each item's cooldown cleared first). The port builds the same
// board from the list (tools/golden.py); OP_SNAP copies the first two ants in full, so the
// ants meant to survive come first, and the first marble, so a run has one. calls [tick,
// 'eater']: the Ant Eater, ready from the
// start, called before update tick (2 or later: the port's OP_BUY presses A a tick ahead).
// crumbs: the crumb count once the items are placed, and each snapshot records it
// (crumbCount), for the ring.
type AntSpec = [string, number, number, number];
type ItemSpec = [string, number, number] | [string, number, number, number];
type CallSpec = [number, 'eater'];
function boardRun(ants: AntSpec[], items: ItemSpec[], at: number[], calls: CallSpec[] = [],
  crumbs?: number, free = false) {
  recordCrumbs = crumbs !== undefined;
  const snaps = run((game) => {
    if (calls.length) {
      game.state.abilities.eater = true;
      game.state.anteaterCooldown = 0;
    }
    for (const [type, lane, y, hp] of ants) {
      spawnAnt(game, type, lane);
      const ant = game.state.ants[game.state.ants.length - 1];
      if (y) {
        ant.emergence = null;
        ant.y = y;
      }
      ant.health = hp;
    }
    for (const [item, lane, y, strength] of items) {
      game.state.cooldowns[item] = 0;
      if (!placeItem(game, item, lane, y)) throw new Error(`could not place ${item}`);
      if (strength) game.state.trackPieces[game.state.trackPieces.length - 1].strength = strength;
    }
    if (crumbs !== undefined) game.state.crumbs = crumbs;
  }, at, free ? freeGame() : campaignGame(), (game, tick) => {
    for (const [t] of calls) if (t === tick) callAnteater(game);
  });
  recordCrumbs = false;
  const out: Record<string, unknown> = { ants, items };
  if (calls.length) out.calls = calls;
  if (crumbs !== undefined) out.crumbs = crumbs;
  if (free) out.free = true;
  return { ...out, seed0: runSeed0, seed: runSeed, snaps };
}

// The Bomb's reach: dropped in lane 2 onto an ant at 455; ants at 455 in lanes 1 and 3 are
// within 1.6 lanes and 130 px, one in lane 4 is not, nor one in lane 3 at 260. The ant
// below chews the Bomb's 1 HP away within a few ticks, and it explodes as it dies. (Its
// fuse burns only while an ant touches it, and an ant that touches it chews it away first:
// even a spitter chews what it touches, and its spit takes the 1 HP from range, spit_bomb.)
const board: Record<string, unknown> = {
  bomb_reach: boardRun(
    [['basic', 4, 455, 3000], ['basic', 3, 260, 3000], ['basic', 1, 455, 3000],
      ['basic', 2, 455, 3000], ['basic', 3, 455, 3000]],
    [['bomb', 2, 155]],
    [1, 40, 50, 54, 55, 56, 60, 80, 120],
  ),
  // A Glass in lane 3 at 470 falls onto a basic ant at 590 (200 HP) and shatters; the ant
  // climbs on through the shards and is cut. Ticks 24 and 25 either side of the shatter.
  glass_rest: boardRun([['basic', 3, 590, 200]], [['glass', 3, 470]],
    [1, 24, 25, 60, 400, 1200]),
  // The Ant Eater called before update 2 (the port's OP_BUY at tick 1) from its start 120
  // below the exit: it eats each ant as its y less 70 passes the ant's (lane 1 at 590, lane 2
  // at 455, the tank at 395, lane 4 at 260, lane 0 at 200: ticks either side of each), leaves
  // after update 202, and its 90 s cooldown counts down from update 203.
  eater_sweep: boardRun(
    [['basic', 0, 200, 3000], ['basic', 4, 260, 3000], ['tank', 3, 395, 3000],
      ['basic', 2, 455, 3000], ['basic', 1, 590, 3000]],
    [],
    [1, 2, 30, 31, 67, 68, 82, 83, 120, 121, 136, 137, 201, 202, 203, 210],
    [[2, 'eater']],
  ),
  // Track pieces: a marble placed at 155 above a piece meets it on its way down. Boost: a
  // Steel meets a boost in lane 0 at 230 (update 22: 720 px/s, boosted, 250 more fall) and
  // lands on the ant at 455 (update 39: x1.5 damage), the boost re-armed at update 27.
  track_boost: boardRun([['basic', 0, 455, 3000]], [['boost', 0, 230], ['steel', 0, 155]],
    [1, 21, 22, 26, 27, 38, 39, 60]),
  // Springs bounce a Gold back up (fall distance 0, falling again), over and over: strength
  // 4 and 2 at 470 (updates 60, 199 and 60, 156), and two that meet the launch's floors:
  // strength 1 at 200 (40 px high at least) and 4 at 185 (from 60 px below MIN_DROP_Y).
  track_spring4: boardRun([], [['spring', 1, 470], ['gold', 1, 155]],
    [59, 60, 63, 64, 128, 129, 198, 199, 202]),
  track_spring2: boardRun([], [['spring', 1, 470, 2], ['gold', 1, 155]],
    [59, 60, 64, 65, 108, 109, 155, 156]),
  track_spring1: boardRun([], [['spring', 1, 200, 1], ['gold', 1, 155]],
    [1, 10, 20, 40, 80, 120, 160]),
  track_spring_top: boardRun([], [['spring', 2, 185], ['gold', 2, 155]],
    [1, 10, 20, 40, 80, 120, 160]),
  // Ramps: a Steel in lane 1 meets a right ramp at 230 (update 22, lane 2) and a left one in
  // lane 2 at 350 (update 43, lane 1), then lands on the ant at 455 in lane 1 (update 53).
  track_ramps: boardRun([['basic', 1, 455, 3000]],
    [['rampR', 1, 230], ['rampL', 2, 350], ['steel', 1, 155]],
    [21, 22, 23, 42, 43, 44, 52, 53]),
  // A ring at 290 over a strength-3 spring at 470 in lane 3: the Gold pays 2 crumbs each time
  // it falls through the ring (updates 33, 148, 266), not while it rises through it.
  // A jumper (3000 HP) out of the hill in lane 2 at 680 climbs to a Shooter resting at the
  // bottom line (dropped from 470): it meets it at update 78 and leaps 86.4 up the lane over
  // 0.6 s (updates 79-113, landing at update 114), its first and only jump. The Shooter's
  // shot hits it mid-leap (update 84): shots still hit a jumping ant.
  jump_shooter: boardRun([['jumper', 2, 680, 3000]], [['red', 2, 470]],
    [1, 77, 78, 79, 83, 84, 96, 113, 114, 115, 200]),
  // A Glass dropped from 470 in lane 2 comes within reach of a jumper at 635 (update 32):
  // the jumper leaps, the Glass falls on through it and shatters on the bottom line (update
  // 39), and the leap carries the jumper through the shards uncut (updates 39-67).
  jump_glass: boardRun([['jumper', 2, 635, 3000]], [['glass', 2, 470]],
    [1, 31, 32, 38, 39, 42, 46, 67, 68, 100]),
  // A spitter (3000 HP) out of the hill in lane 2 at 680, a Steel dropped from 470 in its
  // lane: in range (210) from update 1, the spitter stops and spits on update 89 (its first
  // spit time, 88.96 ticks), then every 121 (the port's 120, docs/rules.md): 12 damage and
  // poison, 7 HP/s for 240 ticks from the next, restarted by each spit. Snapshots either
  // side of the first spit, and after the second (port 209, original 210) but before the
  // third (port 329, original 331), where the timers are a tick apart.
  spit_rest: boardRun([['spitter', 2, 680, 3000]], [['steel', 2, 470]],
    [1, 88, 89, 90, 200, 212, 300]),
  // A Steel dropped from 155 onto a spitter (3000 HP) out of the hill in lane 1 at 455: the
  // spitter climbs until the Steel falls within range (update 28), its spit timer counts
  // down only until the Steel comes within reach (update 53), and it chews it from then on,
  // the timer stopped at 63.96 ticks: no spit.
  spit_chew: boardRun([['spitter', 1, 455, 3000]], [['steel', 1, 155]],
    [1, 27, 28, 52, 53, 54, 120]),
  // A Bomb dropped from 470 in lane 2 onto the rest line, in range of a spitter at 680 (its
  // first spit at update 118, after a basic ant's draws): the spit takes the Bomb's 1 HP,
  // and it explodes in the next update's marble phase (119), killing the spitter; a basic
  // ant in lane 4 at 455, out of reach, climbs on. Its fuse never burns: nothing touches it.
  spit_bomb: boardRun([['basic', 4, 455, 3000], ['spitter', 2, 680, 3000]], [['bomb', 2, 470]],
    [1, 117, 118, 119, 120]),
  // Free play: a Steel dropped from 155 in lane 2 lands on a digger (3000 HP) out of the
  // hill at 455 (update 51); blocked, the digger burrows (update 52) 170 up the lane over
  // 1.4 s, under the Steel, which falls on to the rest line; it comes up at 278.2 and walks
  // on, one dig left. Shots and bombs skip it while it digs (shots: no Shooter here).
  dig_steel: boardRun([['digger', 2, 455, 3000]], [['steel', 2, 155]],
    [1, 50, 51, 52, 53, 94, 135, 136, 137, 138, 200], [], undefined, true),
  // The Queen out of the hill at 395 (free play), with a marble dropped onto her in every
  // lane: they land on update 45 (drop damage), the Bomb in lane 4 is chewed and explodes
  // on 46 (500 of her HP), and she chews the other four at once, standing still, until the
  // Golds go on 130 (marble 0: lane 0's, then the Steel). Her brood comes on 301 (her
  // timer's 301st tick): three swarm babies behind her (y + 119, under Y_BROOD_MAX; ant 1
  // is the first), climbing that update.
  queen_chew: boardRun([['queen', 2, 395, 6000]],
    [['gold', 0, 155], ['gold', 1, 155], ['steel', 2, 155], ['gold', 3, 155], ['bomb', 4, 155]],
    [1, 44, 45, 46, 47, 100, 129, 130, 131, 300, 301, 302], [], undefined, true),
  // A Steel in lane 4 lands on her (update 34) and a Shooter on the Steel, which fires on
  // update 84: the shot flies and hits her on 92, inside her 30-wide window (an ant's 18
  // would let it fly two ticks more).
  queen_shot: boardRun([['queen', 2, 395, 6000]], [['steel', 4, 230], ['red', 4, 155]],
    [1, 34, 84, 90, 91, 92, 93], [], undefined, true),
  // The Ant Eater, called before update 2, bites her once for 1200 as it passes (update 27)
  // and no more that sweep (gone after 202). She is put low, at 605 (in play she comes out at
  // 442), so that her brood on 301 is held at hill + 30 (Y_BROOD_MAX): y + 119 is past it.
  queen_eater: boardRun([['queen', 2, 605, 6000]], [],
    [1, 2, 26, 27, 28, 120, 202, 203, 300, 301, 302], [[2, 'eater']], undefined, true),
  // The Queen emerging (from the hill, 1.8 s) under a Shooter on a Steel in lane 4, as in
  // queen_shot: shots fired while she emerges pass her by.
  queen_emerge_shot: boardRun([['queen', 2, 0, 6000]], [['steel', 4, 230], ['red', 4, 155]],
    [1, 34, 84, 90, 92, 100, 108, 109, 110, 130, 160], [], undefined, true),
  // The Ant Eater, called before update 2, sweeps past the Queen while she emerges.
  queen_emerge_eater: boardRun([['queen', 2, 0, 6000]], [],
    [1, 2, 10, 20, 30, 60, 100, 108, 109, 110, 203], [[2, 'eater']], undefined, true),
  // A Frost marble dropped onto her: slowed, she climbs at half speed.
  queen_frost: boardRun([['queen', 2, 395, 6000]], [['blue', 2, 155]],
    [1, 44, 45, 46, 60, 100, 200, 300], [], undefined, true),
  // A Glass in lane 0 shatters on the bottom line (update 39), its shards at about 605-625;
  // she is among them, in lane 2: shards cut her in any lane.
  queen_glass: boardRun([['queen', 2, 620, 6000]], [['glass', 0, 470]],
    [1, 38, 39, 40, 41, 60, 100, 200, 300], [], undefined, true),
  // A Bomb chewed by a basic ant in lane 4 explodes far above her (she is at 620): out of
  // its 130 px, she is not hurt.
  queen_bomb_far: boardRun([['queen', 2, 620, 6000], ['basic', 4, 455, 3000]], [['bomb', 4, 155]],
    [1, 44, 45, 50, 54, 55, 56, 57, 60, 80], [], undefined, true),
  // A digger burrows under a Steel (as in dig_steel) while a Bomb chewed by a basic ant in
  // lane 1 explodes beside it: digging, it is skipped.
  dig_bomb: boardRun([['digger', 2, 455, 3000], ['basic', 1, 455, 3000]],
    [['steel', 2, 155], ['bomb', 1, 155]],
    [1, 50, 51, 52, 53, 54, 55, 56, 57, 60, 140], [], undefined, true),
  track_ring: boardRun([], [['ring', 3, 290], ['spring', 3, 470, 3], ['gold', 3, 155]],
    [32, 33, 42, 60, 120, 147, 148, 160, 266], [], 500),
};

// The falling-crumb timer on (as a campaign level starts it), a Gold marble alone in lane 4
// at y 155, and one spawn far off so that the level is not won. Ticks either side of the
// first two crumbs, the Gold's first crumb, and the first crumb's landing and expiry.
const crumbGame = campaignGame();
crumbGame.state.nextCrumbIn = 4;
crumbGame.state.spawnQueue = [[1e9, 'basic']];
const crumbSeed = crumbGame.random.state();
const crumbs = run(
  (game) => {
    if (!placeItem(game, 'gold', 4, 155)) throw new Error('could not place gold');
  },
  [240, 241, 496, 600, 607, 608, 624, 1206, 1207, 1224],
  crumbGame,
);

// Campaign schedules: the generator's state as the schedule is built (the port's OP_SEED,
// then OP_SCHED; startGame draws other numbers first, so the schedule is built again from
// the state it left), and every spawn as [tick, type, lane, its scheduled time in ticks], a
// group (a swarm) once. Crumbs
// are off and nothing is placed, so only the schedule and the spawns draw numbers. A level
// lost before its last spawn is tried again from the next starting seed.
function schedRun(level: number, initialSeed: number) {
  const game = createGame({ random: seededRandom(initialSeed) });
  startGame(game, 'campaign', level - 1);
  const seed = game.random.state();
  buildCampaignSchedule(game, CAMPAIGN_LEVELS[level - 1], level - 1);
  game.state.screen = 'play';
  game.state.nextCrumbIn = 1e9;
  const times = game.state.spawnQueue.map((q: [number, string]) => q[0] / STEP);
  const spawns: [number, string, number, number][] = [];
  let seen = 0;
  for (let tick = 1; game.state.spawnQueue.length; tick++) {
    updateGame(game, STEP);
    if (game.state.screen !== 'play') return null;
    if (game.state.ants.length > seen) {
      const ant = game.state.ants[seen];
      spawns.push([tick, ant.type, ant.lane, Math.round(times[spawns.length] * 1e4) / 1e4]);
    }
    seen = game.state.ants.length;
  }
  return { seed, spawns };
}
const sched: Record<string, unknown> = {};
for (let level = 1; level <= CAMPAIGN_LEVELS.length; level++) {
  let run = null;
  for (let initialSeed = 123456; !run; initialSeed++) run = schedRun(level, initialSeed);
  sched[level] = run;
}

// The economy: level 3 as startGame leaves it (480 crumbs; Gold, Shooter, Steel), no ants or
// crumbs. Each buy is placeItem before update t, at y 155 (port 44); the Shooter's 5 s
// cooldown takes 301 updates here (float residue), so no buy falls on its last tick. In
// order: bought; refused (cooling down); bought; bought; refused (Steel cooling down); bought;
// bought; refused (80 crumbs, short of 100). Snapshots add the crumbs and the cooldowns.
const ITEMS = ['gold', 'red', 'blue', 'twin', 'steel', 'bomb', 'glass', 'spring', 'rampL',
  'rampR', 'boost', 'ring']; // the port's IT_* order
function econRun(level: number, buys: [number, string, number][], at: number[]) {
  const game = createGame({ random: seededRandom() });
  startGame(game, 'campaign', level - 1);
  game.state.screen = 'play';
  game.state.spawnQueue = [[1e9, 'basic']];
  game.state.nextCrumbIn = 1e9;
  const seed = game.random.state();
  const snaps: Record<string, unknown> = {};
  const bought: boolean[] = [];
  for (let tick = 1; tick <= Math.max(...at); tick++) {
    for (const [t, item, lane] of buys) {
      if (t === tick) bought.push(placeItem(game, item, lane, 155));
    }
    updateGame(game, STEP);
    if (at.includes(tick)) {
      const s = game.state;
      snaps[tick] = { ...snap(game), crumbCount: s.crumbs,
        cooldowns: ITEMS.map((item) => s.cooldowns[item]) };
    }
  }
  return { level, buys: buys.map(([t, item, lane], k) => [t, item, lane, bought[k]]), seed, snaps };
}
const econ = econRun(3, [[2, 'red', 0], [3, 'red', 1], [4, 'steel', 1], [303, 'red', 2],
  [310, 'steel', 3], [604, 'red', 3], [905, 'steel', 4], [906, 'red', 4]],
  [1, 2, 3, 4, 302, 303, 310, 604, 905, 906]);

// Each new marble's cost and cooldown, bought in the first level that has it (the same
// setup). Frost, level 4 (520 crumbs): bought; refused (cooling down); a Shooter bought;
// Frost refused at 301 and bought at 303, either side of the cooldown's end (the
// original's 5 s takes 301 updates and the port's 300, so a buy at 302 is the one tick
// they part: docs/rules.md, Where the port differs); refused again (cooling down); a
// Shooter refused (cooling down); Frost refused (70 crumbs, short of 175).
const econFrost = econRun(4, [[2, 'blue', 0], [3, 'blue', 1], [200, 'red', 1],
  [301, 'blue', 2], [303, 'blue', 2], [305, 'blue', 3], [310, 'red', 3], [606, 'blue', 3]],
  [1, 2, 3, 200, 301, 303, 305, 310, 606]);
// Twin, level 8 (680 crumbs): bought; refused (cooling down); refused at 301 and bought at
// 303, either side of its 5 s cooldown's end; bought again at 604; refused (80 crumbs,
// short of 200).
const econTwin = econRun(8, [[2, 'twin', 0], [3, 'twin', 1], [301, 'twin', 1],
  [303, 'twin', 1], [604, 'twin', 2], [907, 'twin', 3]], [1, 2, 3, 301, 303, 604, 907]);
// Glass, level 7 (640 crumbs): bought; refused (cooling down); refused at 481 and bought at
// 483, either side of its 8 s cooldown's end (the original's takes 481 updates, the port's
// 480).
const econGlass = econRun(7, [[2, 'glass', 0], [3, 'glass', 1], [481, 'glass', 1],
  [483, 'glass', 1]], [1, 2, 3, 481, 483]);
// Bomb, level 6 (600 crumbs): bought; refused (cooling down); refused at 1501 and bought at
// 1503, either side of its 25 s cooldown's end (the original's takes 1501 updates, the
// port's 1500).
const econBomb = econRun(6, [[2, 'bomb', 0], [3, 'bomb', 1], [1501, 'bomb', 1],
  [1503, 'bomb', 1]], [1, 2, 3, 1501, 1503]);

// The track pieces' costs and cooldowns and placing rules, bought in the first level that
// has each. Spring and ramps, level 5 (560 crumbs): a spring bought; a spring refused
// (cooling down); a left ramp bought in lane 1; a right ramp refused in lane 4 (no lane
// that way) and in lane 1 (within 44 of the left ramp), then bought in lane 2; a left ramp
// refused in lane 0 (no lane that way) once its 1 s is over, then bought in lane 3; a
// spring bought in lane 4 after its 2 s (121 updates in the original, 120 in the port).
const econSpring = econRun(5, [[2, 'spring', 0], [3, 'spring', 1], [4, 'rampL', 1],
  [5, 'rampR', 4], [6, 'rampR', 1], [7, 'rampR', 2], [66, 'rampL', 0], [67, 'rampL', 3],
  [125, 'spring', 4]], [1, 2, 3, 4, 5, 6, 7, 66, 67, 125]);
// Boost, level 7 (640 crumbs), and ring, level 8 (680): bought; refused (cooling down);
// bought again after the 2 s.
const econBoost = econRun(7, [[2, 'boost', 0], [3, 'boost', 1], [125, 'boost', 1]],
  [1, 2, 3, 125]);
const econRing = econRun(8, [[2, 'ring', 0], [3, 'ring', 1], [125, 'ring', 1]],
  [1, 2, 3, 125]);

// Each campaign level's start: crumbs, items, the glove and the Ant Eater; and the HP each
// campaign type spawns with there (spawnAnt in a fresh game of that level).
const CAMPAIGN_TYPES = ['basic', 'fast', 'tank', 'jumper', 'armored', 'spitter', 'red', 'swarm',
  'boss'];
// Then free play's and the tutorial's (the port's LEVEL_FREE and LEVEL_TUTOR records), with
// every type's HP: the mite, the digger and the Queen are free play's.
const ALL_TYPES = [...CAMPAIGN_TYPES, 'mite', 'digger', 'queen'];
function startOf(mode: string, index: number, types: string[]) {
  const game = createGame({ random: seededRandom() });
  startGame(game, mode, index);
  const s = game.state;
  const hp = Object.fromEntries(types.map((type) => {
    const g = createGame({ random: seededRandom() });
    startGame(g, mode, index);
    g.state.ants = []; // the tutorial's first steps spawn none, but be sure
    spawnAnt(g, type, 2);
    return [type, g.state.ants[0].health];
  }));
  return { mode, crumbs: s.crumbs, items: s.availableItems, glove: s.abilities.glove,
    eater: s.abilities.eater, hp };
}
const start = CAMPAIGN_LEVELS.map((_: unknown, index: number) =>
  startOf('campaign', index, CAMPAIGN_TYPES));
start.push(startOf('free', 0, ALL_TYPES), startOf('tutorial', 0, ALL_TYPES));

// Free play's schedule (buildFreePlaySchedule, which createGame runs from the fresh
// generator): from three seeds, every spawn's type and the update it comes on, found by
// adding up elapsed time as updateGame does.
const freeSched = [123456, 7, 20261213].map((seed) => {
  const game = createGame({ random: seededRandom(seed) });
  const queue = game.state.spawnQueue as [number, string][];
  const spawns: [number, string][] = [];
  let elapsed = 0;
  for (let tick = 1, k = 0; k < queue.length; tick++) {
    elapsed += STEP;
    for (; k < queue.length && queue[k][0] <= elapsed; k++) spawns.push([tick, queue[k][1]]);
  }
  return { seed, spawns };
});

console.log(
  JSON.stringify(
    {
      source: 'jonknibbs/PVZ-clone b7ae664, tools/golden.mts',
      step: '1/60 s',
      mode: 'campaign level 1, schedule and crumbs off, seed 123456',
      climb,
      climb_free: climbFree,
      drop,
      board,
      crumbs: { seed: crumbSeed, snaps: crumbs },
      sched,
      econ,
      econ_frost: econFrost,
      econ_twin: econTwin,
      econ_bomb: econBomb,
      econ_glass: econGlass,
      econ_spring: econSpring,
      econ_boost: econBoost,
      econ_ring: econRing,
      start,
      free_sched: freeSched,
    },
    null,
    1,
  ),
);
