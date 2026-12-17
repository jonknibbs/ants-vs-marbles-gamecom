"""Build the colour pack (a COMplete emulator `.gcpack`) from colour/colours.txt: the ramps,
which ramp each art/*.txt picture takes (placed by src/sheet.s) and which ramp each CPU
drawing routine takes (its .w0, .w1... labels in the cart's .sym).

    python tools/colour.py                # build the release cart, write its pack
    python tools/colour.py --check        # exit 1 if the pack is stale, or a screen in
                                          #   VIEWS is not wholly coloured
    python tools/colour.py --cart X.tgc -o X.gcpack   # a pack for another build (a test cart)
    python tools/colour.py --screenshots  # docs/screenshots/colour/*.png, from SHOTS (Pillow)

A pack names its cart by CRC, so it fits one build: write it again after any change to the
game (`check.py` runs --check). The emulator finds an installed pack by the cart's CRC
(<CRC>.gcpack in its colour-packs folder) or loads one with `gc-cli run --colour-pack`.
"""

import fnmatch
import re
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

from art import read as read_art
from common import EMULATOR, GAME_CART, GAME_SOURCE, GC_CLI, ROOT, build, source_path, tools_ok

SPEC = ROOT / "colour" / "colours.txt"
PACK = ROOT / "colour" / "Ants vs Marbles (2026) (Homebrew).gcpack"
SHEET_S = ROOT / "src" / "sheet.s"
NAME = "Ants vs Marbles"
SHADES = "o123"          # the art's shades, lightest first
BACKGROUND = "ground"    # the ramp of '.' pixels (shade 0 too): an opaque blit draws them as
                         #   the cleared screen
STRIDE = 64              # bytes in a sheet line (a screen column, 256 px)

# Screens the check colours: (entry file, frames, gc-cli input). Each must come out wholly
# coloured, so a picture or a drawing routine left out of colours.txt shows up here.
VIEWS = [
    ("src/main.s", 30, []),                                         # the title
    ("src/main.s", 55, ["--press", "40:a:3"]),                      # the level menu
    ("src/main.s", 75, ["--press", "40:a:3", "--press", "60:a:3"]),  # a how-to-play card
    ("tests/carts/crowd-mix.s", 300, []),                           # a full board
    ("tests/carts/queen.s", 30, []),                                # the Queen and her bar
    ("tests/carts/track-glove.s", 20, []),                          # track pieces
    ("tests/carts/play.s", 100, ["--press", "60:pause:3"]),         # paused
    ("tests/carts/won.s", 30, []),                                  # YOU WIN!
    ("tests/carts/lose.s", 280, []),                                # GAME OVER
    ("tests/carts/colour-board.s", 100, []),                        # every marble, many ants
]


# The README's screenshots (colour/README.md): name -> the index of its view in VIEWS.
SHOTS = {"title": 0, "board": 9, "queen": 4, "items": 5, "won": 7, "lost": 8}
SHOT_DIR = ROOT / "docs" / "screenshots" / "colour"
SHOT_SCALE = 3


def fail(msg: str):
    sys.exit(f"{SPEC.name}: {msg}")


def hex_rgb(text: str, where: str) -> tuple[int, int, int]:
    if not re.fullmatch(r"[0-9A-Fa-f]{6}", text):
        fail(f"{where}: colours are 6 hex digits, not {text!r}")
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def read_spec():
    """The ramps (name -> 4 colours, lightest shade first, in file order), the art lines
    ([pattern, {shade: ramp}]) and the writers (routine -> ramp)."""
    ramps, arts, writers = {}, [], {}
    for n, line in enumerate(SPEC.read_text().splitlines(), 1):
        f = line.split("#", 1)[0].split()
        if not f:
            continue
        where = f"line {n}"
        if f[0] == "ramp" and len(f) == 6:
            ramps[f[1]] = [hex_rgb(c, where) for c in f[2:]]
        elif f[0] == "art" and len(f) >= 3:
            shades = dict.fromkeys(SHADES, f[2]) | {".": BACKGROUND}
            for o in f[3:]:
                m = re.fullmatch(r"([.o123])=(\S+)", o)
                if not m:
                    fail(f"{where}: want <shade>=<ramp> (shades . o 1 2 3), not {o!r}")
                shades[m[1]] = m[2]
            arts.append((f[1], shades))
        elif f[0] == "writer" and len(f) == 3:
            writers[f[1]] = f[2]
        else:
            fail(f"{where}: not a ramp, art or writer line: {line.strip()}")
    used = {r for _, s in arts for r in s.values()} | set(writers.values()) | {BACKGROUND}
    for r in sorted(used - ramps.keys()):
        fail(f"ramp {r} is used but not defined")
    if len(ramps) > 61:
        fail("a pack holds at most 61 ramps")
    return ramps, arts, writers


def ramp_char(i: int) -> str:
    """The pack's index for the i-th ramp (from 1): 1-9, A-Z, a-z."""
    return "123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"[i - 1]


def sym_offsets(cart: Path) -> dict[str, int]:
    """Each label of the cart's .sym with its offset in the cart file. A cart bank (from $20)
    is 8 KiB, mapped at an address its low 13 bits index."""
    out = {}
    for line in cart.with_suffix(".sym").read_text().splitlines():
        m = re.match(r"^([0-9A-Fa-f]{2}):([0-9A-Fa-f]{4})\s+(\S+)$", line.strip())
        if m and int(m[1], 16) >= 0x20:
            out[m[3]] = (int(m[1], 16) - 0x20) * 0x2000 + (int(m[2], 16) & 0x1FFF)
    return out


def sheet_places() -> dict[str, list[tuple[int, int]]]:
    """Each picture's frames as src/sheet.s placed them: (line, pixel) of each frame's top
    left, in frame order."""
    consts = dict(re.findall(r"^(\w+)\s*=\s*(\d+)", SHEET_S.read_text(), re.M))
    places = {}
    for path in sorted((ROOT / "art").glob("*.txt")):
        up = path.stem.upper()
        n = int(consts.get(f"{up}_FRAMES", 1))
        if n > 1:
            places[path.stem] = [(int(consts[f"{up}_{i}_X"]), int(consts[f"{up}_{i}_Y"]))
                                 for i in range(n)]
        else:
            places[path.stem] = [(int(consts[f"{up}_X"]), int(consts[f"{up}_Y"]))]
    return places


def make(cart: Path) -> str:
    ramps, arts, writers = read_spec()
    index = {name: i for i, name in enumerate(ramps, 1)}
    data = cart.read_bytes()
    syms = sym_offsets(cart)
    if "sheet" not in syms:
        sys.exit(f"{cart.name}: no `sheet` label in its .sym")
    sheet = syms["sheet"]

    out = ["gc-colour-pack 1", f"cart {zlib.crc32(data):08X} {len(data):X}", f"name {NAME}"]
    for name, (c0, c1, c2, c3) in ramps.items():
        # The pack's five colours go by LCD pen, darkest first. In the LCD mode the game
        # runs in (both BIOSes leave LCDC's grey bits at 3), shades 3, 2, 1 and 0 are pens
        # 0, 1, 2 and 4; pen 3 is not shown, so it repeats shade 1.
        pens = " ".join(",".join(map(str, c)) for c in (c3, c2, c1, c1, c0))
        out.append(f"ramp {ramp_char(index[name])} {name} {pens}")

    places = sheet_places()
    claimed = {}
    for pattern, shades in arts:
        names = fnmatch.filter(places, pattern)
        if not names:
            fail(f"art {pattern}: no such picture in art/")
        for name in names:
            claimed.setdefault(name, shades)      # the first line that names it wins
    missing = sorted(places.keys() - claimed.keys())
    if missing:
        fail(f"no art line for {', '.join(missing)}")
    for name in sorted(places):
        rows, frames = read_art(ROOT / "art" / f"{name}.txt")
        w, h = len(rows[0]), len(rows)
        if frames:
            w, h = map(int, frames[1:].split("x"))
        chars = {s: ramp_char(index[r]) for s, r in claimed[name].items()}
        for k, (line, pixel) in enumerate(places[name]):
            # A region's rows are sheet lines (the picture's columns), each `h` pixels long.
            start = sheet + line * STRIDE + pixel // 4
            out.append(f"region cart {start:06X}.{pixel % 4} {STRIDE} {h} {w}")
            for x in range(w):
                out.append("".join(chars[rows[y][k * w + x]] for y in range(h)))

    for routine, ramp in writers.items():
        labels = sorted(l for l in syms if re.fullmatch(rf"{re.escape(routine)}\.w\d+", l))
        if not labels:
            fail(f"writer {routine}: the cart has no {routine}.w0 label")
        for label in labels:
            out.append(f"writer cart {syms[label]:06X} {ramp_char(index[ramp])}")
    return "\n".join(out) + "\n"


def run_view(view, cart: Path, pack: Path, out: Path, flag: str) -> subprocess.CompletedProcess:
    """Run a view of VIEWS on `cart` with `pack`, writing `out` with gc-cli's `flag`."""
    _, frames, args = view
    return subprocess.run([GC_CLI, "run", "--cart", cart, "--roms", EMULATOR / "demo",
                           "--frames", str(frames), *args, "--colour-pack", pack, flag, out],
                          capture_output=True, text=True)


def screenshots(game_cart: Path) -> int:
    """Write SHOTS, each view's last frame in colour, SHOT_SCALE times its size."""
    from PIL import Image
    SHOT_DIR.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, k in SHOTS.items():
            source = source_path(VIEWS[k][0]).resolve()
            cart = game_cart
            if source != GAME_SOURCE.resolve():
                cart, err = build(source)
                if err:
                    print(err)
                    return 1
            pack = Path(tmp) / f"{source.stem}.gcpack"
            pack.write_text(make(cart))
            shot = Path(tmp) / f"{name}.png"
            r = run_view(VIEWS[k], cart, pack, shot, "--screenshot")
            if r.returncode != 0 or not shot.exists():
                print(f"{name}: {(r.stderr or r.stdout).strip()[:200]}")
                return 1
            im = Image.open(shot).convert("RGB")
            im.resize((im.width * SHOT_SCALE, im.height * SHOT_SCALE), Image.NEAREST) \
              .save(SHOT_DIR / f"{name}.png", optimize=True)
    return 0


def coverage(game_cart: Path) -> list[str]:
    """Run each of VIEWS with its own cart's pack (`game_cart`, built already, for
    src/main.s); the screens not wholly coloured, or with nothing drawn on the cleared
    screen (which a pack colours wholly too)."""
    bad, built = [], {}
    with tempfile.TemporaryDirectory() as tmp:
        game_pack = Path(tmp) / "main.gcpack"
        game_pack.write_text(make(game_cart))
        built[GAME_SOURCE.resolve()] = (game_cart, game_pack)
        for k, (src, frames, args) in enumerate(VIEWS):
            source = source_path(src).resolve()
            if source not in built:
                cart, err = build(source)
                if err:
                    return [err]
                pack = Path(tmp) / f"{source.stem}.gcpack"
                pack.write_text(make(cart))
                built[source] = (cart, pack)
            cart, pack = built[source]
            r = run_view(VIEWS[k], cart, pack, Path(tmp) / f"tags{k}.png", "--tags")
            m = re.search(r"colour coverage: ([\d.]+)% coloured", r.stdout)
            origins = [l.strip() for l in r.stdout.splitlines()
                       if re.match(r"^\s+\d+\s+(cart|kernel|internal)", l)][:4]
            if not m:
                bad.append(f"{src} frame {frames}: no coverage from gc-cli: "
                           f"{(r.stderr or r.stdout).strip()[:200]}")
            elif len(origins) < 2:
                bad.append(f"{src} frame {frames}: nothing drawn but the cleared screen")
            elif float(m[1]) < 100.0:
                bad.append(f"{src} frame {frames}: {m[1]}% coloured; most drawn by: "
                           + "; ".join(origins))
    return bad


def main() -> int:
    args = sys.argv[1:]
    tools_ok()
    if "--cart" in args:
        cart = Path(args[args.index("--cart") + 1])
        out = Path(args[args.index("-o") + 1]) if "-o" in args else cart.with_suffix(".gcpack")
    else:
        cart, err = build(GAME_SOURCE)
        if err:
            print(err)
            return 1
        out = PACK
    text = make(cart)
    if "--screenshots" in args:
        return screenshots(cart)
    if "--check" in args:
        problems = []
        if not out.exists() or out.read_text() != text:
            problems.append(f"stale: {out.relative_to(ROOT)}: run python tools/colour.py")
        problems += coverage(cart)
        for p in problems:
            print(f"FAIL colour: {p}")
        return 1 if problems else 0
    out.write_text(text, newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
