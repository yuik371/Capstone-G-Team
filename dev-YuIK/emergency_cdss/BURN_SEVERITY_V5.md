# Burn severity module v5

## PDF 기준 반영 (v4 → v5)

| 구분 | v4 상태 | v5 변경 |
|---|---|---|
| 데이터 규모 | 가이드 문서 기준 규모를 모듈에서 관리하지 않음 | AI-Hub 기준 총 23,341건(이미지 22,010장, DICOM 1,331건)을 문서화 |
| 진단 라벨 | 구현 파일이 저장소에 없고, 데이터셋 로더 기본값은 3개 도수 클래스 | AI-Hub `stage`/`stage_id` 0–4 보존: 0=1도, 1=2도 superficial, 2=2도 deep, 3=3도, 4=4도 |
| 안전한 추론 | 기존 서비스 없음 | `weights_only=True`, 명시적 로드 실패, 클래스 메타데이터 폴백 경고, JPG/PNG·MIME·비어 있지 않은 파일·최소 300×300 검증 |
| 스키마 | 기존 AI-Hub 어댑터 없음 | `info`, `patient`, `images`, `annotations` 구조와 `device`, `underlying_disease`, `burn_area_local`, `healRange`, stage 일치 검사 추가 |
| 불확실한 코드표 | 추출 손상 구간이 구분되지 않음 | `location` 코드는 추측 없이 `TODO_VERIFY_WITH_OFFICIAL_SCHEMA`로 표시 |
| 학습·평가 | 기존 학습 스크립트는 상처 분류용 EfficientNet-B0 | EfficientNetV2-Small, 가능한 환자/그룹 기준 GroupKFold, AMP, 메타데이터 체크포인트, 민감도·특이도·정밀도·Macro-F1·OVR AUROC·ECE 기록 |
| 라벨과 지표 기준 | 손상/안저/유방암 지침 적용 범위가 불명확 | 안저·유방암은 비식별화, 그룹 분할, K-fold, 지표, 검수 이력의 확장 기준으로만 사용; 화상 라벨을 대체하지 않음 |
| API·DB | 요청된 v4 라우터가 저장소에 없음 | `/ai/burn/predict` 구현, `patients.severity` 정수 및 `emergency_request.severity` 문자열, R2 `image_key` 연계 및 KTAS 고지 유지 |

저장소에는 요청된 v4 `burn_severity_service.py` 및 `main_burn_router.py`가 없어 신규 v5 모듈로 구현했습니다. 기존 서비스의 실제 응답 JSON이 별도로 있다면 배포 전에 해당 JSON 계약과 대조해야 합니다.

## 실행

`dev-YuIK` 디렉터리를 Python 경로에 포함하고 `emergency_cdss/requirements.txt`를 설치합니다. AI-Hub 5단계 manifest는 `path,stage`를 포함하며, 환자/케이스 식별자를 안전한 로컬 환경에서 쓸 수 있을 때 `patient_id` 또는 `group_id` 열을 추가합니다. 외부 데이터가 1도/2도(통합)/3도만 제공한다면 아래 3-class 실험 경로를 사용합니다. 두 과제의 체크포인트와 라벨 의미는 서로 바꿔 쓸 수 없습니다.

```bash
python -m emergency_cdss.scripts.train \
  --manifest /approved/local/path/burn_manifest.csv \
  --output-dir /approved/local/path/burn_v5 \
  --folds 5 --epochs 10
```

환자/그룹 열이 manifest 전체에서 제공되면 GroupKFold를 적용하고, 없으면 StratifiedKFold로 분할합니다. 데이터가 적어 각 클래스에 fold 수만큼 표본이 없으면 교차검증은 실행되지 않으므로 표본 수를 확인합니다. 모델 파일은 `BURN_SEVERITY_WEIGHTS` 환경변수로 설정합니다. 백엔드는 AI 모듈을 이 저장소의 `dev-YuIK` 경로에서 읽으며, MongoDB 환경 설정은 기존 backend 구성을 사용합니다.

### 외부 표의 자동 manifest 생성 (1도/2도/3도 3-class)

이미지 한 장씩 manifest에 직접 입력하지 않습니다. Excel 라벨 표를 CSV UTF-8로 저장한 뒤 `filename`, `first degree`, `second degree`, `third degree`, `unlabeled` 열과 `train`, `val` 또는 `valid`, `test` 이미지 폴더가 든 데이터 루트를 지정하면 split을 보존해 자동으로 대조합니다. 아래 예시는 PowerShell에서 `dev-yuik` 디렉터리에 있을 때 실행합니다.

```powershell
python -m emergency_cdss.scripts.prepare_external_burn_manifest `
  --annotations ".\data\burn_labels.csv" `
  --data-root ".\data" `
  --output ".\data\burn_manifest.csv"

python -m emergency_cdss.scripts.train `
  --task external_3class `
  --manifest ".\data\burn_manifest.csv" `
  --output-dir ".\output\burn_external_3class" `
  --epochs 10
```

`unlabeled=1` 행은 제외하고, 라벨이 하나만 선택된 행만 사용합니다. 이미지가 누락되거나 파일명이 `#NAME?`처럼 깨진 라벨 행, 다중 라벨 행은 명시적 오류로 알려 주므로 원본 표에서 수정해야 합니다. 학습 시에는 기존 분할을 유지해 `train`만 가중치 학습에, `val`만 epoch별 체크포인트 선택에, `test`는 마지막 1회 평가에 사용합니다. 결과는 `evaluation_metrics.json`에 저장됩니다. 현재 표에는 환자/케이스 ID와 2도의 표재성/심재성 구분이 없으므로 이 작업은 **1도·2도(통합)·3도 외부 3-class 실험**입니다. AI-Hub 표준 stage 0–4 학습이나 예측 API에 사용할 수 없습니다.

입력 표의 클래스 열은 숫자 `0`/`1`로 저장하고, unlabeled 행은 세 화상 클래스가 모두 `0`인지 확인합니다. 이미 분리된 데이터에 동일 환자 이미지가 여러 split으로 나뉘지 않았는지 원본 분할의 생성 기준을 확인하세요. 환자 단위 식별 정보가 없다면 그룹 간 누출을 코드에서 검증할 수 없습니다.

## 품질·검수·거버넌스 체크리스트

- [ ] 접근이 승인된 보안 환경에서만 화상 원본·가명정보를 취급하고, AI-Hub 이미지/DICOM/JSON을 이 저장소나 외부 공개 데이터 저장소에 반출하지 않는다. 가명정보도 결합 시 재식별 가능성이 있는 민감정보로 취급한다.
- [ ] 외부 단기 검증은 Human Skin Burns, Skin Burn Dataset, Medetec Wound Database, wound_dataset의 라이선스·비상업적 연구/교육 조건을 각 데이터 배포처에서 확인하고 그 범위 내에서만 수행한다.
- [ ] 원본의 최소 해상도는 가이드 문서 기준 1280×720이며, 전처리/검수 시 300×300 px 미만을 폐기한다. 추론 입력 게이트는 최소 300×300을 적용한다.
- [ ] 환부 점유율 30–70%를 권장하고, 화면 흔들림·초점 불량·너무 작은 환부·파편화된 병변은 제외한다.
- [ ] 상피화 부위 누락 또는 시계열 세그멘테이션 불일치는 제외 기준으로 기록한다.
- [ ] 문신 등 개인식별 노출 여부를 확인하고, 비식별화가 불충분하거나 결합 재식별 우려가 있으면 폐기/격리한다.
- [ ] 확장 비식별화 기준은 가명처리(Pseudonymisation), 총계처리/대체(Aggregation/Replacement), 데이터 값 삭제(Data Reduction), 범주화(Data Suppression), 데이터 마스킹(Data Masking)의 5대 기법으로 기록한다. 이는 안저·유방암 지침의 거버넌스 기준이며 화상 라벨 체계가 아니다.
- [ ] 창상 전문가 등 독립 검수자 3인의 승인을 모두 기록한다. 1인이라도 미승인하면 학습 데이터에서 제외한다.
- [ ] 전처리 버전, 라벨 변경자/일시, 검수자별 판단, 제외 사유, 분할 seed와 환자 그룹을 접근통제된 검수 이력으로 남긴다.
- [ ] 임상 배포 전 외부 검증, 환자 단위 분할, K-fold, 민감도·특이도·정밀도·AUROC, calibration/ECE를 검토하고 임상의가 결과를 확인한다.

## Phase 2 로드맵 (현재 학습 구현 범위 아님)

- [ ] 바운딩박스 검출을 별도 데이터/모델 파이프라인으로 구현하고 목표를 mAP ≥ 80%로 평가한다.
- [ ] 세그멘테이션을 구현하고 Mean IoU ≥ 85%를 목표로 평가한다.
- [ ] 시계열 치유 예측을 위한 ConvLSTM 및 일관된 환자/케이스 단위 시간 분할을 별도 검증한다.
- [ ] IRB/DRB와 기관 데이터 거버넌스 승인을 받은 뒤에만 승인된 안심존에서 재학습한다. 승인 없는 AI-Hub 데이터 반출, 외부 공개 저장, 공개 데이터와의 환자 단위 결합은 금지한다.
