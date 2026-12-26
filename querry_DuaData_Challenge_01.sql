-- Câu 1:
-- có bao nhiêu người dùng đăng ký mới vào tháng 11: 
Select count(*) as new_users
from users
where registered_at >= '2026-11-01' and registered_at < '2026-12-01';
-- 1995

-- có bao nhiêu người dùng tham gia học tập trong tháng 11
select count(distinct user_id) as study_users
from daily_attendance
where activity_date >= '2026-11-01' and activity_date < '2026-12-01';
-- 1923

-- các chỉ số này tăng hay giảm so với tháng 10?
with month_11 as(
	select (
		select count(*)
		from users
		where registered_at >= '2026-11-01' and registered_at < '2026-12-01') as new_users,
		(select count(distinct user_id)
		from daily_attendance
		where activity_date >= '2026-11-01' and activity_date < '2026-12-01') as study_users
),
month_10 as(
	select (
		select count(*)
		from users
		where registered_at >= '2026-10-01' and registered_at < '2026-11-01') as new_users,
		(select count(distinct user_id) 
		from daily_attendance
		where activity_date >= '2026-10-01' and activity_date < '2026-11-01') as study_users
)

SELECT
    -- Người dùng đăng ký mới
    n.new_users AS new_users_oct,
    m.new_users AS new_users_nov,
    m.new_users - n.new_users AS new_users_diff,
    ROUND(
        (m.new_users - n.new_users) * 100.0
        / NULLIF(n.new_users, 0), 2
    ) AS new_users_growth_pct,

    -- Người dùng tham gia học tập
    n.study_users AS study_users_oct,
    m.study_users AS study_users_nov,
    m.study_users - n.study_users AS study_users_diff,
    ROUND(
        (m.study_users - n.study_users) * 100.0
        / NULLIF(n.study_users, 0), 2
    ) AS study_users_growth_pct
FROM month_10 as n
CROSS JOIN month_11 as m;

-- So với tháng 10, người dùng mới của tháng 11 tăng 44.15%
-- So với tháng 10, số người học của tháng 11 tăng 86.88%

-- Xu hướng tăng trưởng của những tháng trước
WITH registration AS (
    SELECT
        DATE_TRUNC('month', registered_at)::DATE AS month,
        COUNT(*) AS new_users
    FROM users
    WHERE registered_at < '2026-12-01'
    GROUP BY 1
	order by month
),

attendance AS (
    SELECT
        DATE_TRUNC('month', activity_date)::DATE AS month,
        COUNT(DISTINCT user_id) AS study_users
    FROM daily_attendance
    WHERE activity_date < '2026-12-01'
    GROUP BY 1
	order by month
),

monthly_data AS (
    SELECT
        COALESCE(r.month, a.month) AS month,
        COALESCE(r.new_users, 0) AS new_users,
        COALESCE(a.study_users, 0) AS study_users
    FROM registration r
    FULL JOIN attendance a ON r.month = a.month
),

base_month AS (
    SELECT
        month,
        new_users,
        study_users,
        FIRST_VALUE(new_users) OVER (ORDER BY month) AS base_new_users,
        FIRST_VALUE(study_users) OVER (ORDER BY month) AS base_study_users
    FROM monthly_data
)

SELECT
    TO_CHAR(month, 'YYYY-MM') AS month,
    new_users,
    study_users,

    ROUND(
        new_users * 100.0 / NULLIF(base_new_users, 0), 2
    ) AS new_users_pct,

    ROUND(
        study_users * 100.0 / NULLIF(base_study_users, 0), 2
    ) AS study_users_pct

FROM base_month
ORDER BY month;

-- Xu hướng người dùng mới tăng trưởng bền vững từ tháng 9 đến tháng 11 
--từ tháng 9 đến tháng 11 số ngườ dùng mới tăng là 292.72%

-- Phân tích theo tuần (Weekly)
WITH registration AS (
    SELECT
        DATE_TRUNC('week', registered_at)::DATE AS week_start,
        COUNT(*) AS new_users
    FROM users
    GROUP BY 1
	order by week_start
),

attendance AS (
    SELECT
        DATE_TRUNC('week', activity_date)::DATE AS week_start,
        COUNT(DISTINCT user_id) AS study_users
    FROM daily_attendance
    GROUP BY 1
	order by week_start
),

weekly_data AS (
    SELECT
        COALESCE(r.week_start, a.week_start) AS week_start,
        COALESCE(r.new_users, 0) AS new_users,
        COALESCE(a.study_users, 0) AS study_users
    FROM registration r
    FULL JOIN attendance a
        ON r.week_start = a.week_start
),

weekly_growth AS (
    SELECT
        *,
        LAG(new_users) OVER (
            ORDER BY week_start
        ) AS prev_new_users,

        LAG(study_users) OVER (
            ORDER BY week_start
        ) AS prev_study_users,

        FIRST_VALUE(new_users) OVER (
            ORDER BY week_start
        ) AS base_new_users,

        FIRST_VALUE(study_users) OVER (
            ORDER BY week_start
        ) AS base_study_users

    FROM weekly_data
)

SELECT
    week_start,
    week_start + 6 AS week_end,
    new_users,
    study_users,

    -- Tăng trưởng so với tuần trước (WoW)
    ROUND(
        (new_users - prev_new_users) * 100.0
        / NULLIF(prev_new_users, 0), 2
    ) AS new_users_wow_pct,

    ROUND(
        (study_users - prev_study_users) * 100.0
        / NULLIF(prev_study_users, 0), 2
    ) AS study_users_wow_pct,

    -- Tăng trưởng lấy tuần đầu tiên làm mốc 100%
    ROUND(
        new_users * 100.0
        / NULLIF(base_new_users, 0), 2
    ) AS new_users_index,

    ROUND(
        study_users * 100.0
        / NULLIF(base_study_users, 0), 2
    ) AS study_users_index

FROM weekly_growth
ORDER BY week_start;

-- Phân tích trên khung tuần, số lượng người dùng mới tăng trưởng diễn ra không ổn định bền
-- Số lượng người học có tăng so với tuần đầu tiên, nhưng không đều đặn qua các tuần và có sự sụt giảm

-- Daily analysic
WITH registration AS (
    SELECT
        registered_at::DATE AS day,
        COUNT(*) AS new_users
    FROM users
    GROUP BY 1
	order by day
),

attendance AS (
    SELECT
        activity_date AS day,
        COUNT(DISTINCT user_id) AS study_users
    FROM daily_attendance
    GROUP BY 1
	order by day
),

daily_data AS (
    SELECT
        d.day::DATE AS day,
        COALESCE(r.new_users, 0) AS new_users,
        COALESCE(a.study_users, 0) AS study_users
    FROM GENERATE_SERIES(
        LEAST(
            (SELECT MIN(day) FROM registration),
            (SELECT MIN(day) FROM attendance)
        ),
        GREATEST(
            (SELECT MAX(day) FROM registration),
            (SELECT MAX(day) FROM attendance)
        ),
        INTERVAL '1 day'
    ) AS d(day)
    LEFT JOIN registration r ON d.day = r.day
    LEFT JOIN attendance a ON d.day = a.day
),

daily_growth AS (
    SELECT
        *,

        -- Giá trị ngày hôm trước
        LAG(new_users) OVER (ORDER BY day) AS prev_new_users,
        LAG(study_users) OVER (ORDER BY day) AS prev_study_users,

        -- Trung bình trượt 7 ngày
        AVG(new_users) OVER w7 AS new_users_ma7,
        AVG(study_users) OVER w7 AS study_users_ma7,

        -- Trung bình 28 ngày trước
        AVG(new_users) OVER w28 AS avg_new_users,
        AVG(study_users) OVER w28 AS avg_study_users,

        -- Độ lệch chuẩn 28 ngày trước
        STDDEV_SAMP(new_users) OVER w28 AS std_new_users,
        STDDEV_SAMP(study_users) OVER w28 AS std_study_users,

        -- Số ngày lịch sử
        COUNT(*) OVER w28 AS history_days

    FROM daily_data

    WINDOW
        w7 AS (
            ORDER BY day
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        w28 AS (
            ORDER BY day
            ROWS BETWEEN 28 PRECEDING AND 1 PRECEDING
        )
),

anomaly AS ( -- Bổ sung CTE tính Z-score
    SELECT
        *,
        (new_users - avg_new_users)
            / NULLIF(std_new_users, 0) AS z_new_users,

        (study_users - avg_study_users)
            / NULLIF(std_study_users, 0) AS z_study_users

    FROM daily_growth
)

SELECT
    a.day,
    TO_CHAR(a.day, 'Dy') AS weekday,

    -- Người dùng đăng ký mới
    new_users,

    ROUND(
        (new_users - prev_new_users) * 100.0
        / NULLIF(prev_new_users, 0), 2
    ) AS new_users_dod_pct,

    ROUND(new_users_ma7, 2) AS new_users_ma7,
    ROUND(z_new_users, 2) AS z_new_users,

    CASE
        WHEN history_days < 28 THEN 'Chưa đủ dữ liệu'
        WHEN z_new_users >= 2 THEN 'Tăng bất thường'
        WHEN z_new_users <= -2 THEN 'Giảm bất thường'
        WHEN z_new_users IS NULL THEN 'Không xác định'
        ELSE 'Bình thường'
    END AS new_users_status,

    -- Người dùng tham gia học tập
    study_users,

    ROUND(
        (study_users - prev_study_users) * 100.0
        / NULLIF(prev_study_users, 0), 2
    ) AS study_users_dod_pct,

    ROUND(study_users_ma7, 2) AS study_users_ma7,
    ROUND(z_study_users, 2) AS z_study_users,

    CASE
        WHEN history_days < 28 THEN 'Chưa đủ dữ liệu'
        WHEN z_study_users >= 2 THEN 'Tăng bất thường'
        WHEN z_study_users <= -2 THEN 'Giảm bất thường'
        WHEN z_study_users IS NULL THEN 'Không xác định'
        ELSE 'Bình thường'
    END AS study_users_status,

    -- Đối chiếu sự kiện
    e.event_area,
    e.description

FROM anomaly a
LEFT JOIN event_log e
    ON a.day = e.event_date
ORDER BY a.day;

-- XEM NHỮNG NGÀY PHÁT HIỆN BẤT THƯỜNG
WITH registration AS (
    SELECT
        registered_at::DATE AS day,
        COUNT(*) AS new_users
    FROM users
    GROUP BY 1
	order by day
),

attendance AS (
    SELECT
        activity_date AS day,
        COUNT(DISTINCT user_id) AS study_users
    FROM daily_attendance
    GROUP BY 1
	order by day
),

daily_data AS (
    SELECT
        d.day::DATE AS day,
        COALESCE(r.new_users, 0) AS new_users,
        COALESCE(a.study_users, 0) AS study_users
    FROM GENERATE_SERIES(
        LEAST(
            (SELECT MIN(day) FROM registration),
            (SELECT MIN(day) FROM attendance)
        ),
        GREATEST(
            (SELECT MAX(day) FROM registration),
            (SELECT MAX(day) FROM attendance)
        ),
        INTERVAL '1 day'
    ) AS d(day)
    LEFT JOIN registration r ON d.day = r.day
    LEFT JOIN attendance a ON d.day = a.day
),

daily_growth AS (
    SELECT
        *,

        -- Giá trị ngày hôm trước
        LAG(new_users) OVER (ORDER BY day) AS prev_new_users,
        LAG(study_users) OVER (ORDER BY day) AS prev_study_users,

        -- Trung bình trượt 7 ngày
        AVG(new_users) OVER w7 AS new_users_ma7,
        AVG(study_users) OVER w7 AS study_users_ma7,

        -- Trung bình 28 ngày trước
        AVG(new_users) OVER w28 AS avg_new_users,
        AVG(study_users) OVER w28 AS avg_study_users,

        -- Độ lệch chuẩn 28 ngày trước
        STDDEV_SAMP(new_users) OVER w28 AS std_new_users,
        STDDEV_SAMP(study_users) OVER w28 AS std_study_users,

        -- Số ngày lịch sử
        COUNT(*) OVER w28 AS history_days

    FROM daily_data

    WINDOW
        w7 AS (
            ORDER BY day
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        w28 AS (
            ORDER BY day
            ROWS BETWEEN 28 PRECEDING AND 1 PRECEDING
        )
),

anomaly AS (
    SELECT
        *,
        (new_users - avg_new_users)
            / NULLIF(std_new_users, 0) AS z_new_users,

        (study_users - avg_study_users)
            / NULLIF(std_study_users, 0) AS z_study_users

    FROM daily_growth
)

SELECT
    a.day,
    TO_CHAR(a.day, 'Dy') AS weekday,

    -- Người dùng đăng ký mới
    new_users,

    ROUND(
        (new_users - prev_new_users) * 100.0
        / NULLIF(prev_new_users, 0), 2
    ) AS new_users_dod_pct,

    ROUND(new_users_ma7, 2) AS new_users_ma7,
    ROUND(z_new_users, 2) AS z_new_users,

    CASE
        WHEN history_days < 28 THEN 'Chưa đủ dữ liệu'
        WHEN z_new_users >= 2 THEN 'Tăng bất thường'
        WHEN z_new_users <= -2 THEN 'Giảm bất thường'
        WHEN z_new_users IS NULL THEN 'Không xác định'
        ELSE 'Bình thường'
    END AS new_users_status,

    -- Người dùng tham gia học tập
    study_users,

    ROUND(
        (study_users - prev_study_users) * 100.0
        / NULLIF(prev_study_users, 0), 2
    ) AS study_users_dod_pct,

    ROUND(study_users_ma7, 2) AS study_users_ma7,
    ROUND(z_study_users, 2) AS z_study_users,

    CASE
        WHEN history_days < 28 THEN 'Chưa đủ dữ liệu'
        WHEN z_study_users >= 2 THEN 'Tăng bất thường'
        WHEN z_study_users <= -2 THEN 'Giảm bất thường'
        WHEN z_study_users IS NULL THEN 'Không xác định'
        ELSE 'Bình thường'
    END AS study_users_status,

    -- Đối chiếu sự kiện
    e.event_area,
    e.description

FROM anomaly a
LEFT JOIN event_log e
    ON a.day = e.event_date
WHERE history_days = 28
  AND (ABS(z_new_users) >= 2
      OR ABS(z_study_users) >= 2)
ORDER BY a.day;