# 지표 정의서

## Core Metrics

### DAU (Daily Active Users)
- **정의**: 해당 일에 게임에 접속한 고유 유저 수
- **계산**: COUNT(DISTINCT user_id) WHERE event_date = target_date
- **용도**: 일간 활성도 측정

### MAU (Monthly Active Users)
- **정의**: 해당 월에 게임에 접속한 고유 유저 수
- **계산**: COUNT(DISTINCT user_id) WHERE event_date BETWEEN month_start AND month_end
- **용도**: 월간 활성도 측정

### Retention (리텐션)
- **정의**: 설치 후 N일 후 복귀한 유저 비율
- **D1**: 설치 다음날 복귀율
- **D7**: 설치 7일 후 복귀율
- **D30**: 설치 30일 후 복귀율
- **계산**: (N일 후 복귀 유저 수) / (설치 유저 수) × 100

### ARPDAU (Average Revenue Per DAU)
- **정의**: DAU당 평균 매출
- **계산**: (일간 총 매출) / DAU
- **용도**: 수익화 효율 측정

### LTV (Lifetime Value)
- **정의**: 유저당 평균 생애 매출
- **계산**: ARPDAU × (평균 플레이 일수)
- **용도**: UA 비용 대비 수익성 판단

---

## Funnel Metrics

### Tutorial Completion Rate
- **정의**: 튜토리얼 완료율
- **계산**: (tutorial_complete 이벤트 유저) / (tutorial_begin 이벤트 유저) × 100

### First Purchase Conversion
- **정의**: 첫 결제 전환율
- **계산**: (첫 결제 유저) / (설치 유저) × 100

### Stage Clear Rate
- **정의**: 스테이지 클리어율
- **계산**: (stage_complete win 이벤트) / (stage_start 이벤트) × 100

---

## Marketing Metrics

### CPI (Cost Per Install)
- **정의**: 설치당 비용
- **계산**: (광고 비용) / (설치 수)

### ROAS (Return On Ad Spend)
- **정의**: 광고 비용 대비 수익
- **계산**: (광고로 인한 매출) / (광고 비용) × 100
- **D7 ROAS**: 설치 7일 내 매출 기준
