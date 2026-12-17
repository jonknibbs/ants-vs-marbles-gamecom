"""Build every cart the scenarios need, check their headers, and run the scenarios headless.

    python tools/check.py              # every scenario; prints only failures and a total
    python tools/check.py drop-damage  # the named scenarios (file stems)
    python tools/check.py -v           # also print passing lines
    python tools/check.py golden       # only the golden trace (tools/golden.py)
    python tools/check.py colour       # only the colour pack check (tools/colour.py --check)

A scenario is a gc-cli scenario (see the emulator's tests/scenarios/README.md) with two
additions, which this script turns into plain gc-cli keys in out/scenarios/:

    source = "tests/carts/level1.s"   # the cart to build and run (or "$STUDIO/...")
    ram = ["@crumbs=96", "@ants+1=00"] # RAM checks may name labels from the cart's .sym
    ram = ["0103=lo(tick_irq)"]        # and a value may be a label's address, hi() or lo()

A failing check writes out/fail/<scenario>_<frame>.png. The golden trace (tools/golden.py)
runs as one more check, named golden, and the colour pack's (tools/colour.py: the pack is
the current cart's, every screen it checks wholly coloured) as one named colour. Exit status
0 when all pass.
"""

import re
import subprocess
import sys

import golden
from common import OUT, ROOT, GC_CLI, address, build, source_path, symbols, tools_ok

SCENARIOS = ROOT / "tests" / "scenarios"


def ram_entry(entry: str, syms: dict[str, int], where: str) -> str:
    m = re.match(r"^\s*([^=]+?)\s*=\s*([0-9A-Fa-f]{1,2})\s*$", entry)
    if m:
        return f"{address(m.group(1), syms):04X}={int(m.group(2), 16):02X}"
    m = re.match(r"^\s*([^=]+?)\s*=\s*(hi|lo)\((\w+)\)\s*$", entry)
    if not m:
        sys.exit(f"{where}: bad ram check {entry!r}, want LABEL=HEX or LABEL=hi(LABEL)/lo(LABEL)")
    value = address(m.group(3), syms)
    value = value >> 8 if m.group(2) == "hi" else value & 0xFF
    return f"{address(m.group(1), syms):04X}={value:02X}"


def prepare(path, built, errors) -> str | None:
    text = path.read_text()
    m = re.search(r'^source\s*=\s*"([^"]+)"\s*$', text, re.M)
    if not m:
        errors.append(f"ERR  {path.stem}: no `source = \"...\"` line")
        return None
    src = source_path(m.group(1))
    if src not in built:
        built[src] = build(src)
        if built[src][1]:
            errors.append(built[src][1])
    cart, err = built[src]
    if err:
        return None
    syms = symbols(cart)
    text = text.replace(m.group(0), f'cart = "{cart.as_posix()}"')

    def ram_list(rm):
        items = re.findall(r'"([^"]*)"', rm.group(1))
        return "ram = [" + ", ".join(f'"{ram_entry(i, syms, path.stem)}"' for i in items) + "]"

    return re.sub(r"^ram\s*=\s*\[(.*?)\]", ram_list, text, flags=re.M | re.S)


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    verbose = "-v" in sys.argv
    tools_ok()
    # The generated files must be what their tools make now: src/rules.s and src/tables.s
    # (tools/rules_gen.py), src/sheet.bin and src/sheet.s (tools/art.py).
    gen_failed = 0
    for tool in ("rules_gen.py", "art.py"):
        gen_failed |= subprocess.run([sys.executable, ROOT / "tools" / tool, "--check"]).returncode
    paths = sorted(SCENARIOS.glob("*.toml"))
    with_golden = not args or "golden" in args
    with_colour = not args or "colour" in args
    extra_failed = 0
    if with_colour:
        extra_failed += subprocess.run([sys.executable, ROOT / "tools" / "colour.py", "--check"]).returncode != 0
    if with_golden:
        _, _, bad = golden.differences()
        for line in bad:
            print(f"FAIL golden: {line}")
        extra_failed += 1 if bad else 0
    if args:
        paths = [p for p in paths if p.stem in args]
        missing = set(args) - {p.stem for p in paths} - {"golden", "colour"}
        if missing:
            sys.exit(f"no such scenario: {', '.join(sorted(missing))}")
    total = len(paths) + with_golden + with_colour
    if not paths:
        if not with_golden and not with_colour:
            print("no scenarios")
        else:
            print(f"{total - extra_failed}/{total} passed")
        return 1 if gen_failed or extra_failed else 0
    gen = OUT / "scenarios"
    gen.mkdir(parents=True, exist_ok=True)
    for old in gen.glob("*.toml"):
        old.unlink()
    built, errors = {}, []
    for p in paths:
        text = prepare(p, built, errors)
        if text is not None:
            (gen / p.name).write_text(text)
    for e in errors:
        print(e)
    ran = list(gen.glob("*.toml"))
    failed = len(paths) - len(ran)
    if ran:
        r = subprocess.run([GC_CLI, "check", "--dir", gen, "--out", OUT / "fail"],
                           capture_output=True, text=True)
        for line in (r.stdout + r.stderr).splitlines():
            if line.startswith("PASS"):
                if verbose:
                    print(line)
            elif (not line.startswith("error:") and line.strip()
                  and not re.match(r"all \d+ passed", line)):
                print(line)
                failed += line.startswith(("FAIL", "ERR"))
    failed += extra_failed
    print(f"{total - failed}/{total} passed")
    return 1 if failed or gen_failed else 0


if __name__ == "__main__":
    sys.exit(main())
