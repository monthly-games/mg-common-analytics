# mg-common-analytics

GA4/BigQuery 이벤트 스키마, 공통 분석 쿼리, 공통 대시보드 정의

## 구조

```
mg-common-analytics/
  ├─ schemas/
  │   ├─ events.json              # 공통 GA4 이벤트 스키마
  │   ├─ bq_events_schema.json    # BigQuery 이벤트 테이블 스키마
  │   └─ user_daily_schema.json   # 유저 일별 집계 스키마
  ├─ queries/
  │   ├─ mart_fact_user_daily.sql # 일별 유저 팩트 테이블
  │   ├─ mart_fact_revenue.sql    # 매출 팩트 테이블
  │   ├─ retention.sql            # 리텐션 쿼리
  │   └─ funnel_tutorial.sql      # 튜토리얼 퍼널 쿼리
  ├─ dashboards/
  │   ├─ kpi_core.json            # DAU, Retention, ARPDAU, LTV
  │   └─ marketing_roas.json      # 마케팅 ROAS 대시보드
  ├─ docs/
  │   └─ metrics_definition.md    # 지표 정의서
  ├─ .github/workflows/ci.yml
  └─ README.md
```

## 주요 지표

### Core KPIs
- **DAU/MAU**: 일간/월간 활성 유저
- **Retention**: D1, D7, D30 리텐션
- **ARPDAU**: 일간 유저당 매출
- **LTV**: 유저 생애 가치

### Funnel Metrics
- 튜토리얼 완료율
- 첫 결제 전환율
- 스테이지 진행률

## 사용법

### 게임 레포에서 submodule로 추가

```bash
git submodule add git@github.com:monthly-games/mg-common-analytics.git common/analytics
```
