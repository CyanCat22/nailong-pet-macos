#!/bin/bash
# 从上游桌宠项目获取奶龙动画帧（个人自用）
# 下载后自动压缩为 259×359 / 256 色（需 python3 + Pillow）
set -e
cd "$(dirname "$0")/.."

UPSTREAM="mmexile/nailong-pet"
RAW="https://raw.githubusercontent.com/$UPSTREAM/HEAD/assets"
MIRROR="https://gh-proxy.com/https://raw.githubusercontent.com/$UPSTREAM/HEAD/assets"

declare -a EMOS=("idle:58" "laugh:68" "cry:39" "smile:9")

fetch() { # $1=url $2=out
  curl -sL --max-time 40 --retry 2 -o "$2" "$1"
}

mkdir -p /tmp/nailong-raw
for item in "${EMOS[@]}"; do
  emo="${item%%:*}"; count="${item##*:}"
  mkdir -p "/tmp/nailong-raw/$emo"
  for i in $(seq 1 $count); do
    n=$(printf "%s_%02d.png" "$emo" "$i")
    out="/tmp/nailong-raw/$emo/$n"
    [ -s "$out" ] && continue
    echo "↓ $emo/$n"
    fetch "$RAW/$emo/$n" "$out" || fetch "$MIRROR/$emo/$n" "$out" || { echo "✗ 下载失败 $n"; exit 1; }
  done
done

# 压缩优化（可选，需 Pillow）
if python3 -c "import PIL" 2>/dev/null; then
  python3 - <<'EOF'
import os
from PIL import Image
for emo in ["idle","laugh","cry","smile"]:
    os.makedirs(f"assets/{emo}", exist_ok=True)
    for f in sorted(os.listdir(f"/tmp/nailong-raw/{emo}")):
        im = Image.open(f"/tmp/nailong-raw/{emo}/{f}").convert("RGBA")
        im = im.resize((259,359), Image.LANCZOS)
        im.quantize(colors=256, method=Image.Quantize.FASTOCTREE).save(f"assets/{emo}/{f}", optimize=True)
print("✅ assets/ 已生成并压缩")
EOF
else
  echo "ℹ 未安装 Pillow，直接拷贝原图（较大但可用）。安装: pip3 install Pillow"
  for emo in idle laugh cry smile; do mkdir -p "assets/$emo"; cp /tmp/nailong-raw/$emo/*.png "assets/$emo/"; done
fi

echo "✅ 素材就绪，运行 ./build.sh 构建"
