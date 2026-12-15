"""Generates the RT Smart Steer X1 PRO logo package (vector masters)."""
import math, pathlib
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

HERE = pathlib.Path(__file__).parent
OUT = HERE.parent / 'build' / 'svg'
OUT.mkdir(parents=True, exist_ok=True)

# ------------------------------------------------------------------ brand
NAVY_TOP, NAVY_BOT, NAVY = '#0F2D57', '#051530', '#07182E'
BLUE, CYAN = '#008ACB', '#22B3F5'
RED, RED_D = '#E0262B', '#A8141A'
GREEN, GREEN_D = '#7ED321', '#2F8F1F'
CHROME = '#EEF2F6'

FONTS = {
    'black': TTFont(HERE / 'saira-latin-900-italic.ttf'),
    'heavy': TTFont(HERE / 'saira-latin-800-italic.ttf'),
    'label': TTFont(HERE / 'barlow-latin-600-normal.ttf'),
}


def text_path(text, font, size, x=0, y=0, spacing=0.0, anchor='start'):
    """Returns (svg path d, width). Baseline at y. spacing in em."""
    f = FONTS[font]
    gs, cmap, hmtx = f.getGlyphSet(), f.getBestCmap(), f['hmtx']
    scale = size / f['head'].unitsPerEm
    glyphs = [cmap[ord(c)] for c in text]
    adv = [hmtx[g][0] * scale for g in glyphs]
    width = sum(adv) + spacing * size * (len(text) - 1)
    if anchor == 'middle':
        x -= width / 2
    elif anchor == 'end':
        x -= width
    pen = SVGPathPen(gs)
    cx = x
    for g, a in zip(glyphs, adv):
        gs[g].draw(TransformPen(pen, (scale, 0, 0, -scale, cx, y)))
        cx += a + spacing * size
    return pen.getCommands(), width


def arc(cx, cy, r, a0, a1):
    """SVG arc path from angle a0 to a1 (degrees, screen coords)."""
    p0 = (cx + r * math.cos(math.radians(a0)), cy + r * math.sin(math.radians(a0)))
    p1 = (cx + r * math.cos(math.radians(a1)), cy + r * math.sin(math.radians(a1)))
    large = 1 if abs(a1 - a0) > 180 else 0
    sweep = 1 if a1 > a0 else 0
    return f'M{p0[0]:.1f} {p0[1]:.1f} A{r} {r} 0 {large} {sweep} {p1[0]:.1f} {p1[1]:.1f}'


def svg(w, h, body, defs=''):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">'
            f'<defs>{defs}</defs>{body}</svg>\n')


# ------------------------------------------------------------- badge parts
DEFS = f'''
<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="{NAVY_TOP}"/><stop offset="1" stop-color="{NAVY_BOT}"/></linearGradient>
<radialGradient id="glow" cx="0.5" cy="0.62" r="0.55">
  <stop offset="0" stop-color="{BLUE}" stop-opacity="0.45"/><stop offset="1" stop-color="{BLUE}" stop-opacity="0"/></radialGradient>
<linearGradient id="chrome" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#FFFFFF"/><stop offset="0.48" stop-color="#E3E9F0"/>
  <stop offset="0.52" stop-color="#9AA9BC"/><stop offset="1" stop-color="#F5F8FB"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#E9EEF4"/><stop offset="0.5" stop-color="#6F8199"/><stop offset="1" stop-color="#DCE3EB"/></linearGradient>
<linearGradient id="red" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#FF4A4F"/><stop offset="0.5" stop-color="{RED}"/><stop offset="1" stop-color="{RED_D}"/></linearGradient>
<linearGradient id="field" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="{GREEN}"/><stop offset="1" stop-color="{GREEN_D}"/></linearGradient>
<clipPath id="ground"><path d="M150 812 Q512 742 874 812 L874 904 Q512 960 150 904 Z"/></clipPath>
'''


def furrows(color_a='url(#field)', color_b=None, clip=True):
    """Perspective crop rows converging to a vanishing point."""
    vx, vy = 512, 640
    parts = []
    n = 13
    for i in range(n):
        x0 = 60 + i * (904 / (n - 1))
        x1 = 60 + (i + 0.55) * (904 / (n - 1))
        # extend lines from the vanishing point down to y=960
        def at(x, y=960):
            t = (y - vy) / (960 - vy)
            return vx + (x - vx) * t
        pts = [(vx + (x0 - vx) * 0.0, vy), (x0, 960), (x1, 960)]
        parts.append(f'M{vx} {vy} L{x0:.1f} 960 L{x1:.1f} 960 Z')
    fill = color_a
    g = f'<path d="{" ".join(parts)}" fill="{fill}"/>'
    return f'<g clip-path="url(#ground)">{g}</g>' if clip else g


def rrect(x, y, w, h, r, ccw=False):
    """Rounded rectangle path. Counter-clockwise ones become holes (nonzero)."""
    r = min(r, w / 2, h / 2)
    if not ccw:
        return (f'M{x + r} {y} H{x + w - r} A{r} {r} 0 0 1 {x + w} {y + r} V{y + h - r} '
                f'A{r} {r} 0 0 1 {x + w - r} {y + h} H{x + r} A{r} {r} 0 0 1 {x} {y + h - r} '
                f'V{y + r} A{r} {r} 0 0 1 {x + r} {y} Z')
    return (f'M{x + r} {y} A{r} {r} 0 0 0 {x} {y + r} V{y + h - r} A{r} {r} 0 0 0 {x + r} {y + h} '
            f'H{x + w - r} A{r} {r} 0 0 0 {x + w} {y + h - r} V{y + r} A{r} {r} 0 0 0 {x + w - r} {y} Z')


def tractor_d():
    """Front-view tractor as one path: bodies clockwise, details as holes."""
    body = [
        rrect(316, 618, 90, 186, 26), rrect(618, 618, 90, 186, 26),      # rear wheels
        rrect(302, 600, 118, 22, 11), rrect(604, 600, 118, 22, 11),      # fenders
        rrect(414, 740, 44, 66, 14), rrect(566, 740, 44, 66, 14),        # front wheels
        rrect(404, 560, 216, 28, 10),                                    # roof
        'M420 588 H604 L614 684 H410 Z',                                 # cab
        rrect(438, 684, 148, 66, 8),                                     # hood
    ]
    holes = [rrect(x, y, 14, 10, 2, ccw=True) for x in (318, 692) for y in range(640, 800, 22)]
    holes += [
        'M440 604 L434 668 H590 L584 604 Z',                             # windscreen
        rrect(470, 696, 84, 8, 4, ccw=True), rrect(470, 712, 84, 8, 4, ccw=True),
        rrect(470, 728, 84, 8, 4, ccw=True),                              # grille
        rrect(444, 694, 20, 14, 4, ccw=True), rrect(560, 694, 20, 14, 4, ccw=True),  # lights
    ]
    return ' '.join(body + holes)


TRACTOR_D = tractor_d()


def tractor(fill='#FFFFFF', detail=None):
    return f'<path d="{TRACTOR_D}" fill="{fill}" fill-rule="nonzero"/>'


def signal(color=CYAN):
    arcs = ''.join(
        f'<path d="{arc(512, 548, r, -140, -40)}" fill="none" stroke="{color}" '
        f'stroke-width="11" stroke-linecap="round"/>' for r in (28, 50, 72))
    return arcs + f'<circle cx="512" cy="548" r="9" fill="{color}"/>' \
                  f'<rect x="508" y="548" width="8" height="14" fill="{color}"/>'


RT_D, RT_W = text_path('RT', 'black', 330, 512, 432, spacing=-0.02, anchor='middle')


def badge_content(mode='color'):
    """mode: color | white | black (mono)."""
    if mode == 'color':
        swoosh = f'<path d="M190 398 Q372 178 668 234 Q448 214 222 410 Z" fill="url(#red)"/>'
        rt = f'<path d="{RT_D}" fill="url(#chrome)" stroke="#0A1C36" stroke-width="6" paint-order="stroke"/>'
        dome = f'<path d="{arc(512, 900, 430, 198, 342)}" fill="none" stroke="{CYAN}" stroke-opacity="0.35" stroke-width="5"/>'
        return (dome + furrows() + swoosh + rt + signal() + tractor())
    raise ValueError(mode)


def badge(mode='color', with_bg=True, radius=228, rim=True):
    if mode == 'color':
        bg = (f'<rect x="8" y="8" width="1008" height="1008" rx="{radius}" fill="url(#bg)"/>'
              f'<rect x="8" y="8" width="1008" height="1008" rx="{radius}" fill="url(#glow)"/>'
              + (f'<rect x="20" y="20" width="984" height="984" rx="{radius - 12}" fill="none" stroke="url(#rim)" stroke-width="16"/>' if rim else '')) if with_bg else ''
        return bg + badge_content('color')
    c = '#FFFFFF' if mode == 'white' else '#000000'
    frame = f'<rect x="20" y="20" width="984" height="984" rx="{radius - 12}" fill="none" stroke="{c}" stroke-width="22"/>'
    return frame + mono_content(c)


def mono_content(c):
    """Single-colour icon; tractor details are real holes."""
    swoosh = f'<path d="M190 398 Q372 178 668 234 Q448 214 222 410 Z" fill="{c}"/>'
    rt = f'<path d="{RT_D}" fill="{c}"/>'
    return furrows(c) + swoosh + rt + signal(c) + tractor(c)


# ---------------------------------------------------------------- wordmark
def wordmark(x, y, scale=1.0, on='dark', mono=None, tagline=True):
    """Two-line wordmark with top-left at (x, y). Returns (svg, width, height)."""
    s = scale
    title_d, tw = text_path('RT SMART STEER', 'black', 120 * s, x, y + 100 * s, spacing=0.01)
    if mono:
        title_fill = mono
    else:
        title_fill = 'url(#chrome)' if on == 'dark' else NAVY
    title = f'<path d="{title_d}" fill="{title_fill}"/>'
    # red tag
    ty = y + 128 * s
    th = 86 * s
    skew = 22 * s
    tag_text_d, tag_tw = text_path('X1 PRO', 'heavy', 70 * s, 0, 0, spacing=0.02)
    tag_w = tag_tw + 70 * s
    tag_fill = mono or 'url(#red)'
    tag = (f'<path d="M{x + skew} {ty} H{x + tag_w + skew} L{x + tag_w} {ty + th} H{x} Z" fill="{tag_fill}"/>')
    tx_d, _ = text_path('X1 PRO', 'heavy', 70 * s, x + 34 * s, ty + 68 * s, spacing=0.02)
    text_fill = '#FFFFFF' if not mono else ('#000000' if mono == '#FFFFFF' else '#FFFFFF')
    if mono:
        # tag with the text knocked out (even-odd keeps letter counters filled)
        tag = (f'<path fill-rule="evenodd" fill="{mono}" d="M{x + skew} {ty} H{x + tag_w + skew} '
               f'L{x + tag_w} {ty + th} H{x} Z {tx_d}"/>')
        tag_txt = ''
    else:
        tag_txt = f'<path d="{tx_d}" fill="{text_fill}"/>'
    slashes = ''.join(
        f'<path d="M{x + tag_w + skew + (26 + i * 30) * s} {ty} h{16 * s} l{-skew} {th} h{-16 * s} Z" fill="{mono or RED}"/>'
        for i in range(3))
    body = title + tag + tag_txt + slashes
    width = max(tw, tag_w + skew + 120 * s)
    height = 214 * s
    if tagline:
        tl_fill = mono or ('#9FB3CC' if on == 'dark' else '#4A5E78')
        tl_d, tlw = text_path('AUTOMATIC TRACTOR GUIDANCE SYSTEM', 'label', 34 * s, x + 4 * s, y + 270 * s, spacing=0.18)
        body += f'<path d="{tl_d}" fill="{tl_fill}"/>'
        width = max(width, tlw + 4 * s)
        height = 284 * s
    return body, width, height


# ------------------------------------------------------------------ assets
def write(name, content):
    (OUT / name).write_text(content)


# 1. App icon / symbol
write('icon.svg', svg(1024, 1024, badge('color'), DEFS))
write('icon-white.svg', svg(1024, 1024, badge('white'), DEFS))
write('icon-black.svg', svg(1024, 1024, badge('black'), DEFS))
# full-bleed square (stores apply their own mask)
write('icon-square.svg', svg(1024, 1024, '<rect width="1024" height="1024" fill="url(#bg)"/>' + badge('color', radius=0, rim=False), DEFS))

# 2. Horizontal logo: icon + wordmark
def horizontal(on='dark', mono=None):
    pad, icon_size = 40, 300
    wm, ww, wh = wordmark(pad + icon_size + 50, pad + (icon_size - 284) / 2, 1.0, on=on, mono=mono)
    W, H = pad + icon_size + 50 + ww + pad, pad * 2 + icon_size
    icon = badge('color') if not mono else badge('white' if mono == '#FFFFFF' else 'black')
    body = f'<g transform="translate({pad} {pad}) scale({icon_size / 1024})">{icon}</g>' + wm
    return body, W, H


for on in ('dark', 'light'):
    body, W, H = horizontal(on)
    write(f'logo-horizontal-{on}.svg', svg(int(W), int(H), body, DEFS))
for mono, name in (('#FFFFFF', 'white'), ('#000000', 'black')):
    body, W, H = horizontal(mono=mono)
    write(f'logo-horizontal-{name}.svg', svg(int(W), int(H), body, DEFS))

# 3. Stacked logo: icon above centred wordmark
for on in ('dark', 'light'):
    pad, icon_size = 40, 420
    wm_probe, ww, wh = wordmark(0, 0, 1.0, on=on)
    W = int(max(icon_size, ww) + pad * 2)
    wx = (W - ww) / 2
    wm, _, _ = wordmark(wx, pad + icon_size + 40, 1.0, on=on)
    H = int(pad + icon_size + 40 + wh + pad)
    body = f'<g transform="translate({(W - icon_size) / 2} {pad}) scale({icon_size / 1024})">{badge("color")}</g>' + wm
    write(f'logo-stacked-{on}.svg', svg(W, H, body, DEFS))

# 4. Wordmark only
for on in ('dark', 'light'):
    wm, ww, wh = wordmark(30, 20, 1.0, on=on)
    write(f'wordmark-{on}.svg', svg(int(ww + 60), int(wh + 40), wm, DEFS))
for mono, name in (('#FFFFFF', 'white'), ('#000000', 'black')):
    wm, ww, wh = wordmark(30, 20, 1.0, mono=mono)
    write(f'wordmark-{name}.svg', svg(int(ww + 60), int(wh + 40), wm, DEFS))

# 5. Android adaptive icon layers (108 dp canvas, content inside 66 dp safe zone)
fg_scale = 0.64
fg = f'<g transform="translate({512 - 512 * fg_scale} {512 - 512 * fg_scale + 20}) scale({fg_scale})">{badge_content("color")}</g>'
write('android-adaptive-foreground.svg', svg(1024, 1024, fg, DEFS))
write('android-adaptive-background.svg', svg(1024, 1024,
      '<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#glow)"/>', DEFS))
write('android-adaptive-monochrome.svg', svg(1024, 1024,
      f'<g transform="translate({512 - 512 * fg_scale} {512 - 512 * fg_scale + 20}) scale({fg_scale})">{mono_content("#FFFFFF")}</g>', DEFS))

# 6. Favicon: simplified mark that stays readable at 16-32 px
fav_rt, _ = text_path('RT', 'black', 560, 512, 760, spacing=-0.03, anchor='middle')
write('favicon.svg', svg(1024, 1024,
      f'<rect x="0" y="0" width="1024" height="1024" rx="220" fill="url(#bg)"/>'
      f'<path d="M96 640 Q330 300 900 330 Q470 330 150 690 Z" fill="url(#red)"/>'
      f'<path d="{fav_rt}" fill="#FFFFFF"/>'
      f'<rect x="150" y="840" width="724" height="56" rx="28" fill="{GREEN}"/>', DEFS))


# 7. Marketing backgrounds
def backdrop(W, H):
    k = H / 1024 * 1.6
    rows = furrows('url(#field)', clip=False)
    return (f'<rect width="{W}" height="{H}" fill="url(#bg)"/>'
            f'<rect width="{W}" height="{H}" fill="url(#glow)"/>'
            f'<g opacity="0.22" transform="translate({W - 1024 * k * 0.75} {H - 960 * k}) scale({k})">{rows}</g>'
            f'<path d="M0 {H - 6} H{W}" stroke="{RED}" stroke-width="12"/>')


SLOGAN = 'STRAIGHT LINES. EVERY PASS. EVERY ACRE.'


def banner(W, H, logo_w, slogan=True, cx=None, cy=None, name=''):
    body, lw, lh = horizontal('dark')
    sc = logo_w / lw
    cx = W / 2 if cx is None else cx
    cy = H / 2 if cy is None else cy
    block_h = lh * sc + (70 * sc if slogan else 0)
    top = cy - block_h / 2
    out = backdrop(W, H) + f'<g transform="translate({cx - logo_w / 2} {top}) scale({sc})">{body}</g>'
    if slogan:
        sd, _ = text_path(SLOGAN, 'heavy', 44 * sc, cx, top + lh * sc + 60 * sc, spacing=0.06, anchor='middle')
        out += f'<path d="{sd}" fill="{GREEN}"/>'
    write(name, svg(W, H, out, DEFS))


banner(1200, 630, 1000, name='social-og-1200x630.svg')
banner(1584, 396, 900, name='cover-linkedin-1584x396.svg', cx=1584 * 0.58)
banner(1640, 624, 1000, name='cover-facebook-1640x624.svg')
banner(2560, 1440, 1400, name='cover-youtube-2560x1440.svg')
banner(1024, 500, 860, name='playstore-feature-1024x500.svg')
banner(1920, 1080, 1300, name='presentation-title-1920x1080.svg')

# profile picture: content only, safe inside a circle crop
pp = 0.78
write('social-profile-1080.svg', svg(1080, 1080,
      f'<rect width="1080" height="1080" fill="url(#bg)"/><rect width="1080" height="1080" fill="url(#glow)"/>'
      f'<g transform="translate({540 - 512 * pp} {540 - 512 * pp + 10}) scale({pp})">{badge_content("color")}</g>',
      DEFS))

print('written:', sorted(p.name for p in OUT.iterdir()))
