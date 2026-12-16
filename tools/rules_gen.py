"""Generate src/rules.s (constants) and src/tables.s (lookup tables) from the original's numbers.

    python tools/rules_gen.py           # write both files
    python tools/rules_gen.py --check   # exit 1 if either file differs from what this makes

The original's numbers (jonknibbs/PVZ-clone at b7ae664) are written here once, in the
original's units, and converted with the formulas in docs/rules.md. Change a rule here and in
docs/rules.md together, then regenerate. Never edit the generated files by hand.
tables.s ends with the level intros' text and rows (INTRO_*, from LEVELS), in bank $23,
and EASE108 in bank $26.
"""

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RULES = ROOT / "src" / "rules.s"
TABLES = ROOT / "src" / "tables.s"

# ---- conversions (docs/rules.md, Units) ----
FPS = 60
S = 4 / 15          # along a lane
LANE = 15           # a lane's width in px: one touch grid column (docs/plan.md)
X = LANE / 100      # across a lane
BIAS = 32           # stored y = board y in port px + 32
ORIG_BOARD_Y = 110


def rnd(x: float) -> int:
    """Round half up, as Math.round does for positives (and as the doc means everywhere)."""
    return math.floor(x + 0.5)


def ticks(s: float) -> int:
    return rnd(s * FPS)


def d88(orig: float) -> int:
    """An along-lane distance, original px -> port px in 8.8."""
    return rnd(orig * S * 256)


def x88(orig: float) -> int:
    """An across-lane offset, original px -> port px in 8.8."""
    return rnd(orig * X * 256)


def y88(board_orig: float) -> int:
    """A board-local original y -> stored y in 8.8."""
    return rnd((board_orig * S + BIAS) * 256)


def v816(px_s: float) -> int:
    """A speed in original px/s -> port px per tick in 8.16 (0.16 for slow things)."""
    return rnd(px_s * S / FPS * 65536)


def v88(px_s: float) -> int:
    return rnd(px_s * S / FPS * 256)


def dpt(dps: float) -> int:
    """Damage per second -> 1/256 HP per tick."""
    return rnd(dps * 256 / FPS)


# ---- the original's numbers ----
ITEMS = [  # ITEM_ORDER: name, constant suffix, cost, cooldown s, hp, mass (None for pieces)
    ("gold", "GOLD", 50, 5, 100, 3),
    ("red", "SHOOTER", 100, 5, 100, 3),
    ("blue", "FROST", 175, 5, 100, 3),
    ("twin", "TWIN", 200, 5, 100, 5),
    ("steel", "STEEL", 50, 15, 900, 8),
    ("bomb", "BOMB", 150, 25, 1, 2),
    ("glass", "GLASS", 75, 8, 1, 4),
    ("spring", "SPRING", 75, 2, None, None),
    ("rampL", "RAMP_L", 25, 1, None, None),
    ("rampR", "RAMP_R", 25, 1, None, None),
    ("boost", "BOOST", 60, 2, None, None),
    ("ring", "RING", 100, 2, None, None),
]
ITEM_INDEX = {key: i for i, (key, *_rest) in enumerate(ITEMS)}

ANT_SPEED_SCALE = 0.8
CAMPAIGN_SPEED = 1.25
ANTS = [  # type id order: name, suffix, hp, armor, speed px/s (before 0.8), dps, size, pack, campaign?
    ("basic", "BASIC", 100, 0, 9, 20, 1.0, 1, True),
    ("fast", "FAST", 60, 0, 18, 15, 0.8, 1, True),
    ("tank", "TANK", 350, 0, 6, 25, 1.3, 1, True),
    ("jumper", "JUMPER", 80, 0, 11, 18, 0.9, 1, True),
    ("armored", "ARMORED", 150, 150, 7, 22, 1.1, 1, True),
    ("spitter", "SPITTER", 90, 0, 8, 15, 1.0, 1, True),
    ("red", "RED", 600, 0, 3.5, 90, 1.7, 1, True),
    ("swarm", "SWARM", 30, 0, 14, 8, 0.55, 5, True),
    ("mite", "MITE", 14, 0, 26, 5, 0.38, 9, False),
    ("digger", "DIGGER", 110, 0, 10, 20, 1.0, 1, False),
    ("boss", "BOSS", 1500, 0, 4, 60, 1.8, 1, True),
    ("queen", "QUEEN", 6000, 0, 3, 70, None, 1, False),
]
ANT_INDEX = {key: i for i, (key, *_rest) in enumerate(ANTS)}

HILL = 550                       # board-local: exit (540) + 10
EMERGE_S, EMERGE_Q_S = 0.95, 1.8

# The Ant Eater is off for now (the user's choice, 2026-12-16: with marbles bouncing back up,
# it isn't needed): no level and not free play unlock it, and level 3's intro leaves it out.
# Its code stays; True brings it back as the original has it.
EATER_ON = False

# Campaign (definitions.ts): new items, new ants, glove, eater, boss, per level.
LEVELS = [
    ("Garden Gate", ["red"], ["basic"], True, False, False),
    ("Crumb Collector", ["gold"], ["fast"], False, False, False),
    ("Iron Wall", ["steel"], ["tank"], False, True, False),
    ("Cold Snap", ["blue"], ["jumper"], False, False, False),
    ("Track Day", ["rampL", "rampR", "spring"], ["swarm"], False, False, False),
    ("Boom Town", ["bomb"], ["armored"], False, False, False),
    ("Shatter", ["glass", "boost"], ["spitter"], False, False, False),
    ("Double Trouble", ["twin", "ring"], ["red"], False, False, False),
    ("Full Swing", [], [], False, False, False),
    ("Queen's Court", [], ["boss"], False, False, True),
]
HEALTH = [0.55, 0.6, 0.7, 0.7, 0.75, 0.8, 0.95, 1.1, 1.25, 1.3]

# The intro screens (milestone 7.6): the original's words (definitions.ts ITEM_DEFINITIONS'
# names and descriptions, ANT_DESCRIPTIONS, LEVEL_DEFINITIONS' tips; menus.ts for the glove
# and the Ant Eater), cut to fit 200 px in the port's font (' ' to 'Z', no ';'): a name and
# cost of up to 28 characters, a line of up to 28 under it, a tip of two lines of 32.
INTRO_ITEMS = {  # key: name, line
    "gold": ("GOLD", "MAKES CRUMBS"),
    "red": ("SHOOTER", "SHOOTS"),
    "blue": ("FROST", "SLOWS ANTS"),
    "twin": ("TWIN", "SHOOTS X2"),
    "steel": ("STEEL", "TOUGH WALL, HEAVY DROP"),
    "bomb": ("BOMB", "EXPLODES ON CONTACT"),
    "glass": ("GLASS", "SHATTERS: SHARDS CUT ANTS"),
    "spring": ("SPRING", "BOUNCES MARBLES BACK UP"),
    "rampL": ("LEFT RAMP", "SLIDES MARBLES A LANE LEFT"),
    "rampR": ("RIGHT RAMP", "SLIDES MARBLES A LANE RIGHT"),
    "boost": ("BOOST", "SPEEDS MARBLES: HITS HARDER"),
    "ring": ("RING", "PASSING MARBLES EARN CRUMBS"),
    "glove": ("GLOVE", "PICKS UP AND MOVES MARBLES"),
    "eater": ("ANT EATER", "SWEEPS THE MAZE CLEAN"),
}
INTRO_ANTS = {
    "basic": ("WORKER ANT", "CHEWS ANYTHING IN ITS WAY"),
    "fast": ("SPRINTER", "QUICK BUT FRAGILE"),
    "tank": ("TANK ANT", "SLOW AND VERY TOUGH"),
    "jumper": ("HOPPER", "LEAPS THE FIRST MARBLE"),
    "swarm": ("SWARM", "ARRIVES IN PACKS OF FIVE"),
    "armored": ("ARMORED ANT", "ITS SHIELD SOAKS UP SHOTS"),
    "spitter": ("SPITTER", "SPITS POISON FROM AFAR"),
    "red": ("FIRE ANT", "HUGE, SLOW, DEVASTATING BITE"),
    "boss": ("THE QUEEN", "ENORMOUS. BRING EVERYTHING!"),
}
INTRO_TIPS = [
    ("TAP A LANE TO DROP A MARBLE.", "HIGHER DROPS HIT HARDER!"),
    ("GOLD MARBLES MAKE CRUMBS.", "TAP CRUMBS TO COLLECT THEM."),
    ("STEEL HITS HARD FROM HIGH UP.", "THE ANT EATER CLEARS THE MAZE.")
    if EATER_ON else ("STEEL HITS HARD FROM HIGH UP.", "TANK ANTS TAKE A LOT OF HITS."),
    ("FROST SLOWS ANTS. HOPPERS SKIP", "THE FIRST MARBLE THEY MEET."),
    ("TRACK PIECES STEER MARBLES.", "TAP A SPRING TO SET ITS POWER."),
    ("BOMBS BLOW UP ON CONTACT AND", "IGNORE ARMOR."),
    ("GLASS SHARDS CUT ANTS. BOOST", "MAKES MARBLES HIT HARDER."),
    ("RINGS PAY CRUMBS EACH TIME A", "MARBLE PASSES THROUGH."),
    ("EVERYTHING YOU HAVE LEARNED.", "BUILD A MACHINE!"),
    ("THE QUEEN IS COMING.", "HOLD THE LINE!"),
]

FREE_ROLLS = [  # game.ts buildFreePlaySchedule, in order: index >, chance, type
    (6, 0.30, "fast"), (15, 0.25, "tank"), (9, 0.20, "jumper"), (20, 0.20, "armored"),
    (25, 0.20, "spitter"), (12, 0.12, "swarm"), (8, 0.14, "mite"), (14, 0.18, "digger"),
    (18, 0.15, "red"),
]

SPRING_Y0, SPRING_Y1 = 36, 168   # stored-y range the spring table covers


def constants() -> list[tuple[str, int, str] | str]:
    """(name, value, comment) rows, and strings for section headings."""
    c: list = []

    def k(name, value, note=""):
        c.append((name, value, note))

    c.append("Time and board")
    k("TICKS_PER_S", FPS, "Timer1 ticks a second")
    k("LANES", 5)
    k("LANE_W", LANE, "px (original 100)")
    k("LANE_LEN", 144, "px (original 540)")
    k("Y_BIAS", BIAS, "stored y = board y + Y_BIAS")

    c.append("Lines, stored y in 8.8")
    for name, b in [("Y_CRUMB_SPAWN", -120), ("Y_EATER_END", -110), ("Y_LOSE", -5),
                    ("Y_DIG_TOP", -4), ("Y_CHUTE", 0), ("Y_DROP_MIN", 32), ("Y_DROP_MAX", 480),
                    ("Y_REST", 510), ("Y_EXIT", 540), ("Y_HILL", HILL), ("Y_BROOD_MAX", 580),
                    ("Y_SHOT_GONE", 590), ("Y_EATER_START", 660), ("Y_TUT_LAND", 243)]:
        k(name, y88(b), f"original board y {b}")

    c.append("Items, in bar order (ITEM_ORDER)")
    for i, (_, suf, *_r) in enumerate(ITEMS):
        k(f"IT_{suf}", i)
    k("N_ITEMS", len(ITEMS))
    k("N_MARBLES", 7, "items 0..6 are marbles, 7..11 track pieces")
    k("IT_GLOVE", len(ITEMS), "the bar's tools, after the items: no cost, a cooldown")
    k("IT_EATER", len(ITEMS) + 1)
    k("N_BAR_ITEMS", len(ITEMS) + 2, "items and tools (ITEM_COST, ITEM_CD)")
    for _, suf, cost, cd, hp, mass in ITEMS:
        k(f"COST_{suf}", cost)
        k(f"CD_{suf}", ticks(cd), f"{cd} s")
        if hp is not None:
            k(f"HP_{suf}", hp)
            k(f"MASS_{suf}", mass)

    c.append("Marble movement: speeds 8.16 px per tick, distances 8.8 px")
    k("V_ROLL", v816(75), "75 px/s")
    k("GRAVITY", rnd(500 * S / FPS / FPS * 65536), "500 px/s/s, added each tick")
    k("V_MAX", v816(420), "420 px/s")
    k("V_BOOST", v816(720), "720 px/s")
    k("V_BOUNCE", bounce_v(), "the port's: up from Y_REST to Y_DROP_MIN")
    k("D_CONTACT", d88(46))
    k("D_SPACING", d88(54))
    k("T_SLIDE", ticks(0.35), "0.35 s across one lane")
    k("V_SLIDE", rnd(LANE / ticks(0.35) * 256), "8.8 px per tick across")

    c.append("Drop damage = round(mass x d x NUM / DEN), d = fall distance in port px")
    k("DROP_NUM", 3)
    k("DROP_DEN", 80)
    k("DROP_BOOST_NUM", 9)
    k("DROP_BOOST_DEN", 160)

    c.append("Marble abilities")
    k("T_FIRE", ticks(1.4), "1.4 s")
    k("T_TWIN2", ticks(0.16), "0.16 s")
    k("V_SHOT", v88(300), "8.8 px per tick, 300 px/s")
    k("D_SHOT_START", d88(24))
    k("D_SHOT_HIT", d88(18))
    k("D_SHOT_HIT_Q", d88(30))
    k("DMG_SHOT", 25)
    k("DMG_FROST", 20)
    k("DMG_SHOT_ARMOR", rnd(25 * 0.6), "x0.6 off armor")
    k("DMG_FROST_ARMOR", rnd(20 * 0.6))
    k("T_SLOW", ticks(3), "3 s at half speed")
    k("T_FLASH", ticks(0.1), "0.1 s: an ant flashes when hit")
    k("T_GOLD", ticks(10), "10 s")
    k("D_GOLD_FALL", (25 * v816(60)) >> 8, "25 ticks of V_GOLD_CRUMB, rounded down: it lands on the 25th, as the original does")
    k("V_GOLD_CRUMB", v816(60), "0.16 px per tick, 60 px/s")
    k("T_FUSE", ticks(0.8), "0.8 s, only while touching an ant")
    k("D_BOMB_Y", d88(130), "and lanes within 1")
    k("DMG_QUEEN_BOMB", 500)
    k("SHARDS", 8)
    k("SHARD_DX", x88(40), "8.8, spread x within +-")
    k("SHARD_DY0", y88(-15) - y88(0), "8.8, spread y from")
    k("SHARD_DY1", d88(35), "8.8, to")
    k("SHARD_RX", x88(22), "8.8")
    k("SHARD_RY", d88(22), "8.8")
    k("DPT_SHARD", dpt(14), "14 HP/s")
    k("T_SHARD", ticks(30), "30 s")
    k("SHARD_WEAR", 90, "HP dealt before it wears out")
    k("DPT_POISON", dpt(7), "7 HP/s")

    c.append("Track pieces")
    k("D_TRIGGER", d88(16))
    k("D_REARM", d88(40))
    k("D_PIECE_GAP", d88(44))
    k("D_BOOST_BONUS", d88(250), "8.8 px added to fall distance")
    k("RING_PAY", 2)
    k("SPRING_Y0", SPRING_Y0, "SPRING_V covers stored y SPRING_Y0..SPRING_Y1")
    k("SPRING_Y1", SPRING_Y1)
    k("SPRING_N", SPRING_Y1 - SPRING_Y0 + 1)

    c.append("Ants: type ids, HP, speeds 0.16 px per tick, damage 1/256 HP per tick")
    for i, (_, suf, *_r) in enumerate(ANTS):
        k(f"AT_{suf}", i)
    k("N_ANT_TYPES", len(ANTS))
    for _, suf, hp, armor, spd, dps, size, pack, camp in ANTS:
        k(f"HP_A_{suf}", hp)
        k(f"SPD_{suf}", v816(spd * ANT_SPEED_SCALE), f"{spd} px/s x0.8")
        if camp:
            k(f"SPDC_{suf}", v816(spd * ANT_SPEED_SCALE * CAMPAIGN_SPEED), "campaign, x1.25")
        k(f"DPT_{suf}", dpt(dps), f"{dps} HP/s")
        k(f"PACK_{suf}", pack)
    k("ARMOR_ARMORED", 150)

    c.append("Emerging")
    k("T_EMERGE", ticks(EMERGE_S), "0.95 s")
    k("T_EMERGE_Q", ticks(EMERGE_Q_S), "1.8 s")
    k("T_PACK", ticks(0.22), "0.22 s between pack members")
    k("T_PACK_5", rnd(0.22 * 60 * 5), "the gap in fifths of a tick (13.2 t)")
    k("PACK_DX2", x88(10), "8.8, packs of 2..5: +-")
    k("PACK_DX3", x88(16), "8.8, packs of 6+: -, 0, +")

    c.append("Special ants")
    k("D_JUMP", d88(54 * 1.6))
    k("T_JUMP", ticks(0.6))
    k("D_DIG", d88(170))
    k("T_DIG", ticks(1.4))
    k("DIGS", 2)
    k("D_SPIT", d88(210))
    k("DMG_SPIT", 12)
    k("T_POISON", ticks(4))
    k("T_SPIT", ticks(2))
    k("T_SPIT_FIRST", ticks(1), "plus 1 + rand x T_SPIT_FIRST")
    k("D_QUEEN_LEN", d88(170))
    k("BROOD", 3)
    k("T_BROOD", ticks(5))
    k("ANTS_MAX", 45)
    k("D_BROOD_OFF", d88(170 * 0.7), "8.8 below the Queen")
    k("D_BROOD_JIT", d88(30), "8.8, plus rand x this")
    k("BROOD_DX", x88(15), "8.8, x within +-")

    c.append("Economy")
    k("CRUMBS_FREE", 150)
    k("CRUMBS_TUTORIAL", 300)
    k("T_CRUMB_FIRST", ticks(4) + 1, "4 s: the original's float count passes 0 a tick late")
    k("T_CRUMB", ticks(7) + 1, "free play, plus rand x T_CRUMB_RAND: ceil(60 x s)")
    k("T_CRUMB_RAND", ticks(3))
    k("T_CRUMB_C", ticks(3.5) + 1, "campaign, plus rand x T_CRUMB_C_RAND: ceil(60 x s)")
    k("T_CRUMB_C_RAND", ticks(1.5))
    k("CRUMB_VALUE", 25)
    k("T_CRUMB_LIFE", ticks(10))
    k("V_CRUMB", v816(40), "0.16 px per tick, 40 px/s")
    k("Y_CRUMB_LAND", y88(60), "stored y 8.8, plus rand x D_CRUMB_LAND")
    k("D_CRUMB_LAND", d88(540 * 0.8))
    k("X_CRUMB", x88(30), "8.8 from the board's left, plus rand x D_CRUMB_X")
    k("D_CRUMB_X", x88(440))

    c.append("Glove and Ant Eater")
    k("T_GLOVE", ticks(8))
    k("D_GLOVE_MARBLE", d88(34))
    k("D_GLOVE_PIECE", d88(24))
    k("T_EATER_FIRST", ticks(20))
    k("T_EATER", ticks(90))
    k("V_EATER", v88(230), "8.8 px per tick, 230 px/s")
    k("D_EATER_REACH", d88(70))
    k("DMG_QUEEN_EATER", 1200)

    c.append("Taps")
    k("D_TAP_SPRING", d88(24))

    c.append("Wave schedules")
    k("FREE_ANTS", 60)
    k("FREE_EXTRA_EVERY", 20, "ants 20, 40: FREE_EXTRA basic more (in FREE_SCHEDULE)")
    k("FREE_EXTRA", 4)
    k("T_FREE_EXTRA", ticks(0.8), "apart")
    k("FREE_ROLL_N", len(FREE_ROLLS))
    k("T_CAMPAIGN_FIRST", ticks(5))
    k("T_BOSS_AFTER", ticks(4))
    k("CAMPAIGN_LEVELS", len(LEVELS))
    k("POOL_MAX", 10, "longest weighted pool (CAMPAIGN_POOL stride is POOL_MAX + 1)")
    k("LV_GLOVE", 1, "CAMPAIGN flags")
    k("LV_EATER", 2)
    k("LV_BOSS", 4)
    k("LV_FREE", 8, "free play: SPD_* speeds, T_CRUMB, the free schedule")
    k("LV_TUTOR", 16, "the tutorial: no schedule, no falling crumbs")
    k("TUT_LANE", 2, "the tutorial's ant, and its crumb (the third lane)")
    k("V_TUT_CRUMB", v816(120), "0.16 px per tick, 120 px/s: the tutorial's crumb, from Y_CHUTE")
    k("LEVEL_FREE", len(LEVELS) + 1, "free play's record in CAMPAIGN and CAMPAIGN_HP")
    k("LEVEL_TUTOR", len(LEVELS) + 2, "the tutorial's")
    k("FREE_N", len(free_schedule()), "entries in FREE_SCHEDULE: ants, extras, the Queen")

    c.append("Random numbers: seed = seed x RNG_MUL + RNG_ADD (mod 2^32)")
    k("RNG_MUL", 1664525)
    k("RNG_ADD", 1013904223)
    k("RNG_TEST_SEED", 123456)
    return c


def ease(n: int) -> list[int]:
    """Smoothstep fractions (0.16) after k = 1..n-1 ticks of an n-tick emergence."""
    out = []
    for kk in range(1, n):
        p = kk / n
        out.append(rnd(p * p * (3 - 2 * p) * 65536))
    return out


def bounce_v() -> int:
    """The port's own bounce (docs/rules.md, where the port differs): the least speed, 8.16 px
    a tick, that carries a marble from Y_REST up to Y_DROP_MIN, stepped as the cart steps it
    (vy += GRAVITY, then y += vy, in 8.16)."""
    g = rnd(500 * S / FPS / FPS * 65536)
    rest, top = y88(510) << 8, y88(32) << 8
    def apex(v: int) -> int:
        y, vy = rest, -v
        while True:
            vy += g
            if vy >= 0:
                return y
            y += vy
    v = 0
    while apex(v) > top:
        v += 1
    return v


def spring_v(strength: int, y: int) -> int:
    """|vy| in 8.16 px per tick for a marble at stored y meeting a spring of this strength."""
    board = (y - BIAS) / S                       # original board-local y
    h = max(40, max(60, board - 32 + 10) * strength / 4)   # original px (marbles.ts)
    v = math.sqrt(2 * 500 * h)                   # original px/s
    return v816(v)


def free_schedule() -> list[int]:
    """Every free-play spawn in order (game.ts buildFreePlaySchedule): the 60 ants, with
    ants 20 and 40 each followed by 4 extra basic ants (bit 15 set: no type roll), then the
    Queen. Each time is the tick before the update the original spawns it on: the first
    whose elapsed time, added up 1/60 s at a time in floats as updateGame does, reaches it
    (so 37.88 s, 2272.8 ticks, spawns on update 2273: stored 2272)."""
    t, times = 20.0, []
    for i in range(60):
        t += max(2.2, 9 - i * 0.12)
        times.append((t, 0))
        if i > 0 and i % 20 == 0:
            times += [(t + k * 0.8, 0x8000) for k in range(4)]
    times.append((t + 10, 0))
    out, elapsed, tick = [], 0.0, 0
    for when, flag in times:
        while not when <= elapsed:
            tick += 1
            elapsed += 1 / 60
        out.append((tick - 1) | flag)
    return out


def campaign() -> list[dict]:
    levels, items, pool = [], [], []
    glove = eater = False
    for i, (name, new_items, new_ants, g, e, boss) in enumerate(LEVELS):
        items += new_items
        pool += new_ants
        glove, eater = glove or g, eater or (e and EATER_ON)
        gap = max(2.6, 4.2 - i * 0.18)
        end = 26 + i * 1.5
        total = math.floor((end - 5) / gap)
        new = [a for a in new_ants if a != "boss"]
        weighted = []
        for a in pool:
            if a != "boss":
                weighted += [ANT_INDEX[a]] * (3 if a in new else 1)
        levels.append(dict(
            name=name, crumbs=400 + 40 * i, end=ticks(end), gap80=rnd(gap * 0.8 * FPS * 256),
            gap40=rnd(gap * 0.4 * FPS * 256), total=total,
            forced=math.ceil(total * 0.35 - 1e-9), new=ANT_INDEX[new[0]] if new else 0xFF,
            flags=(1 if glove else 0) | (2 if eater else 0) | (4 if boss else 0),
            items=sum(1 << ITEM_INDEX[it] for it in items), pool=weighted))
        assert len(new) <= 1, "the forcing rule here assumes one new type a level"
    return levels


HEADER = ";; Generated by tools/rules_gen.py from the original's numbers. Do not edit: change\n" \
         ";; the script and docs/rules.md together, then run `python tools/rules_gen.py`.\n"


def rules_s() -> str:
    lines = [HEADER, ";; Every game constant, converted as docs/rules.md says. Emits no bytes.\n"]
    for row in constants():
        if isinstance(row, str):
            lines.append(f"\n;; {row}\n")
            continue
        name, value, note = row
        # Decimal: the assembler reads a 2-hex-digit value as a register-file address.
        if value > 255 and not name.startswith(("COST_", "CD_", "HP_", "T_", "DMG_", "CRUMBS_")):
            note = f"${value:X}" + (f", {note}" if note else "")
        line = f"{name:<18} = {value}"
        if note:
            line = f"{line:<36} ; {note}"
        lines.append(line.rstrip() + "\n")
    return "".join(lines)


def words(values, per=8) -> list[str]:
    return [f"        .dw " + ", ".join(f"${v:04X}" for v in values[i:i + per]) + "\n"
            for i in range(0, len(values), per)]


def bytes_(values, per=16) -> list[str]:
    return [f"        .db " + ", ".join(f"${v:02X}" for v in values[i:i + per]) + "\n"
            for i in range(0, len(values), per)]


def triples(values, per=6) -> list[str]:
    """Big-endian 3-byte values (8.16 and 16.8)."""
    out = []
    for i in range(0, len(values), per):
        parts = [f"${v >> 16 & 0xFF:02X}, ${v >> 8 & 0xFF:02X}, ${v & 0xFF:02X}"
                 for v in values[i:i + per]]
        out.append("        .db " + ", ".join(parts) + "\n")
    return out


def tables_s() -> str:
    o = [HEADER, ";; Lookup tables. Include inside one 8 KiB window: the check at the end fails\n",
         ";; the build if they cross a window boundary. Words are big-endian.\n\n",
         "TABLES_START:\n"]

    def table(name, note, body):
        o.append(f"\n;; {note}\n{name}:\n")
        o.extend(body)

    marbles = [it for it in ITEMS if it[4] is not None]
    table("ITEM_COST", "crumbs, by item, then 0 for the glove and the Ant Eater",
          words([it[2] for it in ITEMS] + [0, 0]))
    table("ITEM_CD", "cooldown ticks, by item, then the glove's and the Ant Eater's",
          words([ticks(it[3]) for it in ITEMS] + [ticks(8), ticks(90)]))
    table("MARBLE_HP", "HP, by marble", words([it[4] for it in marbles]))
    table("MARBLE_MASS", "mass, by marble", bytes_([it[5] for it in marbles]))

    table("ANT_HP", "full HP, by ant type", words([a[2] for a in ANTS]))
    table("ANT_ARMOR", "armor, by ant type", words([a[3] for a in ANTS]))
    table("ANT_SPD", "free-play speed, 0.16 px per tick", words(
        [v816(a[4] * ANT_SPEED_SCALE) for a in ANTS]))
    table("ANT_SPDC", "campaign speed, 0.16 px per tick (0: free play only)", words(
        [v816(a[4] * ANT_SPEED_SCALE * CAMPAIGN_SPEED) if a[8] else 0 for a in ANTS]))
    table("ANT_DPT", "chewing, 1/256 HP per tick", words([dpt(a[5]) for a in ANTS]))
    table("ANT_PACK", "pack size", bytes_([a[7] for a in ANTS]))
    table("ANT_EMERGE_FROM", "emergence start, stored y 8.8", words(
        [y88(HILL + 30 * a[6]) if a[6] else y88(HILL + 75) for a in ANTS]))
    table("ANT_EMERGE_TO", "emergence end, stored y 8.8", words(
        [y88(HILL - 30 * a[6]) if a[6] else y88(HILL - 218) for a in ANTS]))

    n, nq = ticks(EMERGE_S), ticks(EMERGE_Q_S)
    table("EASE57", f"smoothstep 0.16 after ticks 1..{n - 1} of {n}; tick {n} is the end",
          words(ease(n)))
    nj = ticks(0.6)
    table("JUMP_EASE", f"a jump's progress, linear 0.16, after ticks 1..{nj - 1} of {nj}",
          words([rnd(kk / nj * 65536) for kk in range(1, nj)]))
    table("JUMP_ARC", f"whole px a jumper is drawn above its y, ticks 0..{nj - 1} into "
          "the jump (sin, 14 high)", bytes_([rnd(14 * S * math.sin(math.pi * kk / nj))
                                             for kk in range(nj)]))

    sv = [spring_v(s, y) for s in range(1, 5) for y in range(SPRING_Y0, SPRING_Y1 + 1)]
    table("SPRING_V", "spring launch |vy|, 8.16 px per tick, 3 bytes; index "
          "(strength - 1) x SPRING_N + (y - SPRING_Y0), y the integer stored y", triples(sv))

    fs = free_schedule()
    table("FREE_SCHEDULE", "free play's FREE_N spawns, in order: each comes on the first tick "
          "after this one (bits 0-14); bit 15: an extra basic ant (no type roll); the last is "
          "the Queen", words(fs))
    rolls = []
    for gt, p, t in FREE_ROLLS:
        rolls += [f"        .db {gt}, AT_{ANTS[ANT_INDEX[t]][1]}\n", f"        .dw {rnd(p * 65536)}\n"]
    table("FREE_ROLLS", "in order: if index > first byte and rand16 < word, the type becomes "
          "the second byte (4 bytes each)", rolls)

    cl = campaign()
    rec = []
    every = sum(1 << ITEM_INDEX[it[0]] for it in ITEMS)
    extra = [dict(name="Free play", crumbs=150, end=0, gap80=0, gap40=0, total=0, forced=0,
                  new=0xFF, flags=1 | (2 if EATER_ON else 0) | 8, items=every),
             dict(name="Tutorial", crumbs=300, end=0, gap80=0, gap40=0, total=0, forced=0,
                  new=0xFF, flags=16, items=1 << ITEM_INDEX["red"])]
    for lv in cl + extra:
        rec.append(f"        ; {lv['name']}: {lv['total']} planned ants\n")
        rec.append(f"        .dw {lv['crumbs']}, {lv['end']}, ${lv['gap80']:04X}, ${lv['gap40']:04X}\n")
        rec.append(f"        .db {lv['total']}, {lv['forced']}, ${lv['new']:02X}, {lv['flags']}\n")
        rec.append(f"        .dw ${lv['items']:04X}\n")
    table("CAMPAIGN", "14 bytes a level: crumbs, end tick, gap x0.8 and gap x0.4 in 1/256 "
          "tick; planned ants, forced from ant (0-based), new type ($FF none), flags "
          "(LV_*); unlocked items (bit = item). Then LEVEL_FREE's and LEVEL_TUTOR's", rec)
    pool = []
    for lv in cl:
        assert len(lv["pool"]) <= 10
        pool += bytes_([len(lv["pool"])] + lv["pool"] + [0] * (10 - len(lv["pool"])))
    table("CAMPAIGN_POOL", "per level: count, then type ids, new types three times "
          "(pick = rand x count)", pool)
    hp = []
    for i in range(len(LEVELS)):
        hp += [rnd(a[2] * HEALTH[i] * 256) if a[8] else 0 for a in ANTS[:11]]
    hp += [0] * 11                               # free play: full HP
    hp += [rnd(a[2] * HEALTH[0] * 256) for a in ANTS[:11]]   # the tutorial: level 1's
    # multiplier on every type (game.ts startGame)
    table("CAMPAIGN_HP", "16.8 HP, 3 bytes, 11 types (to AT_BOSS) a level (0: not in "
          "the campaign)", triples(hp, per=11))

    o.append("\nTABLES_END:\n")
    o.append("        .if (TABLES_START & $E000) != ((TABLES_END - 1) & $E000)\n"
             "        .error \"bank $21 (play.s code, then tables.s) is past 7FFF\"\n"
             "        .endif\n")
    o.append(intro_s())
    o.append("\n;; The Queen's emergence (play.s, queen_emerge), in bank $26 after its code\n"
             "        .bank $26\n        .org code26_top\n")
    table("EASE108", f"smoothstep 0.16 after ticks 1..{nq - 1} of {nq}", words(ease(nq)))
    o.append("EASE108_END:\n"
             "        .if EASE108_END > $8000\n"
             "        .error \"bank $26 (play.s code, then EASE108) is past 7FFF\"\n"
             "        .endif\n")
    return "".join(o)


SCREEN_W, CHAR_W = 200, 6
INTRO_ROW_BYTES = 12


def intro_s() -> str:
    """The intro screens' data, in bank $23 after game.s's code there (code23_end)."""
    o = ["\n;; The intro screens (game.s, draw_intro), in bank $23 after its code: INTRO_LEVELS\n"
         ";; points at each level's record: .dw its heading, its tip's two lines; .db their\n"
         ";; screen x (centred), the rows; then each row (what the level brings: its items,\n"
         ";; the glove, the Ant Eater, its ants, as the original's intro lists them),\n"
         f";; {INTRO_ROW_BYTES} bytes: .db the icon's sheet x, y, w, h, its screen x and y offset\n"
         ";; (centred on a 24 px column and the 16 px of text); .dw the cost (0: none), the\n"
         ";; name, the line under it.\n"
         "        .bank $23\n        .org code23_end\nINTRO_START:\nINTRO_LEVELS:\n"]
    names = [f"intro_{i + 1}" for i in range(len(LEVELS))]
    o.extend(f"        .dw {', '.join(names[i:i + 5])}\n" for i in range(0, len(names), 5))

    def centred(s: str, width: int) -> int:
        assert len(s) <= width, s
        return (SCREEN_W - len(s) * CHAR_W) // 2

    def asm_str(s: str) -> str:
        assert all(" " <= ch <= "Z" and ch not in '";%&=@' for ch in s), s
        return f'"{s}", 0'

    strings: dict[str, str] = {}

    def label(s: str) -> str:
        if s not in strings:
            strings[s] = f"is_{len(strings)}"
        return strings[s]

    def row(sprite: str, cost: str, name: str, line: str) -> str:
        assert len(name) + (len(cost) and 4) <= 28 and len(line) <= 28, (name, line)
        x = f"2 + (24 - {sprite}_W) / 2"
        dy = f"((32 - {sprite}_H) / 2 - 8) & $FF"
        return (f"        .db {sprite}_X, {sprite}_Y, {sprite}_W, {sprite}_H, {x}, {dy}\n"
                f"        .dw {cost or 0}, {label(name)}, {label(line)}\n")

    for i, (name, new_items, new_ants, g, e, boss) in enumerate(LEVELS):
        head = f"LEVEL {i + 1}: {name.upper()}"
        tip1, tip2 = INTRO_TIPS[i]
        rows = []
        for it in new_items:
            suf = ITEMS[ITEM_INDEX[it]][1]
            rows.append(row(f"I_{suf}", f"COST_{suf}", *INTRO_ITEMS[it]))
        if g:
            rows.append(row("I_GLOVE", "", *INTRO_ITEMS["glove"]))
        if e and EATER_ON:
            rows.append(row("I_EATER", "", *INTRO_ITEMS["eater"]))
        for a in new_ants:
            rows.append(row(f"A_{ANTS[ANT_INDEX[a]][1]}", "", *INTRO_ANTS[a]))
        assert len(rows) <= 4, "the intro has room for 4 rows"
        o.append(f"intro_{i + 1}:\n")
        o.append(f"        .dw {label(head)}, {label(tip1)}, {label(tip2)}\n")
        o.append(f"        .db {centred(head, 32)}, {centred(tip1, 32)}, {centred(tip2, 32)}, "
                 f"{len(rows)}\n")
        o.extend(rows)
    for s, lab in strings.items():
        o.append(f"{lab}: .db {asm_str(s)}\n")
    o.append("INTRO_END:\n"
             "        .if INTRO_END > $8000\n"
             "        .error \"bank $23 (game.s's code, then the intro's data) is past 7FFF\"\n"
             "        .endif\n")
    return "".join(o)


def main() -> int:
    want = {RULES: rules_s(), TABLES: tables_s()}
    if "--check" in sys.argv:
        stale = [p.name for p, text in want.items()
                 if not p.exists() or p.read_text(encoding="utf-8") != text]
        if stale:
            print(f"GEN  {', '.join(stale)} out of date: run python tools/rules_gen.py")
            return 1
        return 0
    for p, text in want.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
