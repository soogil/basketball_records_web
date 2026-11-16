# Basketball Records Web

농구 동호회에서 사용할 **경기 기록 입력 웹 애플리케이션**입니다.  
경기 후에 각 선수의 출석, 경기 수, 승리 수, 승점을 빠르게 입력하면  
자동으로 누적 점수와 승률을 계산해주고, 기록을 저장/관리할 수 있습니다.

> ⚙️ Flutter Web + Firebase + Riverpod 기반으로 구현되었습니다.

## ✨ 주요 기능

- **선수 관리**
  - 선수 추가 / 삭제
  - 출석 점수, 승점, 누적 점수, 승률 등 기본 스탯 관리

- **경기 기록 입력**
  - 날짜별로 경기 기록 생성
  - 각 선수별로
    - 출석 점수
    - 총 경기 수
    - 승리 경기 수
    - 승점
  - 테이블 기반 UI로 한 화면에서 여러 선수 기록을 빠르게 입력

- **기록 관리**
  - 날짜별 기록 저장
  - 특정 날짜 기록 삭제
  - “해당 날짜에 실제 기록이 있는지” 체크하는 기능 (모두 0인 경우 필터링 등)

- **점수 계산 & 마일스톤 체크**
  - 출석 점수 + 승점 ⇒ `totalScore`, `accumulatedScore` 자동 반영
  - 누적 점수 구간별 마일스톤 달성 여부(`scoreAchieved`) 계산

## 🧱 기술 스택

- **Framework**
  - Flutter (Web)
- **State Management**
  - Riverpod
  - riverpod_annotation / riverpod_generator (codegen)
- **Firebase**
  - Firebase Core
  - Cloud Firestore – 선수 및 경기 기록 저장

## 개발 및 검증

로컬 FVM과 CI는 Flutter **3.35.2**를 사용합니다. 현재 Riverpod 2 코드 생성기는 더 최신 SDK의 구문과 호환되지 않으므로 `.fvmrc`의 버전으로 실행합니다.

```sh
fvm flutter pub get
fvm dart run build_runner build --delete-conflicting-outputs
fvm flutter analyze
fvm flutter test
npm test --prefix functions
fvm flutter build web --release
```

## 시즌 마감

자동 작업은 한국 시간 기준 직전 시즌을 마감합니다. GitHub Actions 수동 실행에서는 마감할 연도를 필수로 입력합니다. 로컬에서 실행할 때는 `FIREBASE_CREDENTIALS`에 서비스 계정 JSON을 설정하고 다음 명령에 종료된 시즌을 지정합니다.

```sh
cd functions
npm install
node archive_season.js --season 2025
```

백업·초기화·선수별 완료 표시를 같은 트랜잭션으로 저장합니다. 실패한 작업은 동일 연도로 재실행하면 완료한 선수부터 건너뛰고 이어서 처리합니다. 완료된 시즌을 다시 실행해도 현재 시즌 데이터를 초기화하지 않습니다. 진행 중에는 앱의 선수·기록 변경을 차단합니다. 상태는 `appState/currentSeason`, `seasons/{year}` 및 `seasons/{year}/archiveProgress/{playerId}`에 저장됩니다. 배포 전 실제 Firestore 접근 규칙에서 앱의 상태 문서 읽기 권한을 확인해야 합니다. 저장소에는 해당 규칙 파일이 없습니다.

예전 버전에서 부모 문서 없이 만든 백업은 앱이 2024년 이후 시즌을 읽기만 하여 탐색합니다. 전체 과거 시즌의 목록 문서만 복구하려면 다음 명령을 사용합니다. 백업 내용은 변경하지 않습니다.

```sh
node archive_season.js --repair-season-index
```

기존 백업의 완료 상태를 확인할 수 없는 경우 덮어쓰기를 거부합니다. 과거 버전에서 이미 일부만 초기화된 데이터는 별도 복구가 필요하며, 완료 상태를 추정해서 자동으로 다시 백업하지 않습니다.
