#!/usr/bin/env python3
"""Render the "If a developer's life had a group chat" LinkedIn video in adesso CI.

Pick the chat with CHAT_SCRIPT=<module> (default: script). Usage:
  python3 render.py preview <seconds> <out.png>   # single frame
  python3 render.py video <out_silent.mp4>        # full video (no audio)
  python3 render.py timeline <out.json>           # sound cue list for sounds.py
"""
import importlib
import json
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

_mod = importlib.import_module(os.environ.get("CHAT_SCRIPT", "script"))
SCRIPT, AVATARS = _mod.SCRIPT, _mod.AVATARS
ME = getattr(_mod, "ME", "Intern")  # the sender shown as "you" (blue bubbles on the right)
CFG = {
    "title": "If a developer's life had a group chat",
    "group": "Dev Team",
    "group_icon": "</>",
    "members": "Intern, Senior Dev, Production, ChatGPT, +6",
    "hashtag": "#DevLife",
    "intro": ["If a developer's", "life had a", "group chat"],
    "outro": ["Which one", "are you?"],
    "outro_small": ["Tell us in the comments.", "Or tag your Rubber Duck."],
}
CFG.update(getattr(_mod, "CONFIG", {}))

# ---------------------------------------------------------------- CI tokens
BLUE = (0, 110, 199)          # adesso blue #006EC7
BLUE_DARK = (0, 84, 153)
BLUE_LIGHT = (230, 240, 250)
BLUE_TINT = (207, 227, 245)
CHAT_BG = (238, 244, 250)
WHITE = (255, 255, 255)
INK = (30, 40, 50)
GREY = (120, 132, 146)
BORDER = (218, 226, 234)

W, H, FPS = 1080, 1350, 30
FONT_DIR = "/usr/share/fonts/opentype/inter/"
EMOJI_FONT = "/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf"


def font(name, size):
    return ImageFont.truetype(FONT_DIR + name, size)


F_TITLE = font("InterDisplay-Bold.otf", 42)
F_HDR = font("Inter-Bold.otf", 40)
F_HDR_SUB = font("Inter-Regular.otf", 26)
F_NAME = font("Inter-SemiBold.otf", 25)
F_MSG = font("Inter-Regular.otf", 34)
F_SYS = font("Inter-SemiBold.otf", 25)
F_INPUT = font("Inter-Regular.otf", 32)
F_WORD = font("InterDisplay-Bold.otf", 46)
F_FOOT = font("Inter-SemiBold.otf", 26)

# ---------------------------------------------------------------- layout
TITLE_H = 130
HDR_Y0, HDR_Y1 = 130, 280
CHAT_Y0, CHAT_Y1 = 280, 1170
INPUT_Y0, INPUT_Y1 = 1170, 1262
FOOT_Y0 = 1262
CHAT_H = CHAT_Y1 - CHAT_Y0
PAD_X = 34
AV = 68
GAP = 18
MAX_TEXT_W = 690

INTRO = 3.2
OUTRO = 4.5
XFADE = 0.5

# ---------------------------------------------------------------- emoji + rich text
_emoji_cache = {}


def is_emoji(ch):
    cp = ord(ch)
    return cp >= 0x1F000 or 0x2600 <= cp <= 0x27BF or cp in (0x2B50, 0x2705)


def emoji_img(ch, px):
    key = (ch, px)
    if key not in _emoji_cache:
        f = ImageFont.truetype(EMOJI_FONT, 109)
        im = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
        ImageDraw.Draw(im).text((10, 10), ch, font=f, embedded_color=True)
        im = im.crop(im.getbbox())
        r = px / max(im.size)
        _emoji_cache[key] = im.resize((max(1, round(im.width * r)), max(1, round(im.height * r))), Image.LANCZOS)
    return _emoji_cache[key]


def runs(text):
    """Split into [(is_emoji, str)] dropping variation selectors."""
    out = []
    for ch in text:
        if ch in "️‍":
            continue
        e = is_emoji(ch)
        if out and out[-1][0] == e and not e:
            out[-1] = (e, out[-1][1] + ch)
        else:
            out.append((e, ch))
    return out


def text_w(text, f):
    em = round(f.size * 1.15)
    w = 0
    for e, s in runs(text):
        w += (em + 4) if e else f.getlength(s)
    return w


def wrap(text, f, maxw):
    words = text.split(" ")
    lines, cur = [], ""
    for w_ in words:
        cand = (cur + " " + w_) if cur else w_
        if text_w(cand, f) <= maxw or not cur:
            cur = cand
        else:
            lines.append(cur)
            cur = w_
    if cur:
        lines.append(cur)
    return lines


def draw_rich(im, xy, text, f, fill):
    x, y = xy
    d = ImageDraw.Draw(im)
    em = round(f.size * 1.15)
    asc = f.getmetrics()[0]
    for e, s in runs(text):
        if e:
            g = emoji_img(s, em)
            im.alpha_composite(g, (int(x + 2), int(y + asc - em + round(f.size * 0.12))))
            x += em + 4
        else:
            d.text((x, y), s, font=f, fill=fill)
            x += f.getlength(s)


# ---------------------------------------------------------------- building blocks
def avatar(sender, size=AV):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, size - 1, size - 1], fill=WHITE, outline=BLUE_TINT, width=3)
    label = AVATARS[sender]
    if any(is_emoji(c) for c in label):
        g = emoji_img(label, int(size * 0.56))
        im.alpha_composite(g, ((size - g.width) // 2, (size - g.height) // 2))
    else:  # short text badge, e.g. "Py" or "C++"
        f = font("Inter-Bold.otf", int(size * (0.4 if len(label) < 3 else 0.3)))
        l, tp, r, b = d.textbbox((0, 0), label, font=f)
        d.text(((size - (r - l)) / 2 - l, (size - (b - tp)) / 2 - tp), label, font=f, fill=BLUE)
    return im


def rounded_bubble(w, h, fill, outline=None, tail_left=True):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=24, fill=fill, outline=outline, width=2 if outline else 0)
    # flatten the corner next to the avatar for a "speech" feel
    if tail_left:
        d.rectangle([0, 0, 24, 24], fill=fill)
        if outline:
            d.line([0, 0, 24, 0], fill=outline, width=2)
            d.line([0, 0, 0, 24], fill=outline, width=2)
    else:
        d.rectangle([w - 25, 0, w - 1, 24], fill=fill)
        if outline:
            d.line([w - 25, 0, w - 1, 0], fill=outline, width=2)
            d.line([w - 1, 0, w - 1, 24], fill=outline, width=2)
    return im


def shadowed(im, radius=10, alpha=28, dy=4):
    pad = radius * 2
    sh = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
    a = im.getchannel("A").point(lambda v: alpha if v > 0 else 0)
    blk = Image.new("RGBA", im.size, (0, 40, 90, 255))
    blk.putalpha(a)
    sh.alpha_composite(blk, (pad, pad + dy))
    sh = sh.filter(ImageFilter.GaussianBlur(radius))
    sh.alpha_composite(im, (pad, pad))
    return sh, pad


def moth_photo(w=500, h=350):
    im = Image.new("RGBA", (w, h), (251, 247, 236, 255))
    d = ImageDraw.Draw(im)
    for y in range(40, h, 34):
        d.line([0, y, w, y], fill=(205, 218, 232), width=1)
    d.line([62, 0, 62, h], fill=(232, 180, 180), width=2)
    hand = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Oblique.ttf", 18)
    rows = [(46, "9/9"), (80, "0800   Arctan started"), (114, "1000   stopped - arctan ✓"),
            (148, "1525   Started Mult+Adder Test."), (260, "1545   Relay #70 Panel F"),
            (294, "         (moth) in relay."), (322, "   First actual case of bug being found.")]
    for y, t in rows:
        d.text((70, y - 22), t.replace("✓", "v"), font=hand, fill=(70, 62, 55))
    # taped moth
    tape = Image.new("RGBA", (190, 70), (238, 214, 160, 190))
    im.alpha_composite(tape, (150, 160))
    m = emoji_img("🦋", 64).convert("LA").convert("RGBA")
    r, g, b, a = m.split()
    sep = Image.merge("RGBA", (r.point(lambda v: int(v * 0.62 + 40)), g.point(lambda v: int(v * 0.5 + 30)),
                               b.point(lambda v: int(v * 0.35 + 20)), a))
    im.alpha_composite(sep, (213, 163))
    return im


def fire_photo(w=500, h=360):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    for y in range(h):  # dark room gradient
        k = y / h
        d.line([0, y, w, y], fill=(int(24 - 10 * k), int(32 - 12 * k), int(44 - 14 * k)))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([120, 40, 420, 300], fill=(255, 110, 20, 150))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(50)))
    for i, x in enumerate((50, 190, 330)):
        d.rounded_rectangle([x, 110, x + 120, h - 20], radius=6, fill=(44, 54, 66), outline=(70, 82, 96), width=2)
        for j, y in enumerate(range(130, h - 40, 26)):
            d.rectangle([x + 12, y, x + 108, y + 16], fill=(32, 40, 50))
            led = (255, 80, 40) if i == 1 else ((60, 220, 120) if (i + j) % 3 else (60, 160, 255))
            d.ellipse([x + 92, y + 4, x + 100, y + 12], fill=led)
    for x, y, s in ((190, 40, 110), (245, 20, 130), (300, 50, 100)):
        im.alpha_composite(emoji_img("🔥", s), (x - 20, y))
    d.rounded_rectangle([16, 16, 120, 52], radius=8, fill=(220, 30, 40))
    d.ellipse([28, 28, 40, 40], fill=WHITE)
    d.text((48, 20), "LIVE", font=font("Inter-Bold.otf", 24), fill=WHITE)
    d.text((w - 150, h - 44), "prod-eu-01", font=font("Inter-SemiBold.otf", 20), fill=(190, 200, 210))
    return im


def gingerbread_photo(w=440, h=440):
    im = Image.new("RGBA", (w, h), (246, 239, 230, 255))
    d = ImageDraw.Draw(im)
    d.ellipse([20, 20, w - 20, h - 20], fill=WHITE, outline=(226, 218, 208), width=4)
    d.ellipse([48, 48, w - 48, h - 48], outline=(236, 230, 222), width=2)
    # cookie silhouette as a mask, so it gets a soft shadow
    m = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(m)
    cx = w // 2
    md.ellipse([cx - 50, 70, cx + 50, 170], fill=255)                          # head
    md.rounded_rectangle([cx - 60, 150, cx + 60, 290], radius=44, fill=255)    # body
    md.line([(cx - 40, 190), (cx - 112, 160)], fill=255, width=56)             # arms
    md.line([(cx + 40, 190), (cx + 112, 160)], fill=255, width=56)
    for x in (cx - 112, cx + 112):
        md.ellipse([x - 28, 132, x + 28, 188], fill=255)
    md.line([(cx - 30, 270), (cx - 66, 346)], fill=255, width=62)              # legs
    md.line([(cx + 30, 270), (cx + 66, 346)], fill=255, width=62)
    for x in (cx - 66, cx + 66):
        md.ellipse([x - 31, 316, x + 31, 378], fill=255)
    sh = Image.new("RGBA", (w, h), (90, 50, 20, 0))
    sh.putalpha(m.point(lambda v: v * 80 // 255).filter(ImageFilter.GaussianBlur(8)))
    im.alpha_composite(sh, (0, 7))
    body = Image.new("RGBA", (w, h), (186, 110, 50, 255))
    body.putalpha(m)
    im.alpha_composite(body)
    d = ImageDraw.Draw(im)
    ice = WHITE
    for ex in (cx - 18, cx + 18):                                              # eyes
        d.ellipse([ex - 9, 104, ex + 9, 122], fill=ice)
        d.ellipse([ex - 4, 109, ex + 4, 117], fill=(60, 35, 20))
    d.arc([cx - 26, 112, cx + 26, 152], 25, 155, fill=ice, width=5)             # smile
    for i, col in enumerate(((220, 40, 50), (40, 160, 80), (220, 40, 50))):   # buttons
        y = 192 + i * 32
        d.ellipse([cx - 10, y - 10, cx + 10, y + 10], fill=col, outline=ice, width=3)
    for x0 in (cx - 118, cx + 118):                                            # icing zigzags
        d.line([(x0 - 9 + (k % 2) * 18, 140 + k * 10) for k in range(5)], fill=ice, width=5, joint="curve")
    for x0 in (cx - 66, cx + 66):
        d.line([(x0 - 24 + k * 12, 344 + (k % 2) * 16) for k in range(5)], fill=ice, width=5, joint="curve")
    return im


def smoke_photo(w=460, h=360):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    for y in range(h):  # ceiling
        c = int(236 - 30 * y / h)
        d.line([0, y, w, y], fill=(c, c - 2, c - 6))
    cx, cy, r = w // 2, h // 2 - 10, 110
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([cx - r, cy - r + 14, cx + r, cy + r + 14], fill=(0, 0, 0, 90))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(im)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(250, 250, 248), outline=(214, 214, 210), width=3)
    for rr in (78, 50):
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(222, 222, 218), width=3)
    for i in range(12):  # vent slots
        a = i * math.pi / 6
        d.line([cx + math.cos(a) * 84, cy + math.sin(a) * 84, cx + math.cos(a) * 104, cy + math.sin(a) * 104],
               fill=(205, 205, 200), width=5)
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([cx + 14, cy - 36, cx + 54, cy + 4], fill=(255, 40, 40, 200))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)))
    d = ImageDraw.Draw(im)
    d.ellipse([cx + 26, cy - 24, cx + 42, cy - 8], fill=(235, 20, 30))
    haze = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    hd = ImageDraw.Draw(haze)
    for x, y, rr in ((60, 300, 120), (380, 320, 140), (220, 360, 110), (20, 200, 90)):
        hd.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(150, 150, 150, 90))
    im.alpha_composite(haze.filter(ImageFilter.GaussianBlur(40)))
    return im


PHOTOS = {"moth": moth_photo, "fire": fire_photo, "gingerbread": gingerbread_photo, "smoke": smoke_photo}


def mask_round(im, r=18):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, im.width - 1, im.height - 1], radius=r, fill=255)
    out = im.copy()
    out.putalpha(m)
    return out


def build_item(item):
    """Render one chat row (full width) as RGBA."""
    kind = item["kind"]
    if kind == "system":
        tw = F_SYS.getlength(item["text"])
        pw, ph = int(tw + 48), 50
        row = Image.new("RGBA", (W, ph + 8), (0, 0, 0, 0))
        d = ImageDraw.Draw(row)
        x0 = (W - pw) // 2
        d.rounded_rectangle([x0, 4, x0 + pw, 4 + ph], radius=ph // 2, fill=BLUE_TINT)
        d.text((x0 + 24, 4 + 11), item["text"], font=F_SYS, fill=BLUE_DARK)
        return row

    sender = item["sender"]
    me = sender == ME
    fill = BLUE if me else WHITE
    name_col = BLUE_TINT if me else BLUE
    txt_col = WHITE if me else INK
    outline = None if me else BORDER

    if kind == "photo":
        ph = mask_round(PHOTOS[item["photo"]]())
        bw, bh = ph.width + 24, ph.height + 24 + 40
        bub = rounded_bubble(bw, bh, fill, outline, tail_left=not me)
        ImageDraw.Draw(bub).text((18, 12), sender, font=F_NAME, fill=name_col)
        bub.alpha_composite(ph, (12, 52))
    else:
        lines = wrap(item["text"], F_MSG, MAX_TEXT_W)
        tw = max(text_w(l, F_MSG) for l in lines)
        tw = max(tw, F_NAME.getlength(sender))
        lh = 46
        bw, bh = int(tw + 44), 14 + 32 + lh * len(lines) + 14
        bub = rounded_bubble(bw, bh, fill, outline, tail_left=not me)
        ImageDraw.Draw(bub).text((22, 12), sender, font=F_NAME, fill=name_col)
        for i, l in enumerate(lines):
            draw_rich(bub, (22, 46 + i * lh), l, F_MSG, txt_col)

    sb, pad = shadowed(bub)
    row = Image.new("RGBA", (W, bh + 6), (0, 0, 0, 0))
    if me:
        bx = W - PAD_X - bw
        row.paste(sb, (bx - pad, -pad), sb)
    else:
        row.alpha_composite(avatar(sender), (PAD_X, 0))
        bx = PAD_X + AV + 14
        row.paste(sb, (bx - pad, -pad), sb)
    return row


def typing_row(sender, t):
    bw, bh = 120, 64
    bub = rounded_bubble(bw, bh, WHITE, BORDER)
    d = ImageDraw.Draw(bub)
    for i in range(3):
        ph = (t * 3.2 - i * 0.18) % 1.0
        lift = max(0.0, math.sin(ph * math.pi * 2)) * 7
        c = int(170 - 60 * (lift / 7))
        cx = 34 + i * 26
        d.ellipse([cx - 7, 32 - 7 - lift, cx + 7, 32 + 7 - lift], fill=(c, c + 10, c + 20))
    sb, pad = shadowed(bub)
    row = Image.new("RGBA", (W, bh + 6), (0, 0, 0, 0))
    row.alpha_composite(avatar(sender), (PAD_X, 0))
    row.paste(sb, (PAD_X + AV + 14 - pad, -pad), sb)
    return row


TYPING_H = 70

# ---------------------------------------------------------------- timeline
def build_timeline():
    t = INTRO + 0.5
    tl = []
    prev_sender = None
    for it in SCRIPT:
        e = dict(it)
        if it["kind"] == "system":
            e["t_type"] = e["t_show"] = t
            t += 1.5
            prev_sender = None
        else:
            s = it["sender"]
            n = len(it.get("text", ""))
            if s == ME:
                type_d = min(1.4, 0.4 + 0.02 * n)
            else:
                type_d = 0.4 if s == prev_sender else 0.65
            e["t_type"], e["t_show"] = t, t + type_d
            if it["kind"] == "photo":
                hold = 2.6
            elif it["text"].strip("…. ") == "":
                hold = 1.2
            else:
                hold = 0.7 + 0.03 * n
            hold += it.get("extra", 0)
            t = e["t_show"] + hold
            prev_sender = s
        tl.append(e)
    end_chat = t + 0.8
    return tl, end_chat


TL, END_CHAT = build_timeline()
TOTAL = END_CHAT + OUTRO
ROWS = None


def ease(x):
    x = max(0.0, min(1.0, x))
    return 1 - (1 - x) ** 3


# ---------------------------------------------------------------- static chrome
def chrome():
    im = Image.new("RGBA", (W, H), WHITE)
    d = ImageDraw.Draw(im)
    # title band
    title = CFG["title"]
    d.text(((W - F_TITLE.getlength(title)) / 2, 40), title, font=F_TITLE, fill=BLUE)
    # app header
    d.rectangle([0, HDR_Y0, W, HDR_Y1], fill=BLUE)
    cy = (HDR_Y0 + HDR_Y1) // 2
    d.line([(48, cy - 18), (32, cy), (48, cy + 18)], fill=WHITE, width=5, joint="curve")
    d.ellipse([72, cy - 40, 152, cy + 40], fill=WHITE)
    gi = CFG["group_icon"]
    if any(is_emoji(c) for c in gi):
        g = emoji_img(gi, 46)
        im.alpha_composite(g, (112 - g.width // 2, cy - g.height // 2))
    else:
        tag = font("Inter-Bold.otf", 30)
        d.text((112 - tag.getlength(gi) / 2, cy - 19), gi, font=tag, fill=BLUE)
    d.text((176, cy - 42), CFG["group"], font=F_HDR, fill=WHITE)
    # icons: video, phone (simplified), menu
    x = W - 150
    d.rounded_rectangle([x, cy - 14, x + 40, cy + 14], radius=6, fill=WHITE)
    d.polygon([(x + 42, cy), (x + 60, cy - 12), (x + 60, cy + 12)], fill=WHITE)
    for i in range(3):
        d.ellipse([W - 52, cy - 20 + i * 18, W - 44, cy - 12 + i * 18], fill=WHITE)
    # input bar
    d.rectangle([0, INPUT_Y0, W, INPUT_Y1], fill=WHITE)
    d.line([0, INPUT_Y0, W, INPUT_Y0], fill=BORDER, width=2)
    # footer
    d.rectangle([0, FOOT_Y0, W, H], fill=WHITE)
    d.rectangle([0, FOOT_Y0, W, FOOT_Y0 + 4], fill=BLUE)
    d.text((PAD_X + 6, FOOT_Y0 + 14), "adesso", font=F_WORD, fill=BLUE)
    tagl = CFG["hashtag"]
    d.text((W - PAD_X - F_FOOT.getlength(tagl), FOOT_Y0 + 28), tagl, font=F_FOOT, fill=GREY)
    return im


CHROME = None


def draw_input(im, text, t):
    d = ImageDraw.Draw(im)
    x0, x1 = PAD_X, W - PAD_X - 88
    y0, y1 = INPUT_Y0 + 16, INPUT_Y1 - 16
    d.rounded_rectangle([x0, y0, x1, y1], radius=(y1 - y0) // 2, fill=(241, 245, 249), outline=BORDER, width=2)
    if text:
        s = text
        while text_w(s, F_INPUT) > (x1 - x0 - 60) and len(s) > 1:
            s = s[1:]
        draw_rich(im, (x0 + 28, y0 + 13), s, F_INPUT, INK)
        cx = x0 + 28 + text_w(s, F_INPUT) + 3
        if int(t * 2.5) % 2 == 0:
            d.line([cx, y0 + 14, cx, y1 - 14], fill=BLUE, width=3)
    else:
        d.text((x0 + 28, y0 + 13), "Message", font=F_INPUT, fill=(150, 160, 172))
    # send button
    bx, by, r = W - PAD_X - 38, (INPUT_Y0 + INPUT_Y1) // 2, 34
    d.ellipse([bx - r, by - r, bx + r, by + r], fill=BLUE)
    d.polygon([(bx - 13, by - 15), (bx + 17, by), (bx - 13, by + 15), (bx - 7, by)], fill=WHITE)


def chat_frame(t):
    im = CHROME.copy()
    d = ImageDraw.Draw(im)
    # who is typing?
    typing_sender, intern_text = None, ""
    for e in TL:
        if e["kind"] != "system" and e["t_type"] <= t < e["t_show"]:
            if e["sender"] == ME:
                if e["kind"] == "text":
                    k = (t - e["t_type"]) / (e["t_show"] - e["t_type"])
                    intern_text = e["text"][: max(1, int(len(e["text"]) * min(1, k * 1.08)))]
            else:
                typing_sender = e["sender"]
    sub = f"{typing_sender} is typing…" if typing_sender else ("you are typing…" if intern_text else CFG["members"])
    cy = (HDR_Y0 + HDR_Y1) // 2
    d.text((176, cy + 8), sub, font=F_HDR_SUB, fill=BLUE_TINT)

    # chat stack
    chat = Image.new("RGBA", (W, CHAT_H), CHAT_BG + (255,))
    stack = []  # (row_img, height, alpha, slide)
    for i, e in enumerate(TL):
        if t < e["t_type"]:
            break
        row = ROWS[i]
        if t < e["t_show"]:
            if e["kind"] != "system" and e["sender"] != ME:
                p = ease((t - e["t_type"]) / 0.2)
                stack.append((typing_row(e["sender"], t), TYPING_H * p, p, 0))
            continue
        p = ease((t - e["t_show"]) / 0.24)
        had_ind = e["kind"] != "system" and e["sender"] != ME
        h0 = TYPING_H if had_ind else 0
        hh = h0 + (row.height - h0) * p
        stack.append((row, hh, min(1.0, (t - e["t_show"]) / 0.16), (1 - p) * 26))
    total = 24 + sum(h + GAP for _, h, _, _ in stack)
    off = max(0.0, total - (CHAT_H - 20))
    y = 24 - off
    for row, hh, a, slide in stack:
        if y + hh >= 0 and y <= CHAT_H:
            r = row
            if a < 1:
                r = row.copy()
                r.putalpha(row.getchannel("A").point(lambda v, a=a: int(v * a)))
            chat.paste(r, (0, int(round(y + slide))), r)
        y += hh + GAP
    im.paste(chat, (0, CHAT_Y0))
    draw_input(im, intern_text, t)
    return im


def card(t, kind):
    im = Image.new("RGBA", (W, H), BLUE + (255,))
    d = ImageDraw.Draw(im)
    big = font("InterDisplay-Bold.otf", 92)
    small = font("Inter-SemiBold.otf", 34)
    p = ease(t / 0.7)
    off = int((1 - p) * 40)
    col = tuple(int(BLUE[i] + (WHITE[i] - BLUE[i]) * p) for i in range(3))
    if kind == "intro":
        lines = CFG["intro"]
        y = 588 - 56 * len(lines) + off
        for l in lines:
            draw_rich(im, (90, y), l, big, col)
            y += 112
        d.rectangle([90, y + 30, 90 + int(160 * p), y + 38], fill=WHITE)
        p2 = ease((t - 0.5) / 0.6)
        col2 = tuple(int(BLUE[i] + (BLUE_TINT[i] - BLUE[i]) * p2) for i in range(3))
        d.text((90, y + 70), CFG["hashtag"] + "  ·  sound on", font=small, fill=col2)
    else:
        lines = CFG["outro"]
        y = 430 + off
        for l in lines:
            draw_rich(im, (90, y), l, big, col)
            y += 112
        p2 = ease((t - 0.4) / 0.6)
        col2 = tuple(int(BLUE[i] + (BLUE_TINT[i] - BLUE[i]) * p2) for i in range(3))
        for k, line in enumerate(CFG["outro_small"]):
            draw_rich(im, (90, y + 30 + 48 * k), line, small, col2)
    wm = font("InterDisplay-Bold.otf", 64)
    d.text((90, H - 200), "adesso", font=wm, fill=WHITE)
    d.text((92, H - 118), "business. people. technology.", font=font("Inter-Regular.otf", 28), fill=BLUE_TINT)
    return im


def frame(t):
    if t < INTRO:
        return card(t, "intro")
    if t < INTRO + XFADE:
        k = ease((t - INTRO) / XFADE)
        return Image.blend(card(t, "intro"), chat_frame(t), k)
    if t < END_CHAT:
        return chat_frame(t)
    if t < END_CHAT + XFADE:
        k = ease((t - END_CHAT) / XFADE)
        return Image.blend(chat_frame(END_CHAT), card(t - END_CHAT, "outro"), k)
    return card(t - END_CHAT, "outro")


def init():
    global CHROME, ROWS
    CHROME = chrome()
    ROWS = [build_item(e) for e in TL]


def main():
    mode = sys.argv[1]
    if mode == "timeline":
        cues = []
        seen = set()
        for e in TL:
            if e["kind"] == "system":
                kind = "join" if "joined" in e["text"] else "system"
                if kind == "join":
                    seen.add(e["text"].split(" joined")[0])
                cues.append({"t": e["t_show"], "type": kind})
                continue
            first = e["sender"] not in seen  # a new person enters the chat
            seen.add(e["sender"])
            if first:
                cues.append({"t": e["t_show"], "type": "join"})
            if e["sender"] == ME:
                if e["kind"] == "text":
                    n = len(e["text"])
                    d = e["t_show"] - e["t_type"]
                    for k in range(n):
                        if e["text"][k] != " ":
                            cues.append({"t": e["t_type"] + d * k / n / 1.08, "type": "key"})
                cues.append({"t": e["t_show"], "type": "send"})
            elif not first:  # first message of a new person: join sound replaces the pop
                cues.append({"t": e["t_show"], "type": "photo" if e["kind"] == "photo" else "recv"})
        cues.append({"t": 0.15, "type": "intro"})
        cues.append({"t": END_CHAT + 0.1, "type": "outro"})
        json.dump({"duration": TOTAL, "cues": cues}, open(sys.argv[2], "w"), indent=1)
        print(f"duration {TOTAL:.2f}s, {len(cues)} cues")
        return
    init()
    if mode == "preview":
        frame(float(sys.argv[2])).convert("RGB").save(sys.argv[3])
        return
    out = sys.argv[2]
    n = int(TOTAL * FPS)
    ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                           "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "medium", "-crf", "16",
                           "-pix_fmt", "yuv420p", out], stdin=subprocess.PIPE)
    for i in range(n):
        ff.stdin.write(frame(i / FPS).convert("RGB").tobytes())
        if i % 300 == 0:
            print(f"{i}/{n}", flush=True)
    ff.stdin.close()
    ff.wait()


if __name__ == "__main__":
    main()
