# 코드 리뷰 및 전체 수정 결과 (2026-11-16)

리뷰에서 발견한 11개 항목과 최초 요청한 기록 삭제 후 점수 달성 아이콘 오류를 모두 수정했다. 운영 DB 변경과 배포는 수행하지 않았다.

## 검토 범위와 변경

`lib/` 직접 작성 코드, 기존 테스트 전체, `functions/` 시즌 백업, 웹 진입점·매니페스트·Firebase 설정·GitHub Actions를 검토했다. Android/iOS 진입점과 빌드 설정은 정적 검토만 수행했다. 플랫폼 기본 템플릿·이미지·자동 생성 코드의 상세 로직과 모바일 빌드는 검토 범위에서 제외했다. 필요한 Riverpod 생성 코드는 재생성했다.

사용자의 기존 `analysis_options.yaml` 변경은 보존했다. `pubspec.lock`의 SDK 종속 패키지는 SDK 통일에 따라 재해결했으며, 직접 사용하는 SDK·JSON 의존성과 누락된 아이콘 폰트를 명시했다.

## 최초 요청: 점수 달성 아이콘과 기록 합계

삭제 시 누적 점수가 300 이상인지로 판단하던 잘못된 조건을 제거했다. 저장·삭제 모두 **남아 있는 최신 날짜 기록에서 300점 단위 경계를 통과했는지**로 달성 상태를 계산한다.

- 누적 610점인 선수가 15점 기록을 추가했다가 삭제해도 달성 아이콘이 켜지지 않는다.
- 달성 기록 다음의 기록을 삭제하면 직전 달성 아이콘을 복원한다. 마지막 기록까지 삭제하면 아이콘을 끈다.
- 화면에 남은 오래된 점수 대신 트랜잭션에서 읽은 현재 DB 점수와 기존 기록의 차이로 합계를 갱신한다.
- 같은 날짜 재저장·반복 삭제는 합계를 중복 증감시키지 않는다. 날짜순이 아닌 추가·삭제와 중복된 기존 기록도 검사한다.

주요 코드: `lib/core/api/firestore_api.dart`의 `updatePlayerRecords`, `removeRecordFromDate`, `_writeRecordChanges`, `_latestRecordAchieved`.
회귀: `test/api/record_operations_test.dart`의 22개 테스트.

## 리뷰 항목별 수정

| 번호 | 최초 문제 | 최종 변경 | 주요 파일 |
| --- | --- | --- | --- |
| 1 · P1 | 재실행·부분 실패 시 시즌 백업 덮어쓰기 | 선수별 백업·초기화·완료 표시를 한 트랜잭션으로 커밋. 중단 후 완료 지점부터 재개하며, 완료 시즌은 재실행해도 현재 데이터를 건드리지 않음. 수동 실행 연도 필수 | `lib/core/api/season_archive.dart`, `functions/archive_season.js`, 아카이브 워크플로 |
| 2 · P1 | 과거 시즌 화면에서 현재 데이터를 수정 | 화면·Presenter에서 과거 시즌 변경 차단. API에서도 현재 연도·유효한 날짜·미래 날짜·마감 상태·활성 시즌 확인 | `main_presenter.dart`, `player_detail_presenter.dart`, `record_add_presenter.dart`, `firestore_api.dart`, 관련 화면·위젯 |
| 3 · P1 | 부모 문서 없는 백업이 시즌 목록에서 누락 | 시즌 부모 문서와 마감 상태 저장. 기존 2024년 이후 백업은 읽기로 탐색. 전체 과거 시즌의 부모 목록 문서를 복구하는 명령 제공 | `firestore_api.dart`, `season_archive.dart`, `archive_season.js` |
| 4 · P1 | 빈 숫자·소수 승리가 저장에 실패 | 빈 숫자는 0으로 정규화, 승리는 double로 전달. 음수·비정상 숫자·경기 수 초과를 저장 전 검증하고 해당 필드에 오류 표시 | `player_model.dart`, `team_input_section.dart`, 기록 계약·Repository |
| 5 · P2 | 노쇼 이후 팀 수치가 다시 반영 | 팀 리스너가 노쇼를 제외. 노쇼 입력은 읽기 전용이며 저장 DTO에서도 수치를 0으로 정규화. API는 잘못된 노쇼 수치를 거부 | `record_add_screen.dart`, `team_input_section.dart`, `player_model.dart` |
| 6 · P2 | 과거 시즌 정렬에 현재 연도 규칙 사용 | 조회 시즌 기준으로 2025년까지 총점, 2026년부터 출석으로 정렬 | `main_presenter.dart` |
| 7 · P2 | 직접 URL 진입에서 extra 강제 변환 오류 | 상세 경로에 선수 ID, 쿼리에 시즌·이름 포함. 기록 추가는 Provider로 선수 목록 조회. 불완전한 예전 상세 URL은 홈 이동 | `app_router.dart`, `app_pages.dart`, `player_table_row.dart` |
| 8 · P2 | 날짜 조회 실패·응답 역전으로 기존 기록 교체 허용 | 조회 중·실패·결과를 구분하고 실패 시 저장 차단·재시도 제공. 요청 번호로 오래된 응답 무시. 저장 전 재확인 및 트랜잭션 내부 기존 실기록 거부 | `record_add_screen.dart`, `record_add_presenter.dart`, `firestore_api.dart` |
| 9 · P2 | 비동기 처리 후 닫힌 화면의 상태 갱신·예외 방치 | mounted 확인, 예외 표시·재시도, 저장·삭제·복귀·관리 중 중복 실행 차단. 캡처 이미지 자원도 해제 | 관련 화면, `inactive_players_dialog.dart`, `main_app_bar.dart` |
| 10 · P3 | 선수 입력 컨트롤러 누수·저장 계층의 컨트롤러 사용 | 선수·팀 제거와 화면 종료에서 해제. 저장은 컨트롤러 없는 불변 `PlayerRecordInput` DTO 사용. 이름 입력 대화상자는 실제 위젯 수명에 맞춰 해제 | `player_model.dart`, `record_add_screen.dart`, `main_app_bar.dart`, 기록 계약·Repository |
| 11 · P3 | 배포 전 분석·테스트 부재와 SDK 불일치 | FVM·CI를 Flutter 3.35.2로 고정. 배포 전에 분석·전체 Flutter/Node 테스트 수행. 시즌 마감 워크플로도 백업 테스트 후 실행 | `.fvmrc`, `pubspec.*`, `.github/workflows/*` |

파일명만 표시한 항목의 Presenter는 `lib/presenters/`, 화면·위젯은 `lib/views/`, API는 `lib/core/api/`에 있다.

## 백업 및 SDK 운영 메모

백업은 Dart와 Node가 동일한 상태 규약을 사용한다. 상태 문서는 `appState/currentSeason`, 시즌 메타데이터는 `seasons/{year}`, 선수별 완료 표시는 `seasons/{year}/archiveProgress/{playerId}`에 저장한다. 작업 중에는 수정된 클라이언트의 선수·기록 변경을 차단한다.

이미 존재하는 예전 백업은 완료 여부를 추정해 덮어쓰지 않는다. 기존 목록 문서만 복구하는 `--repair-season-index` 명령과 중단 후 동일 연도 재실행 방법을 `README.md`에 기록했다. 해당 운영 명령은 실행하지 않았다.

최신 설치 SDK에서 기존 Riverpod 2 생성기가 `Missing implementation of visitDotShorthandPropertyAccess`로 실패하여, 호환되는 Flutter 3.35.2로 통일한 뒤 코드 생성·분석·테스트·빌드를 수행했다. PATH에 있는 다른 Flutter 대신 `fvm flutter`를 사용해야 한다.

## 검증 결과

작업 디렉터리: `C:/flutter_project/basketball_records_web`.
검증 SDK: `C:/Users/soogil/fvm/versions/3.35.2`.

| 검사 | 결과 | 종료 코드 | 원본 로그 |
| --- | --- | --- | --- |
| 수정 전 아이콘 회귀 | 10개 통과, 12개 실패로 기존 오류 재현 | 1 | `%TEMP%/basketball-review-regressions-before.log` |
| build_runner | 코드 생성 성공 | 0 | `%TEMP%/basketball-fixes-codegen-compatible.log` |
| 전체 Flutter 테스트 | 73개 통과 | 0 | `%TEMP%/basketball-fixes-flutter-tests.log` |
| Flutter 분석 | No issues found | 0 | `%TEMP%/basketball-fixes-analyze-final.log` |
| Node 백업 테스트 | 6개 통과 | 0 | `%TEMP%/basketball-fixes-node-tests.log` |
| 릴리스 웹 빌드 | 성공, 컴파일 57.6초. 아이콘 폰트 누락 안내도 해결 | 0 | `%TEMP%/basketball-fixes-web-build-final.log` |
| Node 문법 검사 | 통과 | 0 | 도구 실행 결과 |
| 워크플로 YAML | 3개 파일 파싱 성공 | 0 | 도구 실행 결과 |
| git diff --check | 공백 오류 없음 | 0 | 도구 실행 결과 |

첫 아이콘 수정 때 추가한 회귀 11개에 이어 Dart 회귀 26개와 Node 회귀 6개를 추가했다. 화면 회귀 12개는 노쇼·컨트롤러 해제·조회 실패/응답 역전·저장 실패·조회/저장/삭제/복귀 중 화면 종료·과거 시즌·대화상자·직접 URL을 확인한다. 위젯 테스트는 기본 테스트 글꼴 배율과 splash를 고정했다. 임시 미수정 오류 재현 검사는 제거하고 정식 회귀 테스트로 대체했다.

## 남은 검증 범위

- FakeFirestore는 실제 서버의 트랜잭션 경합·롤백·재시도를 모사하지 않는다. Node 테스트는 자체 저장소에서 실패 트랜잭션 롤백과 재개를 확인한다. 실제 서버 통합 검증은 수행하지 않았다.
- 실제 브라우저 조작·모바일 빌드·운영 DB 변경·배포는 수행하지 않았다. 새 상태 문서 읽기를 포함한 운영 Firestore 규칙과 이전 버전 클라이언트의 동시 쓰기는 확인하지 않았다. 저장소에 Firebase 인증 연동·보안 규칙 파일이 없어 운영 권한 정책은 변경하지 않았다.
- 과거 버전에서 이미 일부만 초기화한 백업이나 잘못 저장한 기존 합계는 별도 데이터 대조·복구가 필요하다. 후속 기록 변경은 대상 선수의 달성 플래그를 재계산하지만 운영 데이터 전체를 일괄 복구하지 않았다.
- 날짜 삭제는 트랜잭션 전 발견한 기록 문서를 대상으로 하므로 이후 새로 생성된 선수 문서는 같은 작업에 포함되지 않는다.
- 공급자 토큰 사용량·비용과 정확한 전체 작업 시간은 제공되지 않아 효율 절감 수치를 산출하지 않았다.
