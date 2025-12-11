-- 리텐션 쿼리
-- D1, D7, D30 리텐션 계산

WITH install_cohort AS (
  SELECT
    user_pseudo_id,
    DATE(TIMESTAMP_MICROS(user_first_touch_timestamp)) AS install_date
  FROM `{project}.analytics_{property}.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '{start_date}' AND '{end_date}'
  GROUP BY 1, 2
),

daily_active AS (
  SELECT
    user_pseudo_id,
    DATE(TIMESTAMP_MICROS(event_timestamp)) AS active_date
  FROM `{project}.analytics_{property}.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '{start_date}' AND '{end_date}'
  GROUP BY 1, 2
)

SELECT
  ic.install_date,
  COUNT(DISTINCT ic.user_pseudo_id) AS installs,
  COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 1
    THEN ic.user_pseudo_id END) AS d1_users,
  COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 7
    THEN ic.user_pseudo_id END) AS d7_users,
  COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 30
    THEN ic.user_pseudo_id END) AS d30_users,
  SAFE_DIVIDE(
    COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 1
      THEN ic.user_pseudo_id END),
    COUNT(DISTINCT ic.user_pseudo_id)
  ) AS d1_retention,
  SAFE_DIVIDE(
    COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 7
      THEN ic.user_pseudo_id END),
    COUNT(DISTINCT ic.user_pseudo_id)
  ) AS d7_retention,
  SAFE_DIVIDE(
    COUNT(DISTINCT CASE WHEN DATE_DIFF(da.active_date, ic.install_date, DAY) = 30
      THEN ic.user_pseudo_id END),
    COUNT(DISTINCT ic.user_pseudo_id)
  ) AS d30_retention
FROM install_cohort ic
LEFT JOIN daily_active da ON ic.user_pseudo_id = da.user_pseudo_id
GROUP BY 1
ORDER BY 1
