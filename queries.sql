-- PostgreSQL. База project_sql, схема public. Только чтение.
-- Список городов в 5.7: https://ru.wikipedia.org/wiki/Города-миллионеры_России

-- Задание 3.1
SELECT COUNT(*) AS vacancies FROM vacancies;

-- Задание 3.2
SELECT COUNT(*) AS employers FROM employers;

-- Задание 3.3
SELECT COUNT(*) AS areas FROM areas;

-- Задание 3.4
SELECT COUNT(*) AS industries FROM industries;

-- Задание 4.1
-- Считаю по id вакансии. Для регионов без объявлений получу 0.
SELECT a.name AS area, COUNT(v.id) AS cnt
FROM areas AS a
LEFT JOIN vacancies AS v ON v.area_id = a.id
GROUP BY a.id, a.name
ORDER BY cnt DESC, area, a.id;

-- Задание 4.2
-- Достаточно одной заполненной границы.
SELECT COUNT(*) AS with_salary
FROM vacancies
WHERE salary_from IS NOT NULL OR salary_to IS NOT NULL;

-- Задание 4.3
-- AVG пропускает NULL. У каждой границы свой знаменатель.
SELECT ROUND(AVG(salary_from)) AS mean_from,
       ROUND(AVG(salary_to)) AS mean_to,
       COUNT(salary_from) AS n_from,
       COUNT(salary_to) AS n_to
FROM vacancies;

-- Задание 4.4
SELECT schedule, employment, COUNT(*) AS cnt
FROM vacancies
GROUP BY schedule, employment
ORDER BY cnt DESC, schedule, employment;

-- Задание 4.5
SELECT experience, COUNT(*) AS cnt
FROM vacancies
GROUP BY experience
ORDER BY cnt, experience;

-- Задание 5.1
-- Нумерую компании по числу вакансий. При равенстве учитываю название и id.
WITH counts AS (
    SELECT e.id, e.name, COUNT(*) AS cnt
    FROM vacancies AS v
    JOIN employers AS e ON e.id = v.employer_id
    GROUP BY e.id, e.name
),
ranked AS (
    SELECT ROW_NUMBER() OVER (ORDER BY cnt DESC, name, id) AS place, name, cnt
    FROM counts
)
SELECT place, name, cnt
FROM ranked
WHERE place IN (1, 5)
ORDER BY place;

-- Задание 5.2
-- Сначала считаю обе величины отдельно, чтобы строки не перемножались.
WITH companies AS (
    SELECT area, COUNT(*) AS employers
    FROM employers
    GROUP BY area
),
jobs AS (
    SELECT area_id, COUNT(*) AS vacancies
    FROM vacancies
    GROUP BY area_id
)
SELECT a.name AS area, COALESCE(c.employers, 0) AS employers,
       COALESCE(j.vacancies, 0) AS vacancies
FROM areas AS a
LEFT JOIN companies AS c ON c.area = a.id
LEFT JOIN jobs AS j ON j.area_id = a.id
ORDER BY vacancies, employers DESC, a.name, a.id;

-- Задание 5.3
-- Несколько объявлений в одном регионе считаю один раз.
SELECT e.id, e.name, COUNT(DISTINCT v.area_id) AS regions
FROM employers AS e
LEFT JOIN vacancies AS v ON v.employer_id = e.id
GROUP BY e.id, e.name
ORDER BY regions DESC, e.name, e.id;

-- Задание 5.4
SELECT COUNT(*) AS no_industry
FROM employers AS e
WHERE NOT EXISTS (
    SELECT 1
    FROM employers_industries AS ei
    WHERE ei.employer_id = e.id
);

-- Задание 5.5
-- Убираю пробелы по краям только для сортировки. Возвращаю исходное название.
SELECT e.name
FROM employers AS e
JOIN employers_industries AS ei ON ei.employer_id = e.id
GROUP BY e.id, e.name
HAVING COUNT(DISTINCT ei.industry_id) = 4
ORDER BY BTRIM(e.name), e.id
LIMIT 1 OFFSET 2;

-- Задание 5.6
SELECT COUNT(DISTINCT ei.employer_id) AS companies
FROM employers_industries AS ei
JOIN industries AS i ON i.id = ei.industry_id
WHERE i.name = 'Разработка программного обеспечения';

-- Задание 5.7
-- Total относится только к городам из списка.
SELECT CASE WHEN GROUPING(a.name) = 1 THEN 'Total' ELSE a.name END AS city,
       COUNT(*) AS cnt
FROM vacancies AS v
JOIN employers AS e ON e.id = v.employer_id
JOIN areas AS a ON a.id = v.area_id
WHERE e.name = 'Яндекс' AND a.name = ANY(ARRAY['Москва', 'Санкт-Петербург', 'Новосибирск', 'Екатеринбург', 'Казань', 'Красноярск', 'Нижний Новгород', 'Челябинск', 'Уфа', 'Краснодар', 'Самара', 'Ростов-на-Дону', 'Омск', 'Воронеж', 'Пермь', 'Волгоград'])
GROUP BY GROUPING SETS ((a.name), ())
ORDER BY cnt, GROUPING(a.name), city;

-- Задание 6.1
-- В этой задаче учитываю все названия с data или данн в любом регистре.
SELECT COUNT(*) AS related_to_data
FROM vacancies
WHERE name ILIKE '%data%' OR name ILIKE '%данн%';

-- Задание 6.2
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
)
-- Для начальной позиции достаточно одного из трёх условий.
SELECT COUNT(*) AS ds_jobs,
       COUNT(*) FILTER (WHERE junior) AS junior_jobs,
       -- Проверяю, в каких ещё сокращениях встречается ML.
       COUNT(*) FILTER (WHERE name LIKE '%QML%') AS qml,
       COUNT(*) FILTER (WHERE name LIKE '%AML%') AS aml
FROM ds;

-- Задание 6.3
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
),
samples AS (
    -- В первой строке результата оставляю исходную выборку.
    SELECT 'LIKE' AS ml_search, name, key_skills
    FROM ds
    UNION ALL
    -- Во второй меняю только регистр поиска ML. Каждую вакансию считаю один раз.
    SELECT 'ILIKE', v.name, v.key_skills
    FROM vacancies AS v
    WHERE (v.name ILIKE '%ML%' AND v.name NOT ILIKE '%HTML%')
       OR EXISTS (SELECT 1 FROM ds WHERE ds.id = v.id)
)
-- Если указаны оба навыка, вакансию учитываю один раз.
SELECT ml_search, COUNT(*) AS jobs,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%SQL%'
                          OR key_skills ILIKE '%Postgres%') AS sql_or_postgres,
       COUNT(*) FILTER (WHERE name ILIKE '%TeamLead%') AS teamlead
FROM samples
GROUP BY ml_search
ORDER BY jobs;

-- Задание 6.4
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
),
samples AS (
    -- В первой строке результата оставляю исходную выборку.
    SELECT 'LIKE' AS ml_search, name, key_skills
    FROM ds
    UNION ALL
    -- Во второй меняю только регистр поиска ML. Каждую вакансию считаю один раз.
    SELECT 'ILIKE', v.name, v.key_skills
    FROM vacancies AS v
    WHERE (v.name ILIKE '%ML%' AND v.name NOT ILIKE '%HTML%')
       OR EXISTS (SELECT 1 FROM ds WHERE ds.id = v.id)
)
SELECT ml_search, COUNT(*) AS jobs,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%Python%') AS python
FROM samples
GROUP BY ml_search
ORDER BY jobs;

-- Задание 6.5
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
),
-- Навыки разделены табуляцией. Пустые элементы и пропуски исключаю.
skills AS (
    SELECT id, cardinality(array_remove(string_to_array(key_skills, E'\t'), '')) AS n
    FROM ds
    WHERE NULLIF(btrim(key_skills, E' \t'), '') IS NOT NULL
)
SELECT ROUND(AVG(n), 2) AS mean_skills, COUNT(*) AS with_skills
FROM skills;

-- Задание 6.6
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
),
-- Если известны обе границы, беру середину вилки. Иначе беру указанную сумму.
salaries AS (
    SELECT experience,
           COALESCE((salary_from::numeric + salary_to) / 2, salary_from, salary_to) AS salary
    FROM ds
    -- Если обе границы пустые, salary остаётся NULL. AVG пропустит эту вакансию.
)
SELECT experience, COUNT(*) AS jobs, COUNT(salary) AS with_salary,
       ROUND(AVG(salary)) AS mean_salary
FROM salaries
GROUP BY experience
ORDER BY mean_salary, experience;

-- Задание 7.1
-- Сопоставляю все объявления с зарплатой и объявления с двумя границами.
WITH offers AS (
    SELECT a.id, a.name AS area,
           COALESCE((v.salary_from::numeric + v.salary_to) / 2,
                    v.salary_from, v.salary_to) AS salary,
           v.salary_from IS NOT NULL AND v.salary_to IS NOT NULL AS both_known
    FROM vacancies AS v
    JOIN areas AS a ON a.id = v.area_id
)
SELECT area, COUNT(*) AS jobs, COUNT(salary) AS with_salary,
       ROUND(100.0 * COUNT(salary) / COUNT(*), 1) AS share_pct,
       COUNT(*) FILTER (WHERE both_known) AS both_bounds,
       ROUND((percentile_cont(0.5) WITHIN GROUP (ORDER BY salary))::numeric) AS median_rub,
       ROUND((percentile_cont(0.5) WITHIN GROUP (ORDER BY salary)
              FILTER (WHERE both_known))::numeric) AS median_both_rub
FROM offers
GROUP BY id, area
ORDER BY jobs DESC, area, id
LIMIT 5;

-- Задание 7.2
-- Сравниваю группы с разными требованиями к опыту внутри тех же регионов.
WITH top_areas AS (
    SELECT a.id, a.name, COUNT(*) AS jobs
    FROM vacancies AS v
    JOIN areas AS a ON a.id = v.area_id
    GROUP BY a.id, a.name
    ORDER BY jobs DESC, a.name, a.id
    LIMIT 5
),
offers AS (
    SELECT a.id, a.name AS area, a.jobs AS area_jobs, v.experience,
           COALESCE((v.salary_from::numeric + v.salary_to) / 2,
                    v.salary_from, v.salary_to) AS salary
    FROM top_areas AS a
    JOIN vacancies AS v ON v.area_id = a.id
)
SELECT area, experience, COUNT(*) AS jobs, COUNT(salary) AS with_salary,
       ROUND(100.0 * COUNT(salary) / COUNT(*), 1) AS share_pct,
       ROUND((percentile_cont(0.5) WITHIN GROUP (ORDER BY salary))::numeric) AS median_rub
FROM offers
GROUP BY id, area, area_jobs, experience
ORDER BY area_jobs DESC, area, jobs DESC, experience;

-- Задание 7.3
-- Считаю точные названия. Разные написания одной профессии останутся разными.
SELECT name, COUNT(*) AS jobs, COUNT(DISTINCT employer_id) AS companies
FROM vacancies
GROUP BY name
ORDER BY jobs DESC, name
LIMIT 10;

-- Задание 7.4
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
)
-- Сравниваю группы. Одна вакансия попадает только в одну из них.
SELECT CASE WHEN junior THEN 'Junior' ELSE 'Остальные' END AS level,
       COUNT(*) AS jobs,
       COUNT(*) FILTER (WHERE experience = 'Нет опыта') AS no_experience,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%SQL%'
                          OR key_skills ILIKE '%Postgres%') AS sql_or_postgres,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%Python%') AS python,
       ROUND(AVG(cardinality(array_remove(string_to_array(key_skills, E'\t'), '')))
             FILTER (WHERE NULLIF(btrim(key_skills, E' \t'), '') IS NOT NULL), 2) AS mean_skills,
       COUNT(COALESCE(salary_from, salary_to)) AS with_salary
FROM ds
GROUP BY junior
ORDER BY junior DESC;

-- Задание 7.5
WITH ds AS (
    SELECT id, name, key_skills, experience, employment, salary_from, salary_to,
           (name ILIKE '%junior%' OR experience = 'Нет опыта'
             OR employment = 'Стажировка') AS junior
    FROM vacancies
    WHERE name ILIKE '%data scientist%'
       OR name ILIKE '%data science%'
       OR name ILIKE '%исследователь данных%'
       OR (name LIKE '%ML%' AND name NOT ILIKE '%HTML%')
       OR name ILIKE '%machine learning%'
       OR name ILIKE '%машинн%обучен%'
)
-- Оставляю только Junior. Стажировки уже входят в число вакансий.
SELECT experience,
       COUNT(*) AS jobs,
       COUNT(*) FILTER (WHERE name ILIKE '%junior%') AS junior_in_title,
       COUNT(*) FILTER (WHERE employment = 'Стажировка') AS internships,
       COUNT(NULLIF(btrim(key_skills, E' \t'), '')) AS with_skills,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%Python%') AS python,
       COUNT(*) FILTER (WHERE key_skills ILIKE '%SQL%'
                          OR key_skills ILIKE '%Postgres%') AS sql_or_postgres
FROM ds
WHERE junior
GROUP BY experience
ORDER BY jobs DESC, experience;
