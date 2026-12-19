"""Render prompt ANSI files to one HTML page in Ghostty's Shades of Purple palette."""
import html, re, sys

PAL = ["#000000", "#d90429", "#3ad900", "#ffe700", "#6943ff", "#ff2c70", "#00c5c7", "#c7c7c7",
       "#686868", "#f92a1c", "#43d426", "#f1d000", "#6871ff", "#ff77ff", "#79e8fb", "#ffffff"]
BG, FG = "#1e1d40", "#ffffff"

def render(ansi):
    ansi = re.sub(r"\x1b\]8;;[^\x1b]*\x1b\\", "", ansi)  # drop OSC 8 links
    fg, bg, out = None, None, []
    for part in re.split(r"(\x1b\[[0-9;]*m)", ansi):
        m = re.fullmatch(r"\x1b\[([0-9;]*)m", part)
        if m:
            codes = [int(c) for c in m.group(1).split(";") if c] or [0]
            i = 0
            while i < len(codes):
                c = codes[i]
                if c == 0: fg = bg = None
                elif 30 <= c <= 37: fg = PAL[c - 30]
                elif c == 39: fg = None
                elif 40 <= c <= 47: bg = PAL[c - 40]
                elif c == 49: bg = None
                elif c in (38, 48) and codes[i + 1] == 2:
                    col = "#%02x%02x%02x" % tuple(codes[i + 2:i + 5])
                    if c == 38: fg = col
                    else: bg = col
                    i += 4
                i += 1
            continue
        for ch in part.rstrip("\n"):
            f, b = fg or FG, bg or "transparent"
            if ch == "\ue0b0":  # Powerline arrow, drawn full height like Ghostty does
                out.append(f'<span class="arrow" style="background:{b}"><i style="background:{f}"></i></span>')
            else:
                out.append(f'<span style="color:{f};background:{b}">{html.escape(ch)}</span>')
    return "".join(out)

rows = []
for arg in sys.argv[2:]:
    path, label = arg.split("=", 1)
    left, right = open(path, encoding="utf-8").read().split("\n")[:2]  # prompt, right prompt
    rows.append(f'<div class="row"><div class="p">{render(left)}</div>'
                f'<div class="l">{html.escape(label)}</div><div class="p r">{render(right)}</div></div>')
open(sys.argv[1], "w", encoding="utf-8").write(f"""<!doctype html><meta charset="utf-8"><style>
body{{margin:0;background:{BG};padding:28px 32px;font:30px/1 "Operator Mono","Inconsolata for Powerline",monospace}}
.row{{display:flex;align-items:center;gap:40px;margin:14px 0}}
.p{{white-space:pre;height:46px;line-height:46px}}
.r{{margin-left:auto}}
.p span{{display:inline-block;height:46px;vertical-align:top;white-space:pre}}
.arrow{{width:23px;height:46px;position:relative}}
.arrow i{{position:absolute;inset:0;clip-path:polygon(0 0,100% 50%,0 100%)}}
.l{{color:#A599E9;font-size:22px;font-style:italic}}
</style>{''.join(rows)}""")
