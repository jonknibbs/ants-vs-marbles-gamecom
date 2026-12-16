"""Compare the port with the original's 60 Hz trace (tests/fixtures/golden-60hz.json, made by
tools/golden.mts; docs/rules.md, "Golden traces").

    python tools/golden.py            # every run: one line per difference, then a total
    python tools/golden.py drop_red   # the runs named

For each run it writes a test cart (out/golden/NAME.s) whose script sets up what the
original's run did and takes an OP_SNAP after each snapshot tick, runs it once on the open
BIOS, reads snaps[] and compares field by field after converting the original's units
(positions in original px, speeds in px/s, timers in s). Tolerances: positions to a pixel,
ant HP exact, crumbs exact but landing y (0.005 px),
marble HP to one tick's chewing (the port's stops at 0)
plus, for each tick run, the chewing ant's rounding (its DPS / 60 against the port's
DPT_* in 1/256 HP, 0.0013 HP a tick for the basic ant) and a tenth more, which adds up over
a long chew such as Steel's; slow timers exact; a marble's poison and, in board runs, each
ant's spit timer to a tick (the original's float timers often take a tick more: a spit gap
is 121 there, 120 here). Board runs start the generator, before their setup, where the
original's run did (seed0), so that their ants draw the same first spit times. Prints
nothing for a run that matches.

Every snapshot also compares the Ant Eater's y (0 in the port when it is not out) and the
glove's and Ant Eater's cooldowns, exactly in ticks. A board run with calls ([tick, 'eater'])
makes the Ant Eater ready (OP_COOL) and calls it through the player's path (OP_BUY, the tick
before).

The sched runs build a campaign level's schedule from the original's seed (OP_SEED, OP_SCHED)
and compare sched[] once every ant has come: each spawn's tick, type and lane, exactly (a
tick early allowed only where the original's time is less than SCHED_NEAR past a whole tick), and
sched_done set. The start run compares every level's CAMPAIGN record and CAMPAIGN_HP row.

The econ runs buy through the player's path (OP_BUY, the tick before the original's
placeItem): econ in level 3, and econ_<marble> in the first level that has each new marble. Each
compares the crumbs and every cooldown (round(s x 60): the original's float residue tick is
not counted) as well as the board. The start check compares
each level's starting crumbs, items, glove and Ant Eater with the CAMPAIGN records in
src/tables.s (no cart).
"""
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from common import EMULATOR, GC_CLI, build, symbols, tools_ok
from rules_gen import EATER_ON

ROOT = Path(__file__).resolve().parent.parent
TRACE = ROOT / "tests" / "fixtures" / "golden-60hz.json"
OUT = ROOT / "out" / "golden"

AS, MS, SS, DRS, SHS = 26, 26, 4, 12, 9        # game.s: record sizes
SNAP_ANTS, SNAP_DROPS, SNAP_SHARDS = 2, 4, 2    # game.s: what OP_SNAP copies
SNAP_SLOTS = 4                                  # game.s: snapshots a run (more: run again)
SCS = 4                                         # game.s: a schedule record
# The port sums spawn times in 16.8 ticks (1/256-tick gaps, the random part truncated); in
# levels 1 to 10 they are at most 0.036 tick off the original's floats, so a spawn the
# original times this little past a whole tick may come a tick early (docs/rules.md).
SCHED_NEAR = 0.04
N_ITEMS = 12                                    # rules.s
N_BAR_ITEMS = 14                                # rules.s: the items, then IT_GLOVE, IT_EATER
IT_GLOVE, IT_EATER = 12, 13
SNAP_SIZE = (2 + SNAP_ANTS * AS + MS + 2 * SS + 1 + SNAP_DROPS * DRS + 2 + 2 * N_BAR_ITEMS
             + 1 + SNAP_SHARDS * SHS + 2)
BOARD_X = 47                                    # game.s: the chute's first column
ANT_TYPE = {"basic": "AT_BASIC", "fast": "AT_FAST", "tank": "AT_TANK", "jumper": "AT_JUMPER",
            "armored": "AT_ARMORED", "spitter": "AT_SPITTER", "red": "AT_RED",
            "swarm": "AT_SWARM", "mite": "AT_MITE", "digger": "AT_DIGGER", "boss": "AT_BOSS",
            "queen": "AT_QUEEN"}
ITEM = {"gold": "IT_GOLD", "red": "IT_SHOOTER", "blue": "IT_FROST", "twin": "IT_TWIN",
        "steel": "IT_STEEL", "bomb": "IT_BOMB", "glass": "IT_GLASS", "spring": "IT_SPRING",
        "rampL": "IT_RAMP_L", "rampR": "IT_RAMP_R", "boost": "IT_BOOST", "ring": "IT_RING",
        "eater": "IT_EATER"}
PIECES = {"spring", "rampL", "rampR", "boost", "ring"}
AT_INDEX = {"basic": 0, "fast": 1, "tank": 2, "jumper": 3, "armored": 4, "spitter": 5,
            "red": 6, "swarm": 7, "mite": 8, "digger": 9, "boss": 10, "queen": 11}
LEVEL_FREE = 11                                 # rules.s: free play's CAMPAIGN record
IT_INDEX = {"gold": 0, "red": 1, "blue": 2, "twin": 3, "steel": 4, "bomb": 5, "glass": 6,
            "spring": 7, "rampL": 8, "rampR": 9, "boost": 10, "ring": 11}
LV_GLOVE, LV_EATER = 1, 2                     # rules.s: CAMPAIGN flags
DPS = {"basic": 20, "fast": 15, "tank": 25, "jumper": 18, "armored": 22, "spitter": 15,
       "red": 90, "swarm": 8, "mite": 5, "digger": 20, "boss": 60,
       "queen": 70}                             # the original's damagePerSecond


def bite_drift(ant_type: str) -> float:
    """HP a tick between the original's bite and the port's DPT_* (rounded to 1/256)."""
    exact = DPS[ant_type] / 60
    return abs(round(exact * 256) / 256 - exact)

# The port's setup for each kind of run (tools/golden.mts says what the original's does).
CRUMBS_OFF = "        .dw 1\n        .db OP_CRUMB_T, $FF, $FF, 0"   # the original's runs: none


def stored_y(y: int) -> int:
    """The port's stored y for an original y (docs/rules.md, Stored y), which must be whole."""
    if (y - 110) * 4 % 15:
        raise ValueError(f"original y {y} is not a whole stored y")
    return (y - 110) * 4 // 15 + 32


def seeded(seed: int) -> list[str]:
    """The generator's state as the original's run starts (after the setup's entries)."""
    return [f"        .dw 1\n        .db OP_SEED_H, {seed >> 24}, {(seed >> 16) & 255}, 0",
            f"        .dw 1\n        .db OP_SEED_L, {(seed >> 8) & 255}, {seed & 255}, 0"]


def setup(kind: str, what, seed: int = 0) -> list[str]:
    if kind == "climb":
        return [CRUMBS_OFF, f"        .dw 1\n        .db OP_ANT, {ANT_TYPE[what]}, 2, 0"]
    if kind == "drop":                       # ant at y 455 (stored 124), 3000 HP; item at 155 (44)
        what, _, target = what.partition("_")  # steel_armored: dropped on an armored ant
        return [CRUMBS_OFF,
                f"        .dw 1\n        .db OP_ANT, {ANT_TYPE[target or 'basic']}, 0, 124",
                "        .dw 1\n        .db OP_HP, 0, 3000 >> 8, 3000 & 255",
                f"        .dw 1\n        .db OP_MARBLE, {ITEM[what]}, 0, 44"] + seeded(seed)
    if kind == "sched":                      # the level-start seed, then the schedule
        return [CRUMBS_OFF] + seeded(seed) + ["        .dw 1\n        .db OP_SCHED, 0, 0, 0"]
    if kind == "free_sched":                 # the same in free play (LEVEL_FREE)
        return seeded(seed) + ["        .dw 1\n        .db OP_SCHED, 0, 0, 0"]
    if kind == "econ":                       # each buy the tick before the original's
        return [CRUMBS_OFF] + seeded(seed) + [
            f"        .dw {t - 1}\n        .db OP_BUY, {ITEM[item]}, {lane}, 44" for t, item, lane, _ in what]
    if kind == "board":                      # ants out of the hill, then items, at tick 1
        # (OP_MARBLE places a track piece too; OP_STR sets a spring's strength), then the
        # crumb count if the run sets it
        lines = [CRUMBS_OFF] + seeded(what["seed0"])
        if what.get("calls"):                # the Ant Eater ready; called the tick before
            lines.append("        .dw 1\n        .db OP_COOL, IT_EATER, 0, 0")
            lines += [f"        .dw {t - 1}\n        .db OP_BUY, {ITEM[tool]}, 0, 44"
                      for t, tool in what["calls"]]
        for k, (typ, lane, y, hp) in enumerate(what["ants"]):
            lines += [f"        .dw 1\n        .db OP_ANT, {ANT_TYPE[typ]}, {lane}, {stored_y(y) if y else 0}",
                      f"        .dw 1\n        .db OP_HP, {k}, {hp >> 8}, {hp & 255}"]
        pieces = 0
        for item, lane, y, *strength in what["items"]:
            lines.append(f"        .dw 1\n        .db OP_MARBLE, {ITEM[item]}, {lane}, {stored_y(y)}")
            if item in PIECES:
                if strength:
                    lines.append(f"        .dw 1\n        .db OP_STR, {pieces}, {strength[0]}, 0")
                pieces += 1
        if "crumbs" in what:
            c = what["crumbs"]
            lines.append(f"        .dw 1\n        .db OP_CRUMBS, {c >> 8}, {c & 255}, 0")
        return lines + seeded(seed)
    if kind == "crumbs":                     # the play-start seed; Gold alone in lane 4 at 155;
        # the cursor (the original has none) parked at lane 2, y 100, where it collects none
        return seeded(seed) + ["        .dw 1\n        .db OP_MARBLE, IT_GOLD, 4, 44",
                               "        .dw 1\n        .db OP_CURSOR, 2, 100, 0"]
    raise ValueError(kind)


def cart(name: str, kind: str, what, ticks: list[int], seed: int = 0,
         level: int = 1) -> Path:
    # In tick order, a tick's snapshot after its other entries (run_script stops at a snapshot)
    lines = [(int(e.split()[1]), 0, e) for e in setup(kind, what, seed)]
    lines += [(t, 1, f"        .dw {t}\n        .db OP_SNAP, 0, 0, 0") for t in ticks]
    lines = [e for _, _, e in sorted(lines, key=lambda e: e[:2])]
    lines += ["        .dw 30000\n        .db OP_END, 0, 0, 0"]
    src = OUT / f"{name}.s"
    src.write_text(
        f"; Generated by tools/golden.py: the port's side of the {name} trace.\n"
        f"TEST_STATE = 1\nTEST_LEVEL = {level}\nTEST_SCRIPT = 2\nDEV_CASH = 0\nTEST_SAVE = 0\n"
        + "".join(f'        .include "../../src/{f}"\n'
                  for f in ("rules.s", "sheet.s", "game.s", "play.s", "tables.s"))
        + "        .bank $22\n        .org $6000\ntest_script:\n" + "\n".join(lines) + "\n"
        "        .bank $24\n        .org $4000\nsheet:  .incbin \"../../src/sheet.bin\"\n")
    return src


def run(source: Path, frames: int,
        regions: tuple = (("snap_n", 1 + SNAP_SLOTS * SNAP_SIZE),)) -> list[bytes]:
    """Run frames, then read each (label, count) region of RAM."""
    built, err = build(source)
    if err:
        raise RuntimeError(err)
    syms = symbols(built)
    roms = ["--roms", EMULATOR / "demo"]
    with tempfile.TemporaryDirectory() as tmp:
        state = Path(tmp) / "g.gcs"
        r = subprocess.run([GC_CLI, "run", "--cart", built, "--save-state", state, *roms,
                            "--frames", str(frames)], capture_output=True, text=True)
        if r.returncode:
            raise RuntimeError((r.stderr or r.stdout).strip())
        out = []
        for label, count in regions:
            r = subprocess.run([GC_CLI, "dump", "--region", "cpu", "--cart", built,
                                "--load-state", state, *roms, "--offset", f"{syms[label]:X}",
                                "--count", str(count), "-o", Path(tmp) / "b"],
                               capture_output=True, text=True)
            if r.returncode:
                raise RuntimeError((r.stderr or r.stdout).strip())
            out.append((Path(tmp) / "b").read_bytes())
        return out


def u(b: bytes, signed=False) -> int:
    return int.from_bytes(b, "big", signed=signed)


def port_y(orig_y: float) -> float:                   # absolute original y -> stored port px
    return (orig_y - 110) * 4 / 15 + 32


def decode(snap: bytes) -> dict:
    n_ants, n_marbles = snap[0], snap[1]
    ants = []
    for k in range(min(n_ants, SNAP_ANTS)):
        a = snap[2 + k * AS: 2 + (k + 1) * AS]
        ants.append({"type": a[0], "lane": a[1], "x": u(a[2:4], True) / 256,
                     "y": u(a[4:7]) / 65536, "health": u(a[7:10]) / 256, "armor": a[10],
                     "emerging": bool(a[11] & 1), "slow": a[18], "spit": a[19]})
    m = snap[2 + SNAP_ANTS * AS: 2 + SNAP_ANTS * AS + MS]
    at = 2 + SNAP_ANTS * AS + MS + 2 * SS
    n_drops = snap[at]
    drops = []
    for k in range(min(n_drops, SNAP_DROPS)):
        d = snap[at + 1 + k * DRS: at + 1 + (k + 1) * DRS]
        drops.append({"x": d[0], "lane": d[1], "y": u(d[2:5]) / 65536, "targetY": u(d[5:8]) / 65536,
                      "life": u(d[10:12])})
    marbles = []
    if n_marbles:
        marbles.append({"type": m[0], "lane": m[1], "y": u(m[2:5]) / 65536,
                        "velocityY": u(m[5:8], True) / 65536, "health": u(m[8:11]) / 256,
                        "fallDistance": u(m[11:14]) / 256, "falling": bool(m[14] & 1),
                        "poison": m[19]})
    at += 1 + SNAP_DROPS * DRS
    crumbs = u(snap[at:at + 2])
    cooldowns = [u(snap[at + 2 + 2 * k: at + 4 + 2 * k]) for k in range(N_BAR_ITEMS)]
    at += 2 + 2 * N_BAR_ITEMS
    n_shards = snap[at]
    shards = []
    for k in range(min(n_shards, SNAP_SHARDS)):
        h = snap[at + 1 + k * SHS: at + 1 + (k + 1) * SHS]
        shards.append({"lane": h[0], "x": u(h[1:3], True) / 256, "y": u(h[3:5]) / 256,
                       "life": u(h[5:7]), "wear": u(h[7:9]) / 256})
    at += 1 + SNAP_SHARDS * SHS
    return {"n_ants": n_ants, "n_marbles": n_marbles, "ants": ants, "marbles": marbles,
            "n_drops": n_drops, "drops": drops, "crumbs": crumbs,
            "cooldowns": cooldowns, "n_shards": n_shards, "shards": shards,
            "eater_y": u(snap[at:at + 2]) / 256}


POISON_DRIFT = 30 / 256 - 7 / 60                # the port's DPT_POISON is this much more
SHARD_CUT = 14 / 60                             # the original's cut a tick (14 HP/s)
SHARD_CUTS = 386                                # its cuts before 90 HP of wear runs out
SHARD_DRIFT = 60 / 256 - SHARD_CUT              # the port's DPT_SHARD is this much more


def shard_cuts(orig: dict, gone: int) -> float:
    """Cuts the original's shards have made: from the wear of those left, and SHARD_CUTS for
    each of the gone ones."""
    return sum((90 - h["wear"]) / SHARD_CUT for h in orig.get("shards", [])) + gone * SHARD_CUTS


def compare(name: str, tick: str, orig: dict, port: dict, shards_gone: int = 0,
            spit: bool = False) -> list[str]:
    bad = []
    cut_drift = shard_cuts(orig, shards_gone) * SHARD_DRIFT * 1.1   # HP the port's cuts add
    # The port's ant y is on its pixel grid, so it may enter or leave a shard's reach a tick
    # off the original's: one cut a shard either way.
    cut_drift += (len(orig.get("shards", [])) + shards_gone) * SHARD_CUT

    def off(what, p, o, tol):
        if abs(p - o) > tol:
            bad.append(f"{name} t{tick} {what}: port {p:.3f}, original {o:.3f}")

    if port["n_ants"] != len(orig["ants"]):
        bad.append(f"{name} t{tick} ants: port {port['n_ants']}, original {len(orig['ants'])}")
    if port["n_marbles"] != len(orig["marbles"]):
        bad.append(f"{name} t{tick} marbles: port {port['n_marbles']}, original {len(orig['marbles'])}")
    for k, (o, p) in enumerate(zip(orig["ants"], port["ants"])):
        w = f"ant {k}"
        if p["type"] != AT_INDEX[o["type"]] or p["lane"] != o["lane"]:
            bad.append(f"{name} t{tick} {w} type/lane: port {p['type']}/{p['lane']}, original {o['type']}/{o['lane']}")
        centre = 200 + o["lane"] * 100 + 50
        off(f"{w} x", p["x"], (o["x"] - centre) * 0.15, 0.5)   # x LANE_W / 100
        off(f"{w} y", p["y"], port_y(o["y"]), 1.0)
        off(f"{w} HP", p["health"], o["health"], 0.01 + cut_drift)
        off(f"{w} armor", p["armor"], o["armor"], 0)
        # The port stores T_SLOW + 1 and counts down before its test: N is the original's
        # N - 1 ticks, and 0 and 1 both mean not slowed.
        o_slow = round(o["slow"] * 60)
        if (p["slow"] > 1 or o_slow) and p["slow"] != o_slow + 1:
            bad.append(f"{name} t{tick} {w} slow: port {p['slow']} (stored), original {o_slow} ticks")
        if p["emerging"] != o["emerging"]:
            bad.append(f"{name} t{tick} {w} emerging: port {p['emerging']}, original {o['emerging']}")
        # The Queen and her brood (swarms set to exactly 1 s) take no draw: the original's
        # 1 s, never used (only a spitter spits), is not kept.
        brood = o["type"] == "queen" or (o["type"] == "swarm" and o["spit"] == 1)
        if spit and not brood:                # A_SPIT: ticks to the spit, ceil of the original's
            off(f"{w} spit timer (ticks)", p["spit"], o["spit"] * 60, 1 + 1e-6)   # + float residue
    for k, (o, p) in enumerate(zip(orig["marbles"], port["marbles"])):
        w = f"marble {k}"
        if p["type"] != IT_INDEX[o["type"]] or p["lane"] != o["lane"]:
            bad.append(f"{name} t{tick} {w} type/lane: port {p['type']}/{p['lane']}, original {o['type']}/{o['lane']}")
        off(f"{w} y", p["y"], port_y(o["y"]), 1.0)
        off(f"{w} vy (px/tick)", p["velocityY"], o["velocityY"] * 4 / 15 / 60, 0.02)
        off(f"{w} fall distance", p["fallDistance"], o["fallDistance"] * 4 / 15, 1.0)
        drift = bite_drift(orig["ants"][0]["type"]) * 1.1 if orig["ants"] else 0
        # Poison: DPT_POISON is 30/256 HP a tick against the original's 7/60 (0.0005 more)
        drift += POISON_DRIFT * 1.1 if o["poison"] > 0 or p["poison"] else 0
        off(f"{w} HP", p["health"], max(o["health"], 0), 0.5 + drift * int(tick))
        off(f"{w} poison (ticks)", p["poison"], max(o["poison"] * 60, 0), 1 + 1e-6)
        if p["falling"] != o["falling"]:
            bad.append(f"{name} t{tick} {w} falling: port {p['falling']}, original {o['falling']}")
    if port["n_drops"] != len(orig["crumbs"]):
        bad.append(f"{name} t{tick} crumbs: port {port['n_drops']}, original {len(orig['crumbs'])}")
    for k, (o, p) in enumerate(zip(orig["crumbs"], port["drops"])):
        w = f"crumb {k}"
        off(f"{w} x", p["x"], BOARD_X + (o["x"] - 200) * 0.15, 1.0)   # whole px; x LANE_W / 100
        off(f"{w} y", p["y"], port_y(o["y"]), 0.05)
        # 0.005: rand uses the seed's top 16 bits (up to 0.0018 px over the 115 px
        # range), and Gold's D_GOLD_FALL is rounded down by 0.0026 px on purpose.
        off(f"{w} landing y", p["targetY"], port_y(o["targetY"]), 0.005)
        off(f"{w} life (ticks)", p["life"], round(o["life"] * 60), 0)
    o_shards = orig.get("shards", [])
    if port["n_shards"] != len(o_shards):
        bad.append(f"{name} t{tick} shards: port {port['n_shards']}, original {len(o_shards)}")
    for k, (o, p) in enumerate(zip(o_shards, port["shards"])):
        w = f"shard {k}"
        if p["lane"] != o["lane"]:
            bad.append(f"{name} t{tick} {w} lane: port {p['lane']}, original {o['lane']}")
        off(f"{w} x", p["x"], (o["x"] - (200 + o["lane"] * 100 + 50)) * 0.15, 0.01)
        off(f"{w} y", p["y"], port_y(o["y"]), 1.0)
        # T_SHARD is 1800; the original's float 30 s takes 1801 updates.
        off(f"{w} life (ticks)", p["life"], round(o["life"] * 60), 1)
        off(f"{w} wear", p["wear"], o["wear"], 0.01 + (90 - o["wear"]) / SHARD_CUT * SHARD_DRIFT * 1.1)
    # The Ant Eater, in every run: its y while it sweeps (0 in the port when it is not out),
    # and its cooldown and the glove's (T_EATER_FIRST counts down from each level's start).
    if orig["eater"] is None:
        if port["eater_y"]:
            bad.append(f"{name} t{tick} Ant Eater: port at {port['eater_y']:.3f}, original not out")
    else:
        off("Ant Eater y", port["eater_y"], port_y(orig["eater"]), 1.0)
    off("Ant Eater cooldown (ticks)", port["cooldowns"][IT_EATER], round(orig["eaterCooldown"] * 60), 0)
    off("glove cooldown (ticks)", port["cooldowns"][IT_GLOVE], round(orig["gloveCooldown"] * 60), 0)
    if "crumbCount" in orig:                  # the econ runs, and a board run that sets crumbs
        off("crumbs", port["crumbs"], orig["crumbCount"], 0)
    if "cooldowns" in orig:                   # the econ runs
        want = [round(o * 60) for o in orig["cooldowns"]]
        if port["cooldowns"][:N_ITEMS] != want:
            bad.append(f"{name} t{tick} cooldowns (ticks, IT_* order): port {port['cooldowns'][:N_ITEMS]},"
                       f" original {want}")
    return bad


def campaign_records() -> list[dict]:
    """Each CAMPAIGN record in src/tables.s: crumbs (its first .dw), flags (its .db's last)
    and items (the .dw after the .db), as tools/rules_gen.py writes them."""
    lines = (ROOT / "src" / "tables.s").read_text().splitlines()
    k = lines.index("CAMPAIGN:") + 1
    out = []
    while k < len(lines) and lines[k].strip().startswith(";"):
        dw, db, items = (lines[k + j].split(None, 1)[1] for j in (1, 2, 3))
        num = lambda v: int(v.strip().replace("$", "0x"), 0)
        out.append({"crumbs": num(dw.split(",")[0]), "flags": num(db.split(",")[-1]),
                    "items": num(items)})
        k += 4
    return out


def free_schedule() -> list[int]:
    """FREE_SCHEDULE in src/tables.s: every free-play spawn's time (bit 15: an extra)."""
    lines = (ROOT / "src" / "tables.s").read_text().splitlines()
    k = lines.index("FREE_SCHEDULE:") + 1
    out = []
    while k < len(lines) and lines[k].strip().startswith(".dw"):
        out += [int(v.strip().lstrip("$"), 16) for v in lines[k].split(None, 1)[1].split(",")]
        k += 1
    return out


def campaign_hp() -> list[list[float]]:
    """CAMPAIGN_HP in src/tables.s: a line a level, 16.8 HP in 3 bytes for each type to AT_BOSS."""
    lines = (ROOT / "src" / "tables.s").read_text().splitlines()
    k = lines.index("CAMPAIGN_HP:") + 1
    out = []
    while k < len(lines) and lines[k].strip().startswith(".db"):
        b = [int(v.strip().lstrip("$"), 16) for v in lines[k].split(None, 1)[1].split(",")]
        out.append([u(bytes(b[i:i + 3])) / 256 for i in range(0, len(b), 3)])
        k += 1
    return out


def full_hp() -> dict[str, int]:
    """Each type's full HP: HP_A_* in src/rules.s, which ant_hp gives where CAMPAIGN_HP is 0
    (and to the Queen, who has no column there)."""
    out = {}
    for line in (ROOT / "src" / "rules.s").read_text().splitlines():
        if line.startswith("HP_A_"):
            name, value = line.split(";")[0].split("=")
            out[name.strip()[5:].lower()] = int(value)
    return out


def start_differences(start: list[dict]) -> list[str]:
    """The campaign's levels, then free play's and the tutorial's records (LEVEL_FREE and
    LEVEL_TUTOR)."""
    bad = []
    hps = campaign_hp()
    full = full_hp()
    if len(hps) != len(start):
        return [f"start: port {len(hps)} levels of CAMPAIGN_HP, original {len(start)}"]
    for level, (o, p) in enumerate(zip(start, hps), 1):
        for type_, hp in o["hp"].items():     # 16.8 rounds to the nearest 1/256
            at = AT_INDEX[type_]
            port = p[at] if at < len(p) and p[at] else full[type_]
            if abs(port - hp) > 0.5 / 256:
                bad.append(f"start level {level} {type_} HP: port {port}, original {hp}")
    recs = campaign_records()
    if len(recs) != len(start):
        return [f"start: port {len(recs)} levels, original {len(start)}"]
    for level, (o, p) in enumerate(zip(start, recs), 1):
        mask = sum(1 << IT_INDEX[i] for i in o["items"])
        flags = LV_GLOVE * o["glove"] + LV_EATER * o["eater"] * EATER_ON  # off for now: rules_gen
        if (p["crumbs"], p["items"], p["flags"] & (LV_GLOVE | LV_EATER)) != (o["crumbs"], mask, flags):
            bad.append(f"start level {level} crumbs/items/flags: port {p['crumbs']}/${p['items']:04X}/"
                       f"{p['flags'] & 3}, original {o['crumbs']}/${mask:04X}/{flags}")
    return bad


def differences(want: set[str] = frozenset()) -> tuple[int, int, list[str]]:
    """Run the runs named in want (every run if empty): (runs, snapshots, differences)."""
    trace = json.loads(TRACE.read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    runs = checks = 0
    bad: list[str] = []
    runs_list = [(f"climb_{what}", "climb", what, snaps, 0, 1) for what, snaps in trace["climb"].items()]
    runs_list += [(f"climb_free_{what}", "climb", what, snaps, 0, LEVEL_FREE)
                  for what, snaps in trace["climb_free"].items()]
    runs_list += [(f"drop_{what}", "drop", what, d["snaps"], d["seed"], 1)
                  for what, d in trace["drop"].items()]
    runs_list += [(name, "board", b, b["snaps"], b["seed"], LEVEL_FREE if b.get("free") else 1)
                  for name, b in trace["board"].items()]
    runs_list.append(("crumbs_gold", "crumbs", "gold", trace["crumbs"]["snaps"],
                      trace["crumbs"]["seed"], 1))
    for key in (k for k in trace if k.startswith("econ")):   # econ (level 3), econ_frost, ...
        e = trace[key]
        runs_list.append((key, "econ", e["buys"], e["snaps"], e["seed"], e["level"]))
    # Every cart runs at once (each is its own build and emulator: subprocesses), then the
    # results are compared in order, so the output is the same as one after another.
    pool = ThreadPoolExecutor(max_workers=min(8, os.cpu_count() or 1))
    jobs = []
    for name, kind, what, snaps, seed, level in runs_list:
        if want and name not in want:
            continue
        all_ticks = sorted(int(t) for t in snaps)
        for c in range(0, len(all_ticks), SNAP_SLOTS):       # SNAP_SLOTS snapshots a cart run
            ticks = all_ticks[c:c + SNAP_SLOTS]
            part = name if c == 0 else f"{name}_{c // SNAP_SLOTS}"
            jobs.append(pool.submit(lambda part=part, kind=kind, what=what, ticks=ticks,
                                    seed=seed, level=level:
                                    run(cart(part, kind, what, ticks, seed, level), max(ticks) + 60)))
    jobs.reverse()                            # popped in submission order below
    for name, kind, what, snaps, seed, level in runs_list:
            if want and name not in want:
                continue
            all_ticks = sorted(int(t) for t in snaps)
            made, gone = 0, {}                # the original's shards: most seen, and gone by t
            for t in all_ticks:
                made = max(made, len(snaps[str(t)].get("shards", [])))
                gone[t] = made - len(snaps[str(t)].get("shards", []))
            runs += 1
            for c in range(0, len(all_ticks), SNAP_SLOTS):   # SNAP_SLOTS snapshots a cart run
                ticks = all_ticks[c:c + SNAP_SLOTS]
                part = name if c == 0 else f"{name}_{c // SNAP_SLOTS}"
                data, = jobs.pop().result()
                if data[0] != len(ticks):
                    bad.append(f"{part}: {data[0]} snapshots taken, {len(ticks)} wanted")
                    continue
                for i, t in enumerate(ticks):
                    port = decode(data[1 + i * SNAP_SIZE: 1 + (i + 1) * SNAP_SIZE])
                    checks += 1
                    bad += compare(name, str(t), snaps[str(t)], port, gone[t], kind == "board")
    for level, run_ in trace["sched"].items():
        name = f"sched_{level}"
        if want and name not in want:
            continue
        spawns = run_["spawns"]
        last = spawns[-1][0]
        src = cart(name, "sched", "", [], run_["seed"], int(level))
        head, table, done = run(src, last + 60, (("n_sched", 2), ("sched", len(spawns) * SCS),
                                                 ("sched_done", 1)))
        runs += 1
        checks += 1
        if head[0] != len(spawns) or head[1] != len(spawns) or done[0] != 1:
            bad.append(f"{name}: port scheduled {head[0]}, spawned {head[1]}, done {done[0]};"
                       f" original {len(spawns)}")
            continue
        for k, (tick, type_, lane, time) in enumerate(spawns):
            rec = table[k * SCS: (k + 1) * SCS]
            p = (u(rec[0:2]) + 1, rec[2], rec[3])      # it spawns the tick after SC_T
            o = (tick, AT_INDEX[type_], lane)
            near = 0 < time - int(time) < SCHED_NEAR and p[0] == tick - 1   # just past: early
            if p != o and not (near and p[1:] == o[1:]):
                bad.append(f"{name} spawn {k} tick/type/lane: port {p}, original {o}")
                break                           # the rest follow from the first
    for k, run_ in enumerate(trace["free_sched"]):
        name = f"free_sched_{k}"
        if want and name not in want:
            continue
        spawns = run_["spawns"]
        src = cart(name, "free_sched", "", [], run_["seed"], LEVEL_FREE)
        head, table = run(src, 60, (("n_sched", 1), ("sched", len(spawns))))
        times = free_schedule()
        runs += 1
        checks += 1
        if head[0] != len(spawns) or len(times) != len(spawns):
            bad.append(f"{name}: port {head[0]} spawns ({len(times)} times), original {len(spawns)}")
            continue
        for k2, ((tick, type_), t) in enumerate(zip(spawns, times)):
            p = ((t & 0x7FFF) + 1, table[k2])       # it spawns the tick after its time
            if p != (tick, AT_INDEX[type_]):
                bad.append(f"{name} spawn {k2} tick/type: port {p}, original {(tick, AT_INDEX[type_])}")
                break
    if not want or "start" in want:
        runs += 1
        checks += len(trace["start"])
        bad += start_differences(trace["start"])
    return runs, checks, bad


def main() -> int:
    tools_ok()
    runs, checks, bad = differences(set(sys.argv[1:]))
    for line in bad:
        print(line)
    print(f"golden: {runs} runs, {checks} snapshots, {len(bad)} differences")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
