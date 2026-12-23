{ lib
, stdenvNoCC
, fetchurl
, imagemagick
, librsvg
, python3
, themeName ? "nix-spin"
, primaryHex ? "#77b6e1"
, secondaryHex ? "#4d6fb7"
, bgHex ? "#000000"
, frames ? 36
, size ? 256
, bgColor ? "none"
, logoFile ? null
, logoHeight ? 48
, labelText ? ""
, labelFont ? null
, labelSize ? 32
, labelColor ? primaryHex
}:

let
  snowflakeSvg = fetchurl {
    url = "https://raw.githubusercontent.com/NixOS/nixos-artwork/9d2cdedd73d64a068214482902adea3d02783ba8/logo/nix-snowflake-colours.svg";
    hash = "sha256-43taHBHoFJbp1GrwSQiVGtprq6pBbWcKquSTTM6RLrI=";
  };

  hexToRgb = hex:
    let
      clean = lib.strings.removePrefix "#" hex;
      byte = offset: (builtins.fromTOML "v = 0x${lib.strings.substring offset 2 clean}").v;
      norm = offset: builtins.toString ((byte offset) / 255.0);
    in
      "${norm 0}, ${norm 2}, ${norm 4}";

  bgRgb = hexToRgb bgHex;
  hasLogo = logoFile != null;
  hasLabel = labelText != "";
in
stdenvNoCC.mkDerivation {
  pname = "plymouth-theme-${themeName}";
  version = "0.1.0";

  nativeBuildInputs = [ imagemagick librsvg python3 ];
  dontUnpack = true;

  buildPhase = ''
    runHook preBuild
    mkdir -p work frames

    # 1. Recolor the two base arm paths; all <use> clones inherit their color
    python3 - "${snowflakeSvg}" work/snowflake.svg "${primaryHex}" "${secondaryHex}" <<'PY'
import re, sys, xml.etree.ElementTree as ET

src, dst, c1, c2 = sys.argv[1:]
SVG_NS = "http://www.w3.org/2000/svg"
XLINK_NS = "http://www.w3.org/1999/xlink"
ET.register_namespace("", SVG_NS)
ET.register_namespace("xlink", XLINK_NS)

tree = ET.parse(src)
root = tree.getroot()

color_map = {
    "path3336-6": c1,
    "path4260-0": c2,
       }

def set_solid_fill(el, color):
    el.set("fill", color)
    style = el.get("style", "")
    if style:
        style = re.sub(r"(^|;)\s*fill\s*:[^;]*", "", style).strip(";")
        style = f"{style};fill:{color}" if style else f"fill:{color}"
        el.set("style", style)

for el in root.iter():
    el_id = el.get("id")
    if el_id in color_map:
        set_solid_fill(el, color_map[el_id])
        print(f"Set {el_id} -> {color_map[el_id]}")

tree.write(dst, encoding="utf-8", xml_declaration=True)
PY

    # 2. Rasterize, trim asymmetry, and center on a transparent square canvas
    fitSize=$(( ${toString size} * 65 / 100 ))
    padSize=$(( ${toString size} * 3 / 2 ))
    halfPad=$(awk -v p="$padSize" 'BEGIN { printf "%.6f", p / 2.0 }')

    rsvg-convert -w "$fitSize" -h "$fitSize" work/snowflake.svg -o work/snowflake-raw.png
    magick work/snowflake-raw.png \
      -alpha set \
      -trim +repage \
      -background none \
      -gravity center \
      -extent "''${padSize}x''${padSize}" \
      +repage \
      PNG32:work/base.png

    # 3. Rotate around exact canvas center, keeping full RGBA alpha channel
    for i in $(seq 0 $(( ${toString frames} - 1 ))); do
      angle=$(awk -v i="$i" -v n="${toString frames}" 'BEGIN { printf "%.6f", (i * 360.0) / n }')
      idx=$(printf "%03d" "$i")

      magick work/base.png \
        -alpha set \
        -background none \
        -virtual-pixel transparent \
        -distort SRT "''${halfPad},''${halfPad} 1 $angle" \
        +repage \
        -gravity center \
        -extent "${toString size}x${toString size}" \
        +repage \
        "PNG32:frames/frame-$idx.png"

      if [ "${bgColor}" != "none" ]; then
        magick -size "${toString size}x${toString size}" "xc:${bgColor}" \
          "frames/frame-$idx.png" \
          -compose Over \
          -composite \
          "PNG32:frames/frame-$idx.png"
      fi
    done

    # Optional: 4. Static distro logo
    ${lib.optionalString hasLogo ''
      case "${toString logoFile}" in
        *.svg)
          rsvg-convert -h ${toString logoHeight} "${logoFile}" -o work/logo.png
          ;;
        *)
          magick "${logoFile}" -resize "x${toString logoHeight}" PNG32:work/logo.png
          ;;
      esac
    ''}

    # Optional: 5. Pre-rendered custom text with custom font
    ${lib.optionalString hasLabel ''
      export XDG_CACHE_HOME="$PWD/cache"
      mkdir -p "$XDG_CACHE_HOME/fontconfig"
      FONT_ARG=""
      ${lib.optionalString (labelFont != null) ''
        FONT_ARG="-font ${lib.escapeShellArg (toString labelFont)}"
      ''}
      magick -background none \
        -fill "${labelColor}" \
        $FONT_ARG \
        -pointsize ${toString labelSize} \
        label:${lib.escapeShellArg labelText} \
        -trim +repage \
        PNG32:work/label.png
    ''}

    # Solid background tile for guaranteed rendering in Plymouth script
    magick -size 16x16 "xc:${bgHex}" work/bg.png

    # 6. Plymouth descriptor + script
    cat > work/${themeName}.plymouth <<EOF
[Plymouth Theme]
Name=${themeName}
Description=Stylix-tinted spinning NixOS snowflake
ModuleName=script

[script]
ImageDir=$out/share/plymouth/themes/${themeName}
ScriptFile=$out/share/plymouth/themes/${themeName}/${themeName}.script
EOF

    cat > work/${themeName}.script <<EOF
Window.SetBackgroundTopColor(${bgRgb});
Window.SetBackgroundBottomColor(${bgRgb});

bg_raw = Image("bg.png");
bg_sprite = Sprite();

frames_count = ${toString frames};
frames = [];

for (i = 0; i < frames_count; i++) {
  if (i < 10) {
    prefix = "00";
  } else if (i < 100) {
    prefix = "0";
  } else {
    prefix = "";
  }
  frames[i] = Image("frame-" + prefix + i + ".png");
     }

sprite = Sprite();
sprite.SetImage(frames[0]);

${lib.optionalString hasLogo ''
logo_img = Image("logo.png");
logo_sprite = Sprite(logo_img);
''}

${lib.optionalString hasLabel ''
label_img = Image("label.png");
label_sprite = Sprite(label_img);
''}

frame_idx = 0;
tick = 0;
last_w = 0;
last_h = 0;

fun refresh_callback () {
  screen_w = Window.GetWidth();
  screen_h = Window.GetHeight();

  if (screen_w != last_w || screen_h != last_h) {
    bg_scaled = bg_raw.Scale(screen_w, screen_h);
    bg_sprite.SetImage(bg_scaled);
    bg_sprite.SetPosition(0, 0, 0);

    w = frames[0].GetWidth();
    h = frames[0].GetHeight();
    visible_h = h * 0.78;

    total_h = visible_h;
    ${lib.optionalString hasLogo ''
    lw = logo_img.GetWidth();
    lh = logo_img.GetHeight();
    total_h = total_h + 16 + lh;
    ''}
    ${lib.optionalString hasLabel ''
    tw = label_img.GetWidth();
    th = label_img.GetHeight();
    total_h = total_h + 12 + th;
    ''}

    start_y = screen_h / 2 - total_h / 2;
    spinner_y = start_y - (h - visible_h) / 2;
    sprite.SetPosition(screen_w / 2 - w / 2, spinner_y, 10);
    next_y = start_y + visible_h + 16;

    ${lib.optionalString hasLogo ''
    logo_sprite.SetPosition(screen_w / 2 - lw / 2, next_y, 10);
    next_y = next_y + lh + 12;
    ''}

    ${lib.optionalString hasLabel ''
    label_sprite.SetPosition(screen_w / 2 - tw / 2, next_y, 10);
    ''}

    last_w = screen_w;
    last_h = screen_h;
  }

  tick++;
  if (tick % 2 == 0) {
    frame_idx = (frame_idx + 1) % frames_count;
    sprite.SetImage(frames[frame_idx]);
  }
}

Plymouth.SetRefreshFunction(refresh_callback);
EOF
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    themeDir="$out/share/plymouth/themes/${themeName}"
    mkdir -p "$themeDir"
    cp work/${themeName}.plymouth "$themeDir/"
    cp work/${themeName}.script "$themeDir/"
    cp work/bg.png "$themeDir/"
    ${lib.optionalString hasLogo ''cp work/logo.png "$themeDir/"''}
    ${lib.optionalString hasLabel ''cp work/label.png "$themeDir/"''}
    cp frames/*.png "$themeDir/"
    runHook postInstall
  '';
  meta = {
    description = "Spinning NixOS snowflake Plymouth theme";
    platforms = lib.platforms.linux;
    license = lib.licenses.gpl3Only;
  };
}   
