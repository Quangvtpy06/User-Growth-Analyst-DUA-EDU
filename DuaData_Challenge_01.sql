BEGIN;

-- 1. Thông tin người dùng
CREATE TABLE public.users (
    user_id TEXT PRIMARY KEY,
    registered_at TIMESTAMP NOT NULL,
    acquisition_source TEXT NOT NULL,
    registration_device TEXT NOT NULL,
    user_segment TEXT,
    region TEXT NOT NULL,
    experience_level TEXT
);

-- 2. Hoạt động học tập hàng ngày
CREATE TABLE public.daily_attendance (
    user_id TEXT REFERENCES public.users(user_id),
    activity_date DATE,
    learning_minutes INTEGER NOT NULL
        CHECK (learning_minutes > 0),
    lessons_completed INTEGER NOT NULL
        CHECK (lessons_completed >= 0),
    exercises_completed INTEGER NOT NULL
        CHECK (exercises_completed >= 0),
    activity_device TEXT NOT NULL,
    main_topic TEXT NOT NULL,

    PRIMARY KEY (user_id, activity_date)
);

-- 3. Dữ liệu truy cập hàng ngày
CREATE TABLE public.acquisition_daily (
    "date" DATE,
    source TEXT,
    device TEXT,
    visit_sessions INTEGER NOT NULL
        CHECK (visit_sessions >= 0),
    signup_started_sessions INTEGER NOT NULL
        CHECK (signup_started_sessions BETWEEN 0 AND visit_sessions),

    PRIMARY KEY ("date", source, device)
);

-- 4. Nhật ký sự kiện
CREATE TABLE public.event_log (
    event_date DATE PRIMARY KEY,
    event_area TEXT NOT NULL,
    description TEXT NOT NULL
);

COMMIT;