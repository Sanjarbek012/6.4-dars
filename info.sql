-- DATABASE
CREATE DATABASE school_db;
\c school_db

-- JADVALLAR

CREATE TABLE students (
    id         SERIAL PRIMARY KEY,
    full_name  VARCHAR(100) NOT NULL,
    birth_date DATE,
    grade      NUMERIC(5,2) DEFAULT 0
);

CREATE TABLE courses (
    id   SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL
);

CREATE TABLE enrollments (
    id          SERIAL PRIMARY KEY,
    student_id  INT NOT NULL,
    course_id   INT NOT NULL,
    enrolled_at TIMESTAMP DEFAULT NOW(),
    CONSTRAINT fk_enroll_student
        FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    CONSTRAINT fk_enroll_course
        FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
    UNIQUE (student_id, course_id)
);

CREATE TABLE notifications (
    id         SERIAL PRIMARY KEY,
    student_id INT,
    message    TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);


-- MA'LUMOTLAR

INSERT INTO students (full_name, birth_date, grade) VALUES
  ('Sardor Toshmatov', '2000-01-15', 85),
  ('Malika Ergasheva', '1999-05-20', 72),
  ('Jasur Nazarov',   '2001-03-10', 90),
  ('Nodira Holiqova', '2000-11-25', 60),
  ('Bobur Rahimov',   '1998-07-08', 78);

INSERT INTO courses (name) VALUES
  ('Python'),
  ('Django'),
  ('SQL'),
  ('English'),
  ('Math');

INSERT INTO enrollments (student_id, course_id) VALUES
  (1, 1), (1, 3),
  (2, 2), (2, 3),
  (3, 1), (3, 2),
  (4, 4),
  (5, 5);


-- BIRINCHI TOPSHIRIQ


-- 1. Function
CREATE OR REPLACE FUNCTION get_student_age(p_student_id INT)
RETURNS INT AS $$
DECLARE
    birth DATE;
    age   INT;
BEGIN
    SELECT birth_date INTO birth
    FROM students WHERE id = p_student_id;

    age := EXTRACT(YEAR FROM AGE(NOW(), birth));
    RETURN age;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish
SELECT full_name, get_student_age(id) AS yoshi
FROM students;


-- 2. Procedure
CREATE OR REPLACE PROCEDURE enroll_students(
    p_course_id  INT,
    p_student_ids INT[]
)
LANGUAGE plpgsql AS $$
DECLARE
    s_id INT;
BEGIN
    FOREACH s_id IN ARRAY p_student_ids LOOP
        INSERT INTO enrollments (student_id, course_id)
        VALUES (s_id, p_course_id)
        ON CONFLICT (student_id, course_id) DO NOTHING;
    END LOOP;
END;
$$;

-- Ishlatish
CALL enroll_students(2, ARRAY[4, 5]);
SELECT * FROM enrollments;


-- 3. Trigger
CREATE OR REPLACE FUNCTION notify_grade_decrease()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.grade < OLD.grade THEN
        INSERT INTO notifications (student_id, message)
        VALUES (NEW.id, 'Sizning baho pastlashdi');
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_grade_decrease
AFTER UPDATE ON students
FOR EACH ROW
EXECUTE FUNCTION notify_grade_decrease();

-- Test
UPDATE students SET grade = 50 WHERE id = 1;
SELECT * FROM notifications;


-- 4. Function
CREATE OR REPLACE FUNCTION get_avg_grade(p_course_id INT)
RETURNS NUMERIC AS $$
DECLARE
    avg_grade NUMERIC;
BEGIN
    SELECT AVG(s.grade) INTO avg_grade
    FROM enrollments e
    JOIN students s ON e.student_id = s.id
    WHERE e.course_id = p_course_id;

    RETURN ROUND(avg_grade, 2);
END;
$$ LANGUAGE plpgsql;

-- Ishlatish
SELECT c.name AS kurs, get_avg_grade(c.id) AS ortacha_baho
FROM courses c;


-- 5. Trigger
CREATE OR REPLACE FUNCTION check_duplicate_enrollment()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM enrollments
        WHERE student_id = NEW.student_id
          AND course_id  = NEW.course_id
    ) THEN
        RAISE EXCEPTION 'Talaba bu kursga allaqachon yozilgan!';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_duplicate_enrollment
BEFORE INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION check_duplicate_enrollment();

-- Test :
INSERT INTO enrollments (student_id, course_id) VALUES (1, 1);



-- IKKINCHI TOPSHIRIQ


-- 1. Function
CREATE OR REPLACE FUNCTION get_best_student(p_course_id INT)
RETURNS TABLE(full_name VARCHAR, grade NUMERIC, enrolled_at TIMESTAMP) AS $$
BEGIN
    RETURN QUERY
    SELECT s.full_name, s.grade, e.enrolled_at
    FROM enrollments e
    JOIN students s ON e.student_id = s.id
    WHERE e.course_id = p_course_id
    ORDER BY s.grade DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish
SELECT * FROM get_best_student(1);


-- 2. Procedure
CREATE OR REPLACE PROCEDURE count_enrolled_students(
    p_course_id INT,
    OUT total   INT
)
LANGUAGE plpgsql AS $$
BEGIN
    SELECT COUNT(*) INTO total
    FROM enrollments
    WHERE course_id = p_course_id;
END;
$$;

-- Ishlatish
CALL count_enrolled_students(1, NULL);


-- 3. Trigger
CREATE OR REPLACE FUNCTION notify_enrollment()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO notifications (student_id, message)
    VALUES (
        NEW.student_id,
        'Sizning royxatdan otishingiz muvaffaqiyatli amalga oshdi'
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_enrollment_notify
AFTER INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION notify_enrollment();

-- Test:
INSERT INTO enrollments (student_id, course_id) VALUES (5, 3);
SELECT * FROM notifications;