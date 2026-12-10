"""Helpers over `uiautomator dump` XML of the RustDesk Flutter app.

  ui.py list <xml>                    one line per node, for the logs
  ui.py find <xml> <regex>            center "x y" of the first node whose text/desc matches
  ui.py bottom <xml> <index>          center of the index-th button of the remote page's bottom bar
  ui.py edit <xml> [<index>]          center of the index-th EditText
  ui.py vd <xml>                      "count plus_x plus_y" of the Virtual display dialog's "- n +" row
  ui.py names <xml> <a,b,...>         the listed names that are on screen, top to bottom
  ui.py sortbtn <xml>                 center of the file manager's sort button (rightmost unlabeled button
                                      in the band under the Local/Remote toggle)
  ui.py closebtn <xml>                center of the file manager's close button (leftmost unlabeled button
                                      above the bottom of the Local/Remote toggle)
  ui.py cardmenu <xml> <regex>        center of the more button on the peer card whose label matches
"""
import re
import sys
import xml.etree.ElementTree as ET


def nodes(path):
    out = []
    for n in ET.parse(path).iter("node"):
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", n.get("bounds", ""))
        if not m:
            continue
        x0, y0, x1, y1 = map(int, m.groups())
        out.append({
            "text": n.get("text", ""),
            "desc": n.get("content-desc", ""),
            "cls": n.get("class", ""),
            "click": n.get("clickable") == "true",
            "enabled": n.get("enabled") == "true",
            "b": (x0, y0, x1, y1),
        })
    return out


def label(n):
    return (n["text"] or n["desc"]).strip()


def center(n):
    x0, y0, x1, y1 = n["b"]
    return (x0 + x1) // 2, (y0 + y1) // 2


def main():
    cmd, path = sys.argv[1], sys.argv[2]
    ns = nodes(path)
    if cmd == "list":
        for n in ns:
            print(f'{n["b"]} click={int(n["click"])} en={int(n["enabled"])} {n["cls"].split(".")[-1]} '
                  f'"{label(n)}"')
        return 0
    if cmd == "find":
        rx = re.compile(sys.argv[3], re.S)
        for n in ns:
            if rx.search(n["text"]) or rx.search(n["desc"]):
                print(*center(n))
                return 0
        return 1
    if cmd == "edit":
        idx = int(sys.argv[3]) if len(sys.argv) > 3 else 0
        eds = [n for n in ns if n["cls"].endswith("EditText")]
        if len(eds) > idx:
            print(*center(eds[idx]))
            return 0
        return 1
    if cmd in ("bottom", "bottom-count"):
        screen_h = max(n["b"][3] for n in ns)
        bar = [n for n in ns if n["click"] and n["b"][1] > screen_h * 0.82 and not label(n)]
        bar.sort(key=lambda n: n["b"][0])
        if cmd == "bottom-count":
            print(len(bar))
            return 0
        idx = int(sys.argv[3])
        if len(bar) > idx:
            print(*center(bar[idx]))
            return 0
        return 1
    if cmd == "names":
        want = set(sys.argv[3].split(","))
        seen = []
        # A list tile's label is its title plus subtitle lines; the title is the first line.
        for _, l in sorted((n["b"][1], label(n).split("\n")[0].strip()) for n in ns
                           if label(n).split("\n")[0].strip() in want):
            if l not in seen:
                seen.append(l)
        print(" ".join(seen))
        return 0
    if cmd in ("sortbtn", "closebtn"):
        tog = [n for n in ns if re.search(r"^(Local|Remote)$", label(n))]
        if not tog:
            return 1
        bottom = max(n["b"][3] for n in tog)
        btns = [n for n in ns if n["click"] and not label(n)]
        if cmd == "sortbtn":
            # The path row (back, up, sort) is the first row of buttons under the toggle; the file
            # rows below it end in their own more buttons at the same x.
            below = [n for n in btns if center(n)[1] > bottom]
            top = min((center(n)[1] for n in below), default=None)
            band = [n for n in below if top is not None and abs(center(n)[1] - top) < 30]
            pick = max(band, key=lambda n: n["b"][0], default=None)
        else:
            band = [n for n in btns if center(n)[1] < bottom]
            pick = min(band, key=lambda n: n["b"][0], default=None)
        if pick is None:
            return 1
        print(*center(pick))
        return 0
    if cmd == "cardmenu":
        rx = re.compile(sys.argv[3], re.S)
        # The ID field can hold the same text: only a card, never an EditText.
        card = next((n for n in ns if rx.search(label(n)) and not n["cls"].endswith("EditText")), None)
        if card is None:
            return 1
        y0, y1 = card["b"][1], card["b"][3]
        btns = [n for n in ns if n["click"] and not label(n) and y0 <= center(n)[1] <= y1
                and center(n)[0] > center(card)[0]]
        pick = max(btns, key=lambda n: n["b"][0], default=None)
        if pick is None:
            # The more button may be merged into the card: tap near the card's right edge.
            cy = center(card)[1]
            screen_w = max(n["b"][2] for n in ns)
            wide = [n for n in ns if n["b"][1] <= cy <= n["b"][3] and n["b"][2] - n["b"][0] > screen_w / 2]
            if not wide:
                return 1
            print(min(n["b"][2] for n in wide) - 70, cy)
            return 0
        print(*center(pick))
        return 0
    if cmd == "vd":
        # Row TextButton(-), Text(count), TextButton(+) between the title and "Plug out all". The count's
        # semantics node spans the whole row, so "+" is the rightmost button inside that band.
        title = next((n for n in ns if label(n) == "Virtual display"), None)
        out_all = next((n for n in ns if label(n) == "Plug out all"), None)
        cnt = next((n for n in ns if re.fullmatch(r"[0-4]", label(n))), None)
        if not (title and out_all and cnt):
            return 1
        top, bottom = title["b"][3], out_all["b"][1]
        btns = [n for n in ns if n["cls"].endswith("Button") and not label(n)
                and top <= center(n)[1] <= bottom]
        if not btns:
            return 1
        plus = max(btns, key=lambda n: n["b"][0])
        px, py = center(plus)
        print(label(cnt), px, py, int(plus["enabled"]))
        return 0
    return 2


if __name__ == "__main__":
    sys.exit(main())
