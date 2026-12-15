import pathlib, shutil, io
import cairosvg
from PIL import Image, ImageDraw

B = pathlib.Path(__file__).parent.parent / 'build'
SVG = B / 'svg'
PKG = B / 'RT-Smart-Steer-X1-PRO-Logo-Package'
if PKG.exists(): shutil.rmtree(PKG)

def png(name, out, w=None, h=None):
    out.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(url=str(SVG / f'{name}.svg'), write_to=str(out), output_width=w, output_height=h)

def img(name, w):
    return Image.open(io.BytesIO(cairosvg.svg2png(url=str(SVG / f'{name}.svg'), output_width=w))).convert('RGBA')

# 01 Logo — vector + PNG + PDF
logos = ['logo-horizontal-dark', 'logo-horizontal-light', 'logo-horizontal-white', 'logo-horizontal-black',
         'logo-stacked-dark', 'logo-stacked-light',
         'wordmark-dark', 'wordmark-light', 'wordmark-white', 'wordmark-black']
for n in logos:
    d = PKG / '01-Logo' / ('Horizontal' if 'horizontal' in n else 'Stacked' if 'stacked' in n else 'Wordmark')
    d.mkdir(parents=True, exist_ok=True)
    shutil.copy(SVG / f'{n}.svg', d / f'{n}.svg')
    png(n, d / f'{n}-1000px.png', w=1000)
    png(n, d / f'{n}-3000px.png', w=3000)
    cairosvg.svg2pdf(url=str(SVG / f'{n}.svg'), write_to=str(d / f'{n}.pdf'))

# 02 Icon
d = PKG / '02-Icon'
for n in ['icon', 'icon-white', 'icon-black', 'icon-square', 'favicon']:
    d.mkdir(parents=True, exist_ok=True)
    shutil.copy(SVG / f'{n}.svg', d / f'{n}.svg')
    png(n, d / f'{n}-1024px.png', w=1024)
for s in (512, 256, 128, 64):
    png('icon', d / f'icon-{s}px.png', w=s)
cairosvg.svg2pdf(url=str(SVG / 'icon.svg'), write_to=str(d / 'icon.pdf'))

# 03 Android app icons (drop-in res/ folders)
a = PKG / '03-Android-App-Icons' / 'res'
dens = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for k, f in dens.items():
    m = a / f'mipmap-{k}'
    m.mkdir(parents=True, exist_ok=True)
    s = int(48 * f)
    png('icon', m / 'ic_launcher.png', w=s)
    sq = img('icon-square', s)
    mask = Image.new('L', (s, s), 0); ImageDraw.Draw(mask).ellipse((0, 0, s - 1, s - 1), fill=255)
    r = Image.new('RGBA', (s, s), (0, 0, 0, 0)); r.paste(sq, (0, 0), mask); r.save(m / 'ic_launcher_round.png')
    fs = int(108 * f)
    png('android-adaptive-foreground', m / 'ic_launcher_foreground.png', w=fs)
    png('android-adaptive-background', m / 'ic_launcher_background.png', w=fs)
    png('android-adaptive-monochrome', m / 'ic_launcher_monochrome.png', w=fs)
any_ = a / 'mipmap-anydpi-v26'; any_.mkdir(parents=True, exist_ok=True)
xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
'''
(any_ / 'ic_launcher.xml').write_text(xml)
(any_ / 'ic_launcher_round.xml').write_text(xml)
png('icon-square', PKG / '03-Android-App-Icons' / 'playstore-icon-512.png', w=512)
png('playstore-feature-1024x500', PKG / '03-Android-App-Icons' / 'playstore-feature-graphic-1024x500.png', w=1024)

# 04 Website icons
w = PKG / '04-Website'
w.mkdir(parents=True, exist_ok=True)
shutil.copy(SVG / 'favicon.svg', w / 'favicon.svg')
ico = img('favicon', 256)
ico.save(w / 'favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
png('icon-square', w / 'apple-touch-icon.png', w=180)
png('icon', w / 'icon-192.png', w=192)
png('icon', w / 'icon-512.png', w=512)
png('icon-square', w / 'icon-maskable-512.png', w=512)
png('social-og-1200x630', w / 'og-image-1200x630.png', w=1200)
(w / 'head-snippet.html').write_text('''<link rel="icon" href="/favicon.ico" sizes="48x48">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<meta property="og:image" content="/og-image-1200x630.png">
<meta name="theme-color" content="#07182E">
''')

# 05 Social media
sm = PKG / '05-Social-Media'
for n, wpx in [('social-profile-1080', 1080), ('social-og-1200x630', 1200), ('cover-linkedin-1584x396', 1584),
               ('cover-facebook-1640x624', 1640), ('cover-youtube-2560x1440', 2560),
               ('presentation-title-1920x1080', 1920)]:
    png(n, sm / f'{n}.png', w=wpx)

print('files:', sum(1 for p in PKG.rglob('*') if p.is_file()))
