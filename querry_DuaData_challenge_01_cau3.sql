-- Đánh giá chất lượng người dùng theo nguồn thu hút --
WITH user_cohort AS (
    SELECT
        user_id,
        registered_at::DATE AS registered_date,
        acquisition_source
    FROM users
    WHERE registered_at >= '2026-11-01'
      AND registered_at < '2026-11-24'
),

user_activity AS (
    SELECT
        u.user_id,
        u.acquisition_source,

        COUNT(d.activity_date) FILTER (
            WHERE d.activity_date < u.registered_date + 7
        ) AS active_days,

        SUM(d.learning_minutes) FILTER (
            WHERE d.activity_date < u.registered_date + 7
        ) AS total_minutes,

        MAX(
            CASE
                WHEN d.activity_date = u.registered_date + 7
                THEN 1 ELSE 0
            END
        ) AS d7

    FROM user_cohort u
    LEFT JOIN daily_attendance d
        ON u.user_id = d.user_id
        AND d.activity_date BETWEEN u.registered_date
                                AND u.registered_date + 7

    GROUP BY 1, 2
)

SELECT
    acquisition_source,

    COUNT(*) AS registered_users,

    COUNT(*) FILTER (
        WHERE active_days >= 1
    ) AS activated_users,

    ROUND(
        COUNT(*) FILTER (WHERE active_days >= 1)
        * 100.0 / COUNT(*), 2
    ) AS activation_rate,

    ROUND(
        COUNT(*) FILTER (WHERE active_days >= 2)
        * 100.0
        / NULLIF(
            COUNT(*) FILTER (WHERE active_days >= 1), 0
        ), 2
    ) AS repeat_rate,

    ROUND(
        AVG(d7) * 100, 2
    ) AS d7_retention,

    ROUND(
        AVG(total_minutes), 2
    ) AS avg_learning_minutes

FROM user_activity
GROUP BY acquisition_source
ORDER BY activation_rate DESC;

-- Xác định cơ sở tăng trưởng lịch sử --
WITH registration AS (
    SELECT
        DATE_TRUNC('month', registered_at)::DATE AS month,
        COUNT(*) AS new_users
    FROM users
    WHERE registered_at < '2026-12-01'
    GROUP BY 1
),

attendance AS (
    SELECT
        DATE_TRUNC('month', activity_date)::DATE AS month,
        COUNT(DISTINCT user_id) AS study_users
    FROM daily_attendance
    WHERE activity_date < '2026-12-01'
    GROUP BY 1
),

monthly_data AS (
    SELECT
        r.month,
        r.new_users,
        a.study_users
    FROM registration r
    JOIN attendance a
        ON r.month = a.month
),

growth AS (
    SELECT
        m.month,

        (m.new_users - p.new_users) * 100.0
            / NULLIF(p.new_users, 0)
            AS new_users_mom,

        (m.study_users - p.study_users) * 100.0
            / NULLIF(p.study_users, 0)
            AS study_users_mom

    FROM monthly_data m
    LEFT JOIN monthly_data p
        ON p.month = (m.month - INTERVAL '1 month')::DATE
)

SELECT
    COUNT(new_users_mom) AS valid_months,

    ROUND(AVG(new_users_mom), 2)
        AS avg_new_users_growth,

    ROUND(AVG(study_users_mom), 2)
        AS avg_study_users_growth,

    ROUND(
        (PERCENTILE_CONT(0.5) WITHIN GROUP (
            ORDER BY new_users_mom
        ))::NUMERIC, 2
    ) AS median_new_users_growth,

    ROUND(
        (PERCENTILE_CONT(0.5) WITHIN GROUP (
            ORDER BY study_users_mom
        ))::NUMERIC, 2
    ) AS median_study_users_growth

FROM growth
WHERE month >= '2026-09-01'
  AND month < '2026-12-01';