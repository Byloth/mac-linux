#!/usr/bin/python3 -I
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds the "mac-linux" Plymouth theme into a directory: the firmware's logo kept in place during
# the splash, a spinner below it, the distribution's logo at the bottom.
#
#   build-theme.py OUTDIR [--logo LOGO.png] [--screen-height 1800]
#
# Nothing is shipped as an image: everything is generated here.
#  - Spinner and end animation: drawn by this script at twice the size of Fedora's "spinner" theme
#    (upscaling Fedora's 32 px frames looked stair-stepped on a Retina panel), 60 frames per turn.
#  - Distribution logo (watermark.png): rendered from the vector files of the installed fedora-logos
#    package. That logo is a trademark of its owner; this script only renders your installed copy.
#  - The other images (dialog, lock, keyboard, …): Fedora's "spinner" theme, pixels doubled.
#  - The firmware's logo (bgrt-fallback.png): NOT included and not drawn here. Pass your own with
#    --logo: a PNG of the logo as your firmware shows it, at its real size in panel pixels, on black
#    (on the MacBookPro11,5 the logo is 155x189 px in the centre of the 2880x1800 panel). Without
#    --logo the theme has no logo: spinner and distribution mark only.
#
# The theme is meant for DeviceScale=1 in /etc/plymouth/plymouthd.conf: its images are already at
# the panel's resolution, and at scale 2 the logo would not land on the firmware's.
#
# Needs: python3-pillow, ImageMagick ("magick"), the plymouth "spinner" and "bgrt" themes, fedora-logos.
import argparse, glob, math, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFilter

ap = argparse.ArgumentParser()
ap.add_argument("outdir")
ap.add_argument("--logo", help="PNG of the firmware's logo at its real size, on black")
ap.add_argument("--screen-height", type=int, default=1800, help="height of the panel in pixels")
args = ap.parse_args()
T = os.path.abspath(args.outdir)
NAME = "mac-linux"
SP = "/usr/share/plymouth/themes/spinner"
BGRT = "/usr/share/plymouth/themes/bgrt/bgrt.plymouth"
LOGOS = "/usr/share/fedora-logos"
for need in (SP, BGRT, LOGOS):
    if not os.path.exists(need):
        sys.exit("missing: " + need)
os.makedirs(T, exist_ok=True)

# --- Fedora's spinner theme at 2x (doubled pixels); the spinner frames are redrawn further down
for f in sorted(glob.glob(SP + "/*.png")):
    n = os.path.basename(f)
    if n == "watermark.png" or n.startswith(("throbber-", "animation-")):
        continue
    im = Image.open(f)
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(T, n))

# --- the theme file, from Fedora's "bgrt" theme
cfg = open(BGRT).read()
def sub(a, b):
    global cfg
    if a not in cfg:
        sys.exit("the installed bgrt theme is not the one this script was written for: no %r" % a)
    cfg = cfg.replace(a, b)
sub("ImageDir=/usr/share/plymouth/themes//spinner", "ImageDir=/usr/share/plymouth/themes/" + NAME)
sub("VerticalAlignment=.7\n", "VerticalAlignment=.625\n")
sub("Description=Jimmac's spinner theme using the ACPI BGRT graphics as background",
    "Description=Firmware logo kept during the splash on Macs (which have no ACPI BGRT); 2x assets for DeviceScale=1")
sub("Name=BGRT\n", "Name=Mac Linux\n")
# The end animation (the spinner closes and fades) in every phase: it is Plymouth's default, which
# Fedora turns off in its themes.
sub("UseEndAnimation=false", "UseEndAnimation=true")
sub("Font=Cantarell 12", "Font=Cantarell 24")
sub("TitleFont=Cantarell Light 30", "TitleFont=Cantarell Light 60")
open(os.path.join(T, NAME + ".plymouth"), "w").write(cfg)

# --- the firmware's logo, if given. The firmware draws its logo in the centre of the screen.
# Plymouth centres bgrt-fallback.png horizontally and puts its top at
#   screen_height * 382 / 1000 - image_height / 2      (integer arithmetic)
# so the logo goes at the bottom of a taller black image, with the padding that makes its middle
# land on the middle of the screen. The logo must be centred in the PNG you pass.
if args.logo:
    logo = Image.open(args.logo).convert("RGB")
    SH = args.screen_height
    def miss(pad):
        top = SH * 382 // 1000 - (logo.height + pad) // 2
        return abs(top + pad + logo.height / 2 - SH / 2) if top >= 0 else 1e9
    pad = min(range(0, SH), key=miss)
    canvas = Image.new("RGB", (logo.width, logo.height + pad), (0, 0, 0))
    canvas.paste(logo, (0, pad))
    canvas.save(os.path.join(T, "bgrt-fallback.png"))

# --- distribution logo at 2x: the blue bubble with a white "f" (in fedora_logo.svg the "f" is a
# transparent hole) and white text (from fedora_logo_darkbackground.svg). White goes only into the
# hole, so that the bubble's soft edge fades into black instead of showing a white halo.
with tempfile.TemporaryDirectory() as tmp:
    png = {}
    for name, svg in (("light", "fedora_logo.svg"), ("dark", "fedora_logo_darkbackground.svg")):
        png[name] = os.path.join(tmp, name + ".png")
        subprocess.run(["magick", "-background", "none", "-density", "600", os.path.join(LOGOS, svg),
                        "-trim", "-resize", "298x", png[name]], check=True)
    light = Image.open(png["light"]).convert("RGBA"); dark = Image.open(png["dark"]).convert("RGBA")
    B = 86                                   # end of the bubble (first empty column)
    b = light.crop((0, 0, B, light.height))
    clear = b.getchannel("A").point(lambda v: 255 if v < 128 else 0)
    m = Image.new("L", (b.width + 2, b.height + 2), 255); m.paste(clear, (1, 1))
    ImageDraw.floodfill(m, (0, 0), 128)      # transparent area connected to the outside
    hole = m.crop((1, 1, b.width + 1, b.height + 1)).point(lambda v: 255 if v == 255 else 0)
    inside = hole.filter(ImageFilter.MaxFilter(5))
    white = Image.new("RGBA", b.size, (255, 255, 255, 0)); white.putalpha(inside)
    white.alpha_composite(b)
    out = dark.copy(); out.paste(white, (0, 0))
    out.save(os.path.join(T, "watermark.png"))

# --- spinner (64 px) and end animation. Geometry and colours measured on Fedora's frames: a grey
# ring (124,124,124, alpha 62), inner radius ~6.6 px and outer ~11.5 px at 1x; an opaque white arc
# with rounded ends, ~120 degrees long. Rendered with 8x supersampling.
SIZE, SS = 64, 8
C = (SIZE / 2) * SS                       # centre (31.5 px at 1x of 32 → 32 at 64 px, in continuous coordinates)
RI, RO = 6.6 * 2 * SS, 11.5 * 2 * SS
SPAN, STEP = 120.0, 12.0
RM, HW = (RI + RO) / 2, (RO - RI) / 2           # mean radius and half thickness
CAP = math.degrees(HW / RM)                      # angle taken by each rounded end

def ring(draw, a0, a1, color):
    box_o = [C - RO, C - RO, C + RO, C + RO]
    draw.pieslice(box_o, a0, a1, fill=color)

def frame(k, opacity=1.0, step=STEP):
    """Frame with the arc at step k (1 = start position), step degrees per step, global opacity."""
    big = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse([C - RO, C - RO, C + RO, C + RO], fill=(124, 124, 124, 62))
    mid = 128.5 + (1 - 8) * STEP + (k - 1) * step
    a0, a1 = mid - SPAN / 2 + CAP, mid + SPAN / 2 - CAP   # straight part, without the ends
    ring(d, a0, a1, (255, 255, 255, 255))
    d.ellipse([C - RI, C - RI, C + RI, C + RI], fill=(0, 0, 0, 0))   # transparent centre hole
    for a in (a0, a1):                                    # rounded ends
        x, y = C + RM * math.cos(math.radians(a)), C + RM * math.sin(math.radians(a))
        d.ellipse([x - HW, y - HW, x + HW, y + HW], fill=(255, 255, 255, 255))
    im = big.resize((SIZE, SIZE), Image.LANCZOS)
    if opacity < 1.0:
        a = im.getchannel("A").point(lambda v: round(v * opacity))
        im.putalpha(a)
    return im

# Spinner: 60 frames of 6° per turn. ply-throbber does one turn every 2 s (THROBBER_DURATION) and
# redraws 30 times per second, picking the frame from the elapsed time: with Fedora's 30 frames
# each one stayed on screen for two redraws (15 fps effective); with 60 it is 30 fps, like the
# end animation, at the same speed of 180°/s.
for f in os.listdir(T):
    if f.startswith("throbber-"):
        os.remove(os.path.join(T, f))
for k in range(1, 61):
    frame(k, step=6.0).save(os.path.join(T, "throbber-%04d.png" % k))

# End animation (UseEndAnimation), "closing" variant (the user's choice, not Fedora's), 36 frames
# at 30 fps:
#  - the arc's TAIL keeps turning at the spinner speed (6° per frame = 180°/s);
#  - the HEAD accelerates (ease-in: same speed as the tail at frame 1, no jump) and the arc grows
#    until it closes within the first 2/3 (frame 24). For a real closure the head goes past the
#    full turn by the whole extent of the two rounded ends (2 × CAP) plus a margin: the ends
#    overlap and from there on the ring is solid white, with no notches;
#  - the fade-out is linear over all 36 frames (3/3).
def white_arc(d, a0, a1):
    """White arc from a0 to a1 (degrees, a1 > a0) with rounded ends; full ring if it covers everything."""
    if a1 - a0 >= 360.0:
        d.ellipse([C - RO, C - RO, C + RO, C + RO], fill=(255, 255, 255, 255))
        return
    ring(d, a0, a1, (255, 255, 255, 255))
    for a in (a0, a1):
        x, y = C + RM * math.cos(math.radians(a)), C + RM * math.sin(math.radians(a))
        d.ellipse([x - HW, y - HW, x + HW, y + HW], fill=(255, 255, 255, 255))

def frame_arc(tail, span, opacity):
    big = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse([C - RO, C - RO, C + RO, C + RO], fill=(124, 124, 124, 62))
    white_arc(d, tail + CAP, tail + span - CAP)   # straight part; the rounded ends add CAP
    d.ellipse([C - RI, C - RI, C + RI, C + RI], fill=(0, 0, 0, 0))   # transparent centre hole
    im = big.resize((SIZE, SIZE), Image.LANCZOS)
    if opacity < 1.0:
        im.putalpha(im.getchannel("A").point(lambda v: round(v * opacity)))
    return im

TAIL1 = 128.5 + (1 - 8) * STEP - SPAN / 2      # arc tail in spinner frame 1
N, CLOSE = 36, 24
SPAN_CLOSED = 360.0 + 2 * CAP + 4.0            # past a full turn: rounded ends covered + 4° margin
for k in range(1, N + 1):
    tail = TAIL1 + (k - 1) * 6.0
    t = min(1.0, (k - 1) / (CLOSE - 1))
    span = SPAN + (SPAN_CLOSED - SPAN) * t * t   # ease-in: the head accelerates
    opacity = (N - k) / (N - 1.0)
    frame_arc(tail, span, opacity).save(os.path.join(T, "animation-%04d.png" % k))


print(len(os.listdir(T)), "files in", T, "" if args.logo else "(no firmware logo: see --logo)")
