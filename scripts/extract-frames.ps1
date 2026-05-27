<#
.SYNOPSIS
  강의 영상(.mp4 등)에서 지정 시점들의 프레임을 PNG로 추출한다.
  lecture-note 파이프라인 2.5단계(시각 자료 보강)에서 오케스트레이터가 호출.

.DESCRIPTION
  ffmpeg가 없거나 영상 파일이 없으면 경고만 남기고 graceful skip(빈 결과).
  음성 전용(.m4a/.mp3/.wav 등)은 프레임이 없으므로 추출하지 않는다.
  추출 PNG는 OutDir에 "<Prefix>_t<초>.png" 형식으로 저장한다.

  한글 파일명은 디스크가 NFD(분해형), 호출 인자가 NFC(조합형)로 불일치하는 경우가
  흔하므로(녹화/전사 파이프라인 특성), 파일 탐색은 정규화(FormC) 무관 매칭으로 수행한다.

.PARAMETER Video
  원본 영상 파일 경로(상대/절대 모두 허용).

.PARAMETER OutDir
  프레임 PNG를 저장할 디렉토리(없으면 생성). 보통 "{출력폴더}\_frames".

.PARAMETER Stamps
  추출 시점 배열. 정수/실수 초("1200") 또는 "mm:ss"/"hh:mm:ss" 형식 모두 허용.

.PARAMETER Prefix
  파일명 접두사(보통 차시 식별자, 예 "dyn27-1").

.EXAMPLE
  pwsh -File extract-frames.ps1 -Video "동역학 14주차 27-1차시.mp4" `
       -OutDir "DynamicMech\강의정리\14주차\_frames" -Stamps 1200,1450 -Prefix "dyn27-1"
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$Video,
  [Parameter(Mandatory = $true)][string]$OutDir,
  [Parameter(Mandatory = $true)][string[]]$Stamps,
  [string]$Prefix = "frame"
)

function Convert-StampToSeconds([string]$s) {
  $s = $s.Trim()
  if ($s -match '^[0-9]+(\.[0-9]+)?$') { return [double]$s }
  $parts = $s.Split(':')
  if ($parts.Count -eq 2) { return [double]$parts[0] * 60 + [double]$parts[1] }
  if ($parts.Count -eq 3) { return [double]$parts[0] * 3600 + [double]$parts[1] * 60 + [double]$parts[2] }
  throw "지원하지 않는 시점 형식: '$s' (초 또는 mm:ss / hh:mm:ss)"
}

# 한글 NFC/NFD 정규화 불일치에 강인한 파일 해석. 실제 on-disk 경로를 반환하거나 $null.
function Resolve-RealPath([string]$p) {
  if (Test-Path -LiteralPath $p) { return (Get-Item -LiteralPath $p).FullName }
  $dir = Split-Path -Parent $p
  if (-not $dir) { $dir = (Get-Location).Path }
  $leaf = Split-Path -Leaf $p
  if (-not (Test-Path -LiteralPath $dir)) { return $null }
  $leafC = $leaf.Normalize([Text.NormalizationForm]::FormC)
  $hit = Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name.Normalize([Text.NormalizationForm]::FormC) -eq $leafC } |
    Select-Object -First 1
  if ($hit) { return $hit.FullName }
  return $null
}

# ffmpeg 존재 확인
$ffmpeg = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ffmpeg) {
  Write-Warning "ffmpeg를 찾을 수 없음 → 프레임 추출을 건너뜀."
  return @()
}

# 영상 파일 해석 (정규화 무관)
$realVideo = Resolve-RealPath $Video
if (-not $realVideo) {
  Write-Warning "영상 파일을 찾을 수 없음: $Video → 건너뜀."
  return @()
}

# 음성 전용 컨테이너 제외
$audioOnly = @('.m4a', '.mp3', '.wav', '.aac', '.flac', '.ogg')
if ($audioOnly -contains ([IO.Path]::GetExtension($realVideo).ToLower())) {
  Write-Warning "음성 전용 파일이라 프레임 없음: $realVideo → 건너뜀."
  return @()
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$results = @()
foreach ($stamp in $Stamps) {
  try { $sec = Convert-StampToSeconds $stamp }
  catch { Write-Warning $_; continue }

  $secLabel = [int][math]::Floor($sec)
  $out = Join-Path $OutDir ("{0}_t{1}.png" -f $Prefix, $secLabel)

  # -ss 를 -i 앞에 두어 빠른 시킹. -frames:v 1 단일 프레임, -q:v 2 고품질.
  & $ffmpeg -nostdin -loglevel error -ss $sec -i $realVideo -frames:v 1 -q:v 2 $out -y 2>$null

  if (Test-Path -LiteralPath $out) {
    $results += $out
    Write-Output $out
  } else {
    Write-Warning ("프레임 추출 실패(시점 {0}s): {1}" -f $secLabel, $realVideo)
  }
}

return $results
