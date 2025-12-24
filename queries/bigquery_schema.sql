-- =============================================================================
-- MG Games BigQuery Analytics Schema
-- Firebase Analytics 데이터 분석을 위한 뷰 및 테이블 정의
-- =============================================================================

-- 프로젝트: mg-games-dev (개발) / mg-games-prod (프로덕션)
-- 데이터셋: analytics_XXXXXX (Firebase 자동 생성)

-- =============================================================================
-- 1. 일별 활성 사용자 (DAU) 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_daily_active_users` AS
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS date,
  COUNT(DISTINCT user_pseudo_id) AS dau,
  COUNT(DISTINCT CASE WHEN event_name = 'session_start' THEN user_pseudo_id END) AS sessions,
  COUNTIF(event_name = 'purchase') AS purchases,
  SUM(CASE WHEN event_name = 'purchase'
      THEN (SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'value')
      ELSE 0 END) AS revenue_usd
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE _TABLE_SUFFIX BETWEEN
  FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY))
  AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY date
ORDER BY date DESC;

-- =============================================================================
-- 2. 리텐션 코호트 분석 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_retention_cohort` AS
WITH first_open AS (
  SELECT
    user_pseudo_id,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS cohort_date
  FROM `{project_id}.analytics_{app_id}.events_*`
  WHERE event_name = 'first_open'
  GROUP BY user_pseudo_id
),
user_activity AS (
  SELECT
    e.user_pseudo_id,
    PARSE_DATE('%Y%m%d', e.event_date) AS activity_date,
    fo.cohort_date,
    DATE_DIFF(PARSE_DATE('%Y%m%d', e.event_date), fo.cohort_date, DAY) AS days_since_install
  FROM `{project_id}.analytics_{app_id}.events_*` e
  JOIN first_open fo ON e.user_pseudo_id = fo.user_pseudo_id
  WHERE e.event_name = 'session_start'
)
SELECT
  cohort_date,
  days_since_install,
  COUNT(DISTINCT user_pseudo_id) AS users,
  -- D0 코호트 크기 대비 리텐션율
  ROUND(COUNT(DISTINCT user_pseudo_id) * 100.0 /
    FIRST_VALUE(COUNT(DISTINCT user_pseudo_id)) OVER (
      PARTITION BY cohort_date ORDER BY days_since_install
    ), 2) AS retention_rate
FROM user_activity
WHERE days_since_install BETWEEN 0 AND 30
GROUP BY cohort_date, days_since_install
ORDER BY cohort_date DESC, days_since_install;

-- =============================================================================
-- 3. 광고 수익 분석 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_ad_revenue` AS
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS date,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'ad_type') AS ad_type,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'placement') AS placement,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'ad_network') AS ad_network,
  COUNT(*) AS impressions,
  SUM((SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'revenue')) AS total_revenue,
  AVG((SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'revenue')) AS avg_ecpm
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE event_name = 'ad_impression'
  AND _TABLE_SUFFIX BETWEEN
    FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY))
    AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY date, ad_type, placement, ad_network
ORDER BY date DESC, total_revenue DESC;

-- =============================================================================
-- 4. IAP 수익 분석 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_iap_revenue` AS
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS date,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'product_id') AS product_id,
  COUNT(*) AS purchase_count,
  COUNT(DISTINCT user_pseudo_id) AS unique_buyers,
  SUM((SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'value')) AS total_revenue,
  AVG((SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'value')) AS avg_transaction_value
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE event_name = 'purchase'
  AND _TABLE_SUFFIX BETWEEN
    FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY))
    AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY date, product_id
ORDER BY date DESC, total_revenue DESC;

-- =============================================================================
-- 5. 레벨 진행 퍼널 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_level_funnel` AS
WITH level_starts AS (
  SELECT
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'level') AS level,
    MIN(TIMESTAMP_MICROS(event_timestamp)) AS first_attempt
  FROM `{project_id}.analytics_{app_id}.events_*`
  WHERE event_name = 'level_start'
  GROUP BY user_pseudo_id, level
),
level_completes AS (
  SELECT
    user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'level') AS level,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'result') AS result,
    MIN(TIMESTAMP_MICROS(event_timestamp)) AS first_complete
  FROM `{project_id}.analytics_{app_id}.events_*`
  WHERE event_name = 'level_complete'
  GROUP BY user_pseudo_id, level, result
)
SELECT
  ls.level,
  COUNT(DISTINCT ls.user_pseudo_id) AS users_started,
  COUNT(DISTINCT CASE WHEN lc.result = 'win' THEN ls.user_pseudo_id END) AS users_completed,
  ROUND(COUNT(DISTINCT CASE WHEN lc.result = 'win' THEN ls.user_pseudo_id END) * 100.0 /
    NULLIF(COUNT(DISTINCT ls.user_pseudo_id), 0), 2) AS completion_rate
FROM level_starts ls
LEFT JOIN level_completes lc ON ls.user_pseudo_id = lc.user_pseudo_id AND ls.level = lc.level
GROUP BY ls.level
ORDER BY ls.level;

-- =============================================================================
-- 6. 사용자 LTV 계산 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_user_ltv` AS
WITH user_revenue AS (
  SELECT
    user_pseudo_id,
    -- IAP 수익
    SUM(CASE WHEN event_name = 'purchase'
        THEN (SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'value')
        ELSE 0 END) AS iap_revenue,
    -- 광고 수익
    SUM(CASE WHEN event_name = 'ad_impression'
        THEN (SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'revenue')
        ELSE 0 END) AS ad_revenue
  FROM `{project_id}.analytics_{app_id}.events_*`
  GROUP BY user_pseudo_id
),
user_first_open AS (
  SELECT
    user_pseudo_id,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_open_date
  FROM `{project_id}.analytics_{app_id}.events_*`
  WHERE event_name = 'first_open'
  GROUP BY user_pseudo_id
)
SELECT
  ufo.first_open_date AS cohort_date,
  COUNT(DISTINCT ur.user_pseudo_id) AS total_users,
  SUM(ur.iap_revenue) AS total_iap_revenue,
  SUM(ur.ad_revenue) AS total_ad_revenue,
  SUM(ur.iap_revenue + ur.ad_revenue) AS total_revenue,
  ROUND(SUM(ur.iap_revenue + ur.ad_revenue) / NULLIF(COUNT(DISTINCT ur.user_pseudo_id), 0), 2) AS arpu,
  ROUND(SUM(ur.iap_revenue) / NULLIF(COUNTIF(ur.iap_revenue > 0), 0), 2) AS arppu
FROM user_revenue ur
JOIN user_first_open ufo ON ur.user_pseudo_id = ufo.user_pseudo_id
GROUP BY cohort_date
ORDER BY cohort_date DESC;

-- =============================================================================
-- 7. 이벤트 요약 테이블 (일별 집계)
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_daily_events_summary` AS
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS date,
  event_name,
  COUNT(*) AS event_count,
  COUNT(DISTINCT user_pseudo_id) AS unique_users
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE _TABLE_SUFFIX BETWEEN
  FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY))
  AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY date, event_name
ORDER BY date DESC, event_count DESC;

-- =============================================================================
-- 8. 가챠 분석 뷰 (Level A 게임용)
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_gacha_analytics` AS
SELECT
  PARSE_DATE('%Y%m%d', event_date) AS date,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'banner_id') AS banner_id,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'pull_type') AS pull_type,
  COUNT(*) AS total_pulls,
  COUNT(DISTINCT user_pseudo_id) AS unique_pullers,
  SUM((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'pull_count')) AS total_items_pulled,
  SUM((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'currency_spent')) AS total_currency_spent,
  AVG((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'pity_counter')) AS avg_pity_counter
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE event_name = 'gacha_pull'
  AND _TABLE_SUFFIX BETWEEN
    FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY))
    AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY date, banner_id, pull_type
ORDER BY date DESC, total_pulls DESC;

-- =============================================================================
-- 9. 튜토리얼 퍼널 분석 뷰
-- =============================================================================
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_tutorial_funnel` AS
WITH tutorial_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    CASE
      WHEN event_name = 'tutorial_step'
      THEN (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'step')
      WHEN event_name = 'tutorial_begin' THEN 0
      WHEN event_name = 'tutorial_complete' THEN 999
      WHEN event_name = 'tutorial_skip' THEN -1
    END AS step,
    TIMESTAMP_MICROS(event_timestamp) AS event_time
  FROM `{project_id}.analytics_{app_id}.events_*`
  WHERE event_name IN ('tutorial_begin', 'tutorial_step', 'tutorial_complete', 'tutorial_skip')
    AND _TABLE_SUFFIX BETWEEN
      FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY))
      AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
)
SELECT
  step,
  COUNT(DISTINCT user_pseudo_id) AS users_reached,
  ROUND(COUNT(DISTINCT user_pseudo_id) * 100.0 /
    FIRST_VALUE(COUNT(DISTINCT user_pseudo_id)) OVER (ORDER BY step), 2) AS retention_from_start
FROM tutorial_events
WHERE step >= 0
GROUP BY step
ORDER BY step;

-- =============================================================================
-- 10. 크로스 게임 사용자 분석 (멀티 게임 공유 프로젝트용)
-- =============================================================================
-- 참고: 공유 Firebase 프로젝트에서만 사용 가능
CREATE OR REPLACE VIEW `{project_id}.analytics_{app_id}.v_cross_game_users` AS
SELECT
  user_pseudo_id,
  app_info.id AS app_id,
  MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_seen_date,
  MAX(PARSE_DATE('%Y%m%d', event_date)) AS last_seen_date,
  COUNT(DISTINCT event_date) AS active_days,
  SUM(CASE WHEN event_name = 'purchase'
      THEN (SELECT value.double_value FROM UNNEST(event_params) WHERE key = 'value')
      ELSE 0 END) AS total_revenue
FROM `{project_id}.analytics_{app_id}.events_*`
WHERE _TABLE_SUFFIX BETWEEN
  FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY))
  AND FORMAT_DATE('%Y%m%d', CURRENT_DATE())
GROUP BY user_pseudo_id, app_info.id
ORDER BY total_revenue DESC;

-- =============================================================================
-- 설치 가이드
-- =============================================================================
/*
1. {project_id}를 실제 Firebase 프로젝트 ID로 교체
   - 개발: mg-games-dev
   - 프로덕션: mg-games-prod 또는 mg-game-XXXX

2. {app_id}를 Firebase 앱 ID로 교체
   - Firebase 콘솔 > 프로젝트 설정 > 일반 > 앱 ID에서 확인
   - 예: 1234567890 (숫자만)

3. BigQuery 콘솔에서 쿼리 실행
   - https://console.cloud.google.com/bigquery

4. 스케줄 쿼리 설정 (선택)
   - BigQuery > 스케줄 쿼리 > 새 스케줄 쿼리
   - 매일 자정 실행 권장
*/
