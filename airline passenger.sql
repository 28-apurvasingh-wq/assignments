-- PART A: SETUP (run once)
DROP TABLE IF EXISTS airline_raw;
DROP TABLE IF EXISTS passengers;
DROP TABLE IF EXISTS flights;
DROP TABLE IF EXISTS ratings;
DROP TABLE IF EXISTS class_info;

CREATE TABLE airline_raw AS
SELECT CAST(c1 AS INTEGER) AS id,
       c2 AS gender,
       c3 AS customer_type,
       CAST(c4 AS INTEGER) AS age,
       c5 AS type_of_travel,
       c6 AS class,
       CAST(c7 AS INTEGER) AS flight_distance,
       CAST(c8 AS INTEGER) AS wifi,
       CAST(c13 AS INTEGER) AS online_boarding,
       CAST(c14 AS INTEGER) AS seat_comfort,
       CAST(c15 AS INTEGER) AS entertainment,
       CAST(c16 AS INTEGER) AS on_board_service,
       CAST(c21 AS INTEGER) AS cleanliness,
       CAST(c22 AS INTEGER) AS departure_delay,
       CAST(c23 AS INTEGER) AS arrival_delay,
       TRIM(REPLACE(c24, char(13), '')) AS satisfaction
FROM test_cleaned
WHERE c1 <> 'id';

-- Steps 3 and 4: Create the tables with data
DROP TABLE IF EXISTS passengers;
DROP TABLE IF EXISTS flights;
DROP TABLE IF EXISTS ratings;
DROP TABLE IF EXISTS class_info;

CREATE TABLE passengers AS
SELECT DISTINCT id, gender, customer_type, age FROM airline_raw;

CREATE TABLE flights AS
SELECT DISTINCT id, type_of_travel, class, flight_distance, departure_delay, arrival_delay, satisfaction
FROM airline_raw;

CREATE TABLE ratings AS
SELECT DISTINCT id, wifi, online_boarding, seat_comfort, entertainment, on_board_service, cleanliness
FROM airline_raw;

CREATE TABLE class_info (class_name TEXT, cabin_group TEXT);
INSERT INTO class_info VALUES ('Business','Premium'), ('Eco Plus','Economy'), ('Eco','Economy');

SELECT COUNT(*) AS total_passengers FROM flights;

-- PART B: QUERIES (run one at a time)
-- Q1: Overall passengers and satisfaction rate
SELECT COUNT(*) AS total_passengers,
       SUM(CASE WHEN satisfaction = 'Satisfied' THEN 1 ELSE 0 END) AS satisfied,
       ROUND(100.0 * AVG(satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM flights;

-- Q2: Filter: loyal business travellers who are not satisfied and had a delay above 60 minutes
SELECT p.id, p.age, f.class, f.arrival_delay
FROM passengers p
JOIN flights f ON p.id = f.id
WHERE p.customer_type = 'Loyal Customer'
  AND f.type_of_travel = 'Business Travel'
  AND f.satisfaction <> 'Satisfied'
  AND f.arrival_delay > 60
ORDER BY f.arrival_delay DESC
LIMIT 10;

-- Q3: GROUP BY: satisfaction by class
SELECT class, COUNT(*) AS passengers,
       ROUND(100.0 * AVG(satisfaction = 'Satisfied'), 1) AS satisfaction_pct,
       ROUND(AVG(flight_distance), 0) AS avg_distance,
       MIN(arrival_delay) AS min_delay, MAX(arrival_delay) AS max_delay
FROM flights
GROUP BY class
ORDER BY satisfaction_pct DESC;

-- Q4: JOIN two tables: satisfaction by customer type and type of travel
SELECT p.customer_type, f.type_of_travel, COUNT(*) AS passengers,
       ROUND(100.0 * AVG(f.satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM passengers p
INNER JOIN flights f ON p.id = f.id
GROUP BY p.customer_type, f.type_of_travel
ORDER BY satisfaction_pct DESC;

-- Q5: JOIN: average service ratings of satisfied vs not satisfied (0 = not applicable)
SELECT f.satisfaction,
       ROUND(AVG(NULLIF(r.wifi, 0)), 2) AS wifi,
       ROUND(AVG(NULLIF(r.online_boarding, 0)), 2) AS online_boarding,
       ROUND(AVG(NULLIF(r.seat_comfort, 0)), 2) AS seat_comfort,
       ROUND(AVG(NULLIF(r.entertainment, 0)), 2) AS entertainment,
       ROUND(AVG(NULLIF(r.on_board_service, 0)), 2) AS on_board_service,
       ROUND(AVG(NULLIF(r.cleanliness, 0)), 2) AS cleanliness
FROM flights f
JOIN ratings r ON f.id = r.id
GROUP BY f.satisfaction;

-- Q6: CASE: effect of arrival delay on satisfaction
SELECT CASE WHEN arrival_delay = 0 THEN '1. On time'
            WHEN arrival_delay <= 15 THEN '2. 1-15 min'
            WHEN arrival_delay <= 60 THEN '3. 16-60 min'
            ELSE '4. Above 60 min' END AS delay_group,
       COUNT(*) AS passengers,
       ROUND(100.0 * AVG(satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM flights
GROUP BY delay_group
ORDER BY delay_group;

-- Q7: Three table JOIN: satisfaction by cabin group and gender
SELECT c.cabin_group, p.gender, COUNT(*) AS passengers,
       ROUND(100.0 * AVG(f.satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM flights f
JOIN passengers p ON f.id = p.id
JOIN class_info c ON f.class = c.class_name
GROUP BY c.cabin_group, p.gender
ORDER BY c.cabin_group, p.gender;

-- Q8: HAVING: age groups with satisfaction below 40 percent
SELECT CASE WHEN p.age <= 18 THEN '1. <=18'
            WHEN p.age <= 30 THEN '2. 19-30'
            WHEN p.age <= 45 THEN '3. 31-45'
            WHEN p.age <= 60 THEN '4. 46-60'
            ELSE '5. 60+' END AS age_group,
       COUNT(*) AS passengers,
       ROUND(100.0 * AVG(f.satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM passengers p
JOIN flights f ON p.id = f.id
GROUP BY age_group
HAVING AVG(f.satisfaction = 'Satisfied') < 0.40
ORDER BY age_group;

-- Q9: Subquery: passengers delayed more than the average delay
SELECT COUNT(*) AS passengers,
       ROUND(100.0 * AVG(satisfaction = 'Satisfied'), 1) AS satisfaction_pct
FROM flights
WHERE arrival_delay > (SELECT AVG(arrival_delay) FROM flights);

-- Q10: CTE and window function: rank segments from lowest satisfaction
WITH segment AS (
    SELECT f.type_of_travel, f.class, COUNT(*) AS passengers,
           ROUND(100.0 * AVG(f.satisfaction = 'Satisfied'), 1) AS satisfaction_pct
    FROM flights f
    GROUP BY f.type_of_travel, f.class
)
SELECT RANK() OVER (ORDER BY satisfaction_pct) AS priority_rank, *
FROM segment
ORDER BY priority_rank;