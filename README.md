# lecture-notes

> **English summary** — A [Claude Code](https://claude.com/claude-code) plugin that turns lecture-recording transcripts (Whisper-style diarized `.txt`) into clean, high-density **Notion-ready Markdown** study notes. A multi-agent pipeline (outliner → parallel writers → verifier) guarantees zero content loss, cross-references course materials to fix STT errors, and — when a matching video exists — extracts diagram/board frames to enrich the notes. Prompts and output are **Korean-oriented**. Requires Claude Code; `ffmpeg` is optional (for video frames); Notion is optional (for import).

강의 녹음 **전사본(.txt)** 을 **공지 / 학습정리 / 사담** 3종 Notion 호환 마크다운으로 정리하는 Claude Code 플러그인. 멀티에이전트 파이프라인으로 **내용 누락 없이 고정보밀도**로 작성하고, 같은 주차 강의자료를 교차참조해 STT 오류를 교정하며, 대응 영상이 있으면 도형·판서 프레임을 추출해 보강함.

---

## 무엇을 만드나

한 차시당 최대 3종 문서를 각각 독립 `.md`로 생성:

| 문서 | 접미사 | 내용 |
|---|---|---|
| 강의 공지 | `_공지` | 행정·과제·시험·일정 안내 |
| 학습 내용 정리 | `_학습정리`(분할 시 `_1`,`_2`…) | 학술 본론(개념·유도·예제·점검명제) |
| 기타 사담 | `_사담` | 진로조언·일화 등 |

산출물은 Notion `Settings → Import → Text & Markdown` 임포트를 전제로 KaTeX·콜아웃·표 등 Notion-flavored 마크다운으로 작성됨.

## 요구사항

- **Claude Code** (필수).
- **전사본 형식**: 화자 분리 + 타임스탬프가 있는 텍스트. 예:
  ```
  [SPEAKER_00] [1.65s - 30.50s] 오늘은 파동을 다룹니다
  ```
  (Whisper + diarization 산출물 기준. 타임스탬프가 있으면 커버리지·프레임 기능이 더 정확해짐.)
- **ffmpeg** (선택): 영상 프레임 추출 기능에 필요.
- **Notion** (선택): 산출 `.md`를 임포트해 쓰는 워크플로.

## 설치

```text
/plugin marketplace add Modopi/lecture-notes
/plugin install lecture-notes
/reload-plugins
```

> `Modopi/lecture-notes`는 이 저장소의 `깃헙사용자/저장소명`. 본인 저장소 경로에 맞게 바꿔 쓰면 됨.
> 로컬 개발 설치: `/plugin marketplace add <이 폴더의 절대경로>` (경로에 공백·비ASCII가 없어야 안정적).

## 사용법

```text
/lecture-note "<전사본 파일 경로>"
```
또는 자연어로 — "○○ 12주차 23차시 전사본 정리해줘" 처럼 말하면 `lecture-note` 스킬이 자동 활성화됨.

## 파이프라인

```
0. 식별        전사본 → 과목·주차·차시 파싱, 출력 위치·자료·직전 차시·대응 영상 탐색
1. 아웃라인     lecture-outliner: 전사본 전체 스캔 → 커버리지 원장(모든 구간 분류 = 누락 방지)
2. 문서 계획    학습정리 분할 수·공지/사담 유무 결정
2.5 프레임(선택) 영상이 있고 시각 의존 구간이면 해당 시점 프레임 추출(scripts/)
3. 병렬 작성    lecture-writer × N: 문서별 작성. 자료 교차참조·직전차시 연속성·프레임 활용
4. 검증·패치    lecture-verifier: 커버리지 누락 + Notion 마크다운 린트 → 보정
```

메인 컨텍스트는 대형 전사본을 직접 읽지 않고 서브에이전트에 위임함(컨텍스트 절약 + 누락 방지).

## 워크스페이스 설정 (선택)

기본적으로는 **설정 없이도** 동작함 — 전사본 파일명에서 과목·주차·차시를 추론하고, 출력은 다음 우선순위로 결정:

1. 워크스페이스에 과목↔폴더/입출력 규칙을 정의한 설정(예: 프로젝트 루트 `CLAUDE.md`)이 있으면 그것을 따름.
2. 전사본 근처에 과목 폴더(`강의정리/` 포함)가 있으면 그 기존 컨벤션을 따름.
3. 그 외에는 `lecture-notes/{과목}/{주차}/` 에 새로 생성.

여러 과목을 체계적으로 관리하려면 [`templates/CLAUDE.md.example`](templates/CLAUDE.md.example)를 워크스페이스 루트에 `CLAUDE.md`로 복사해 과목 매핑·입출력 규칙을 채워 쓰면 됨.

## 영상 프레임 보강 (선택)

전사본에 대응하는 **영상**(`.mp4`/`.mkv`/`.mov`)이 있고 전사 텍스트만으로 도형·판서 이해가 어려운 구간이면, 해당 시점 프레임을 추출해 작성자가 도형을 텍스트/표/KaTeX로 재현함.

- 추출 스크립트: `scripts/extract-frames.ps1` (Windows) / `scripts/extract-frames.sh` (macOS·Linux). `ffmpeg` 필요.
- 프레임은 각 출력 폴더의 `_frames/`에 보관됨. **Notion에 임베드되지는 않음**(Notion 임포트는 로컬 이미지 미지원) — 도형 이해·텍스트 재현용.
- 음성 전용(`.m4a` 등)은 프레임이 없어 자동으로 건너뜀.

## 커스터마이즈

작성 규칙은 스킬 reference에 분리돼 있음. 수정 후 `/reload-plugins`:

- `skills/lecture-note/references/notion-markdown.md` — 마크다운/KaTeX/콜아웃/금지 문법
- `skills/lecture-note/references/doc-structure.md` — 3종 문서 구조·학습정리 템플릿
- `skills/lecture-note/references/meta-propositions.md` — 시험 대비 점검명제
- `skills/lecture-note/references/pipeline.md` — 오케스트레이션 절차·원장 포맷

## 제약·한계

- 프롬프트·산출물이 **한국어 중심**. 영어 강의에도 동작하나 서술체는 한국어 기준.
- **PDF 교차참조**는 실행 환경에 PDF 렌더링 백엔드(poppler 등)가 있어야 본문까지 읽음. 없으면 챕터 파일명·표준 표기로 폴백(작성자가 "교재 미확인" 명시).
- 프레임 추출은 **영상 파일이 있을 때만**. 음성 전용은 불가.
- 한글 파일명 NFC/NFD 정규화 차이를 스크립트가 흡수하나, 가능하면 워크스페이스를 NFC로 유지 권장.

## 라이선스

[MIT](LICENSE) © Modopi
