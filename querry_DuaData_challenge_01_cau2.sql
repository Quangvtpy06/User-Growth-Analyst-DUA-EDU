-- CÂU 2 ---
-- Cần xem số người đăng ký mới trong tháng 11 có thật sự tham ga học hay không?
WITH new_users AS (
    SELECT
        user_id,
        registered_at::DATE AS registered_date
    FROM users
    WHERE registered_at >= '2026-11-01'
      AND registered_at < '2026-12-01'
),

learning_status AS (
    SELECT
        n.user_id,
        n.registered_date,
        MIN(d.activity_date) AS first_learning_date,
        COUNT(d.activity_date) AS active_days
    FROM new_users n
    LEFT JOIN daily_attendance d
        ON n.user_id = d.user_id
        AND d.activity_date >= n.registered_date
        AND d.activity_date < '2026-12-01'
    GROUP BY 1, 2
)

SELECT
    COUNT(*) AS total_new_users,

    COUNT(first_learning_date) AS activated_users,

    COUNT(*) - COUNT(first_learning_date)
        AS inactive_users,

    ROUND(
        COUNT(first_learning_date) * 100.0
        / NULLIF(COUNT(*), 0), 2
    ) AS activation_rate,

    ROUND(
        AVG(first_learning_date - registered_date), 2
    ) AS avg_days_to_first_learning

FROM learning_status;

-- Có 926/1995 người dùng không tham gia học dù đã đăng ký vào tháng 11
-- Tỷ lệ 53.58% người dùng thật sự học sau khi đã đăng ký
-- Trung bình ngày học đầu tiên cách 2 ngày sau khi đăng ký


--- Người dùng có thật sự quay lại học tiếp sau ngày học đầu tiên hay không?
-- Xem qua 3 vấn đề: mức độ tương tác, tần suất tham gia và khả năng quay lại
WITH user_activity AS (
    SELECT
        user_id,
        COUNT(DISTINCT activity_date) AS active_days,
        SUM(learning_minutes) AS total_minutes,
        SUM(lessons_completed) AS total_lessons,
        SUM(exercises_completed) AS total_exercises
    FROM daily_attendance
    WHERE activity_date >= '2026-11-01'
      AND activity_date < '2026-12-01'
    GROUP BY user_id
),

user_segment AS (
    SELECT
        *,
        CASE
            WHEN active_days <= 7 THEN '02. 1-7 ngày'
            WHEN active_days <= 14 THEN '04. 8-14 ngày'
            ELSE '05. 15-30 ngày'
        END AS frequency_group
    FROM user_activity
)

SELECT
    frequency_group,
    COUNT(*) AS total_users,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (), 2
    ) AS user_pct,

    ROUND(AVG(total_minutes), 2) AS avg_minutes,
    ROUND(AVG(total_lessons), 2) AS avg_lessons,
    ROUND(AVG(total_exercises), 2) AS avg_exercises

FROM user_segment
GROUP BY frequency_group
ORDER BY frequency_group;

-- Ta sẽ cho 1-7 ngày là ngắn hạn, 8-14 ngày là trung hạn và 15-30 ngày là dài hạn
-- Ở đây tỷ lệ những người tham gia học tập thường xuyên (dài hạn) chỉ 13 người chiếm 0.68%

-- Xem cohort xem số người trở lại qua các tuần 1,2,3
WITH cohort AS (
    SELECT
        user_id,
        registered_at::DATE AS registered_date,
        DATE_TRUNC('month', registered_at)::DATE AS cohort_month
    FROM users
    WHERE registered_at < '2026-12-01'
),

retention AS (
    SELECT
        c.user_id,
        c.cohort_month,
        c.registered_date,

        MAX(CASE
            WHEN d.activity_date = c.registered_date
            THEN 1 ELSE 0
        END) AS d0,

        MAX(CASE
            WHEN d.activity_date = c.registered_date + 1
            THEN 1 ELSE 0
        END) AS d1,

        MAX(CASE
            WHEN d.activity_date = c.registered_date + 7
            THEN 1 ELSE 0
        END) AS d7,

        MAX(CASE
            WHEN d.activity_date = c.registered_date + 14
            THEN 1 ELSE 0
        END) AS d14,

		MAX(CASE
            WHEN d.activity_date = c.registered_date + 28
            THEN 1 ELSE 0
        END) AS d28

    FROM cohort c
    LEFT JOIN daily_attendance d
        ON c.user_id = d.user_id
        AND d.activity_date BETWEEN c.registered_date
                                AND c.registered_date + 28
        AND d.activity_date < '2026-12-01'

    GROUP BY 1, 2, 3
)

SELECT
    cohort_month,
    COUNT(*) AS registered_users,

    ROUND(AVG(d0) * 100, 2) AS d0_pct,

    ROUND(
        AVG(d1) FILTER (
            WHERE registered_date + 1 <= DATE '2026-11-30'
        ) * 100, 2
    ) AS d1_retention,

    ROUND(
        AVG(d7) FILTER (
            WHERE registered_date + 7 <= DATE '2026-11-30'
        ) * 100, 2
    ) AS d7_retention,

    ROUND(
        AVG(d14) FILTER (
            WHERE registered_date + 14 <= DATE '2026-11-30'
        ) * 100, 2
    ) AS d14_retention,

	ROUND(
        AVG(d28) FILTER (
            WHERE registered_date + 28 <= DATE '2026-11-30'
        ) * 100, 2
    ) AS d28_retention

FROM retention
GROUP BY cohort_month
ORDER BY cohort_month;

-- Số người đăng ký tăng qua từng tháng 
-- nhưng tỷ lệ học từ tháng 10 qua tháng 11 lại có dấu hiệu giảm

--- XEM SỰ TĂNG TRƯỞNG LÀ ĐẾN TỪ NGƯỜI MỚI ĐĂNG KÝ HAY NGƯỜI CŨ ---
WITH user_history AS (
    SELECT
        u.user_id,
        u.registered_at::DATE AS registered_date,

        MIN(d.activity_date) AS first_learning_date,

        MAX(CASE
            WHEN d.activity_date >= '2026-10-01'
             AND d.activity_date < '2026-11-01'
            THEN 1 ELSE 0
        END) AS active_oct,

        MAX(CASE
            WHEN d.activity_date >= '2026-11-01'
             AND d.activity_date < '2026-12-01'
            THEN 1 ELSE 0
        END) AS active_nov

    FROM users u
    JOIN daily_attendance d
        ON u.user_id = d.user_id
    WHERE d.activity_date < '2026-12-01'
    GROUP BY 1, 2
),

classification AS (
    SELECT
        *,
        CASE
			-- Người mới đăng ký tháng 11
            WHEN active_nov = 1
             AND registered_date >= '2026-11-01'
                THEN 'New Users'
			-- Người học cả tháng 10 và tháng 11
            WHEN active_oct = 1 AND active_nov = 1
                THEN 'Retained Users'
			-- Người học tháng 11 nhưng không học tháng 10, đã học từ tháng 9
            WHEN active_nov = 1
             AND active_oct = 0
             AND first_learning_date < '2026-10-01'
                THEN 'Resurrected Users'
			-- Người đăng ký trước tháng 11 nhưng đến tháng 11 mới tham gia học
            WHEN active_nov = 1
             AND first_learning_date >= '2026-11-01'
                THEN 'Late Activated Users'
			-- Người có học ở tháng 10, nhưng không học tháng 11
            WHEN active_oct = 1 AND active_nov = 0
                THEN 'Churned Users'

        END AS user_type

    FROM user_history
)

SELECT
    user_type,
    COUNT(*) AS total_users,

    CASE
        WHEN user_type <> 'Churned Users'
        THEN ROUND(
            COUNT(*) * 100.0
            / NULLIF(
                SUM(SUM(active_nov)) OVER (), 0
            ), 2
        )
    END AS contribution_pct

FROM classification
WHERE user_type IS NOT NULL
GROUP BY user_type
ORDER BY total_users DESC;
-- Result không có những người học tháng 9, không học tháng 10 và quay lại vào tháng 11

--- SỬ DỤNG PHỄU CHUYỂN ĐỔI ĐỂ TÌM VẤN ĐỀ TRONG VIỆC CHUYỂN ĐÔI VÀ DUY TRÌ NGƯỜI HỌC ---
/* Visit Sessions --> Signup Started Sessions --> Registered Users --> Activated Users -->
   Repeat Learners --> Retained Learners */

WITH acquisition AS (
    SELECT
        DATE_TRUNC('month', date)::DATE AS month,
        SUM(visit_sessions) AS visits,
        SUM(signup_started_sessions) AS signup_started
    FROM acquisition_daily
    WHERE date < '2026-12-01'
    GROUP BY 1
),

user_activity AS (
    SELECT
        u.user_id,
        DATE_TRUNC('month', u.registered_at)::DATE AS month,
        COUNT(DISTINCT d.activity_date) AS active_days

    FROM users u

    LEFT JOIN daily_attendance d
        ON u.user_id = d.user_id
        AND d.activity_date >= u.registered_at::DATE
        AND d.activity_date < u.registered_at::DATE + 7

    WHERE u.registered_at::DATE + 6 <= DATE '2026-11-30'

    GROUP BY 1, 2
),

activation AS (
    SELECT
        month,
        COUNT(*) AS eligible_users,

        COUNT(*) FILTER (
            WHERE active_days >= 1
        ) AS activated_users,

        COUNT(*) FILTER (
            WHERE active_days >= 2
        ) AS repeat_users

    FROM user_activity
    GROUP BY 1
),

registration AS (
    SELECT
        DATE_TRUNC('month', registered_at)::DATE AS month,
        COUNT(*) AS registered_users
    FROM users
    WHERE registered_at < '2026-12-01'
    GROUP BY 1
)

SELECT
    a.month,
    a.visits,
    a.signup_started,
    r.registered_users,
    b.eligible_users,
    b.activated_users,
    b.repeat_users,

    -- Tỷ lệ bắt đầu đăng ký
    ROUND(
        a.signup_started * 100.0
        / NULLIF(a.visits, 0), 2
    ) AS signup_start_rate,

    -- Tỷ lệ đăng ký hoàn tất ước tính
    ROUND(
        r.registered_users * 100.0
        / NULLIF(a.signup_started, 0), 2
    ) AS signup_completion_proxy,

    -- Tỷ lệ học trong 7 ngày đầu
    ROUND(
        b.activated_users * 100.0
        / NULLIF(b.eligible_users, 0), 2
    ) AS activation_rate_7d,

    -- Tỷ lệ học từ 2 ngày trong 7 ngày đầu
    -- trên số người đã kích hoạt
    ROUND(
        b.repeat_users * 100.0
        / NULLIF(b.activated_users, 0), 2
    ) AS repeat_rate_7d

FROM acquisition a
LEFT JOIN registration r ON a.month = r.month
LEFT JOIN activation b ON a.month = b.month
ORDER BY a.month;

--- Phân tích hiệu quả từng chủ đề ---
WITH topic_activity AS (
    SELECT
        main_topic,
        user_id,
        COUNT(DISTINCT activity_date) AS active_days,
        SUM(learning_minutes) AS total_minutes,
        SUM(lessons_completed) AS total_lessons,
        SUM(exercises_completed) AS total_exercises
    FROM daily_attendance
    WHERE activity_date >= '2026-11-01'
      AND activity_date < '2026-12-01'
    GROUP BY 1, 2
),

topic_summary AS (
    SELECT
        main_topic,
        COUNT(*) AS total_users,
        SUM(total_minutes) AS learning_minutes,
        ROUND(AVG(total_minutes), 2) AS avg_minutes,
        ROUND(AVG(active_days), 2) AS avg_active_days,
        SUM(total_lessons) AS lessons_completed,
        SUM(total_exercises) AS exercises_completed,

        COUNT(*) FILTER (
            WHERE active_days >= 2
        ) AS repeat_users

    FROM topic_activity
    GROUP BY main_topic
)

SELECT
    *,
    ROUND(
        total_users * 100.0
        / NULLIF(
            (SELECT COUNT(DISTINCT user_id)
             FROM topic_activity), 0
        ), 2
    ) AS learner_reach_pct,

    ROUND(
        repeat_users * 100.0
        / NULLIF(total_users, 0), 2
    ) AS repeat_rate,

    DENSE_RANK() OVER (
        ORDER BY total_users DESC
    ) AS topic_rank

FROM topic_summary
ORDER BY total_users DESC;


--- Phân tích thiết bị học tập phổ biến của người học ---
WITH device_activity AS (
    SELECT
        activity_device,
        user_id,
        COUNT(*) AS active_days,
        SUM(learning_minutes) AS total_minutes,
        SUM(lessons_completed) AS total_lessons,
        SUM(exercises_completed) AS total_exercises
    FROM daily_attendance
    WHERE activity_date >= '2026-11-01'
      AND activity_date < '2026-12-01'
    GROUP BY 1, 2
)

SELECT
    activity_device,
    COUNT(*) AS total_users,
    SUM(active_days) AS total_learning_days,

    ROUND(
        SUM(active_days) * 100.0
        / SUM(SUM(active_days)) OVER (), 2
    ) AS learning_days_pct,

    ROUND(AVG(active_days), 2) AS avg_active_days,

    ROUND(AVG(total_minutes), 2) AS avg_minutes_per_user,

    ROUND(
        SUM(total_minutes) * 1.0
        / NULLIF(SUM(active_days), 0), 2
    ) AS avg_minutes_per_day,

    ROUND(AVG(total_lessons), 2) AS avg_lessons,
    ROUND(AVG(total_exercises), 2) AS avg_exercises

FROM device_activity
GROUP BY activity_device
ORDER BY total_users DESC;

-- Có bao nhiêu người thay đổi thiết bị khi học --
WITH device_behavior AS (
    SELECT
        u.user_id,
        u.registration_device,

        COUNT(DISTINCT d.activity_device)
            AS total_devices,

        COUNT(*) AS active_days,

        SUM(d.learning_minutes) AS total_minutes,

        BOOL_OR(
            u.registration_device <> d.activity_device
        ) AS changed_device

    FROM users u
    JOIN daily_attendance d
        ON u.user_id = d.user_id

    WHERE d.activity_date >= '2026-11-01'
      AND d.activity_date < '2026-12-01'

    GROUP BY 1, 2
),

device_segment AS (
    SELECT
        *,
        CASE
            WHEN total_devices >= 2
                THEN 'Multi-device'
            WHEN changed_device = TRUE
                THEN 'Different Device'
            ELSE 'Same Device'
        END AS device_group
    FROM device_behavior
)

SELECT
    device_group,
    COUNT(*) AS total_users,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (), 2
    ) AS user_pct,

    ROUND(AVG(active_days), 2) AS avg_active_days,
    ROUND(AVG(total_minutes), 2) AS avg_minutes

FROM device_segment
GROUP BY device_group
ORDER BY total_users DESC;

--- PHÂN TÍCH CHÂN DUNG NGƯỜI HỌC ---
WITH user_activity AS (
    SELECT
        u.user_id,

        COALESCE(
            NULLIF(TRIM(u.user_segment), ''),
            'Không xác định'
        ) AS user_segment,

        COALESCE(
            NULLIF(TRIM(u.experience_level), ''),
            'Không xác định'
        ) AS experience_level,

        COUNT(*) AS active_days,
        SUM(d.learning_minutes) AS total_minutes,
        SUM(d.lessons_completed) AS total_lessons,
        SUM(d.exercises_completed) AS total_exercises

    FROM users u
    JOIN daily_attendance d
        ON u.user_id = d.user_id

    WHERE d.activity_date >= '2026-11-01'
      AND d.activity_date < '2026-12-01'

    GROUP BY 1, 2, 3
)

SELECT
    user_segment,
    experience_level,

    COUNT(*) AS total_users,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (), 2
    ) AS user_pct,

    ROUND(AVG(active_days), 2) AS avg_active_days,
    ROUND(AVG(total_minutes), 2) AS avg_minutes,
    ROUND(AVG(total_lessons), 2) AS avg_lessons,
    ROUND(AVG(total_exercises), 2) AS avg_exercises,

    ROUND(
        COUNT(*) FILTER (WHERE active_days >= 2)
        * 100.0 / COUNT(*), 2
    ) AS repeat_rate

FROM user_activity
GROUP BY user_segment, experience_level
ORDER BY total_users DESC;

--- Phân tích chất lượng chuyển đổi theo nhóm đối tượng ---
WITH new_users AS (
    SELECT
        user_id,
        registered_at::DATE AS registered_date,

        COALESCE(
            NULLIF(TRIM(user_segment), ''),
            'Không xác định'
        ) AS user_segment,

        COALESCE(
            NULLIF(TRIM(experience_level), ''),
            'Không xác định'
        ) AS experience_level

    FROM users
    WHERE registered_at >= '2026-11-01'
      AND registered_at < '2026-11-25'
),

user_activity AS (
    SELECT
        n.user_id,
        n.user_segment,
        n.experience_level,

        COUNT(d.activity_date) AS active_days,
        COALESCE(SUM(d.learning_minutes), 0)
            AS total_minutes

    FROM new_users n
    LEFT JOIN daily_attendance d
        ON n.user_id = d.user_id
        AND d.activity_date >= n.registered_date
        AND d.activity_date < n.registered_date + 7

    GROUP BY 1, 2, 3
)

SELECT
    user_segment,
    experience_level,

    COUNT(*) AS registered_users,

    COUNT(*) FILTER (
        WHERE active_days >= 1
    ) AS activated_users,

    COUNT(*) FILTER (
        WHERE active_days >= 2
    ) AS repeat_users,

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
        AVG(total_minutes) FILTER (
            WHERE active_days >= 1
        ), 2
    ) AS avg_minutes_per_learner

FROM user_activity
GROUP BY user_segment, experience_level
ORDER BY activation_rate DESC, registered_users DESC;

-- Phân tích chủ đề yêu thích của từng nhóm người dùng --
WITH topic_segment AS (
    SELECT
        COALESCE(
            NULLIF(TRIM(u.user_segment), ''),
            'Không xác định'
        ) AS user_segment,
        d.main_topic,
        COUNT(DISTINCT d.user_id) AS total_users,
        SUM(d.learning_minutes) AS total_minutes

    FROM users u
    JOIN daily_attendance d
        ON u.user_id = d.user_id

    WHERE d.activity_date >= '2026-11-01'
      AND d.activity_date < '2026-12-01'

    GROUP BY 1, 2
),

topic_ranking AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY user_segment
            ORDER BY total_users DESC,
                     total_minutes DESC,
                     main_topic ASC
        ) AS topic_rank
    FROM topic_segment
)

SELECT *
FROM topic_ranking
WHERE topic_rank <= 3
ORDER BY user_segment, topic_rank;