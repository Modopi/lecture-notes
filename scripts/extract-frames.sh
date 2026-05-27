#!/usr/bin/env bash
# 강의 영상에서 지정 시점 프레임을 PNG로 추출 (macOS/Linux).
# lecture-note 파이프라인 2.5단계용. Windows는 extract-frames.ps1 사용.
#
# 사용법:
#   extract-frames.sh <video> <outdir> <prefix> <stamp...>
#   stamp: 초("1200") 또는 "mm:ss" / "hh:mm:ss"
#
# ffmpeg 부재·음성 전용·파일 없음 시 경고만 남기고 graceful skip(exit 0).
set -u

if [ "$#" -lt 4 ]; then
  echo "usage: extract-frames.sh <video> <outdir> <prefix> <stamp...>" >&2
  exit 0
fi

video="$1"; outdir="$2"; prefix="$3"; shift 3
stamps=("$@")

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "WARN: ffmpeg를 찾을 수 없음 -> 프레임 추출 건너뜀." >&2
  exit 0
fi

# 음성 전용 컨테이너 제외
ext="${video##*.}"
case "$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')" in
  m4a|mp3|wav|aac|flac|ogg)
    echo "WARN: 음성 전용 파일이라 프레임 없음: $video -> 건너뜀." >&2
    exit 0 ;;
esac

if [ ! -e "$video" ]; then
  echo "WARN: 영상 파일을 찾을 수 없음: $video -> 건너뜀." >&2
  exit 0
fi

mkdir -p "$outdir"

to_sec() {
  case "$1" in
    *:*:*) IFS=: read -r h m s <<<"$1"; echo $(( 10#$h*3600 + 10#$m*60 + 10#${s%%.*} )) ;;
    *:*)   IFS=: read -r m s <<<"$1";  echo $(( 10#$m*60 + 10#${s%%.*} )) ;;
    *)     echo "${1%%.*}" ;;
  esac
}

for st in "${stamps[@]}"; do
  sec="$(to_sec "$st")"
  out="${outdir}/${prefix}_t${sec}.png"
  ffmpeg -nostdin -loglevel error -ss "$sec" -i "$video" -frames:v 1 -q:v 2 "$out" -y 2>/dev/null
  if [ -f "$out" ]; then
    echo "$out"
  else
    echo "WARN: 프레임 추출 실패(시점 ${sec}s): $video" >&2
  fi
done
