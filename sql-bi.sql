
-- 15.	Identify the top 5 doctors who generated the most revenue but had the fewest patients. (SQL)
WITH DoctorStats AS (
    SELECT
        d.`Doctor Name` AS doctor_name,
        d.`Doctor ID` AS doctor_id,
        COUNT(DISTINCT p.patient_id) AS patient_count,
        SUM(d.`Total Bill`) AS total_revenue
    FROM doctors AS d
    INNER JOIN patients AS p
        ON d.patient_id = p.patient_id
    GROUP BY d.`Doctor Name`, d.`Doctor ID`
),
AveragePatients AS (
    SELECT AVG(patient_count) AS avg_patient_count
    FROM DoctorStats
)
SELECT
    ds.doctor_name,
    ds.doctor_id,
    ds.patient_count,
    ROUND(ds.total_revenue, 2) AS total_revenue,
    ROUND(ds.total_revenue / NULLIF(ds.patient_count, 0), 2) AS revenue_per_patient
FROM DoctorStats AS ds
CROSS JOIN AveragePatients AS ap
WHERE ds.patient_count < ap.avg_patient_count
ORDER BY ds.total_revenue DESC
LIMIT 5;

-- 16.	Find the department where the average waiting time has decreased over three consecutive months. (SQL)

WITH PreparedVisits AS (
    SELECT
        d.department_referral,
        CASE
            WHEN CAST(p.`date` AS CHAR) REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{4}'
                THEN STR_TO_DATE(CAST(p.`date` AS CHAR), '%d-%m-%Y %H:%i')
            ELSE CAST(p.`date` AS DATETIME)
        END AS visit_datetime,
        p.patient_waittime
    FROM patients AS p
    INNER JOIN doctors AS d
        ON p.patient_id = d.patient_id
),
MonthlyWait AS (
    SELECT
        department_referral,
        DATE_FORMAT(visit_datetime, '%Y-%m') AS visit_month,
        ROUND(AVG(patient_waittime), 2) AS avg_wait
    FROM PreparedVisits
    WHERE visit_datetime IS NOT NULL
      AND patient_waittime IS NOT NULL
    GROUP BY department_referral, DATE_FORMAT(visit_datetime, '%Y-%m')
),
WaitTrend AS (
    SELECT department_referral,visit_month,avg_wait,
        LAG(avg_wait, 1) OVER (
            PARTITION BY department_referral ORDER BY visit_month
        ) AS previous_month_wait,
        LAG(avg_wait, 2) OVER (
            PARTITION BY department_referral ORDER BY visit_month
        ) AS two_months_ago_wait
    FROM MonthlyWait
)
SELECT
    department_referral,
    visit_month AS ending_month,
    two_months_ago_wait,
    previous_month_wait,
    avg_wait AS current_month_wait
FROM WaitTrend
WHERE two_months_ago_wait > previous_month_wait
  AND previous_month_wait > avg_wait
ORDER BY department_referral, ending_month;

-- 17.	Determine the ratio of male to female patients for each doctor and rank the doctors based on this ratio. (SQL)

WITH GenderCounts AS (
    SELECT
        d.`Doctor Name` AS doctor_name,
        d.`Doctor ID` AS doctor_id,
        SUM(CASE WHEN p.patient_gender = 'M' THEN 1 ELSE 0 END) AS male_patients,
        SUM(CASE WHEN p.patient_gender = 'F' THEN 1 ELSE 0 END) AS female_patients
    FROM doctors AS d
    INNER JOIN patients AS p
        ON d.patient_id = p.patient_id
    GROUP BY d.`Doctor Name`, d.`Doctor ID`
),
DoctorRatios AS (
    SELECT
        doctor_name,
        doctor_id,
        male_patients,
        female_patients,
        male_patients / NULLIF(female_patients, 0) AS male_female_ratio
    FROM GenderCounts
)
SELECT
    RANK() OVER (ORDER BY male_female_ratio DESC) AS ratio_rank,
    doctor_name,
    doctor_id,
    male_patients,
    female_patients,
    ROUND(male_female_ratio, 2) AS male_female_ratio
FROM DoctorRatios
ORDER BY ratio_rank, doctor_name;

-- 18.	Calculate the average satisfaction score of patients for each doctor based on their visits. (SQL)

SELECT
    d.`Doctor Name` AS doctor_name,
    d.`Doctor ID` AS doctor_id,
    ROUND(AVG(p.patient_sat_score), 2) AS avg_satisfaction,
    COUNT(p.patient_sat_score) AS satisfaction_responses,
    COUNT(*) AS total_patients
FROM doctors AS d
INNER JOIN patients AS p
    ON d.patient_id = p.patient_id
GROUP BY d.`Doctor Name`, d.`Doctor ID`
HAVING COUNT(p.patient_sat_score) > 0
ORDER BY avg_satisfaction DESC;

-- 19.	Find doctors who have treated patients from different races and calculate the diversity of their patient base. (SQL)

WITH RaceCounts AS (
    SELECT d.`Doctor Name` AS doctor_name,d.`Doctor ID` AS doctor_id,
        p.patient_race,
        COUNT(*) AS race_patient_count
    FROM doctors AS d
    INNER JOIN patients AS p
        ON d.patient_id = p.patient_id
    WHERE p.patient_race IS NOT NULL
    GROUP BY d.`Doctor Name`, d.`Doctor ID`,p.patient_race
),
DoctorTotals AS (
    SELECT doctor_name,doctor_id,SUM(race_patient_count) AS total_patients,
        COUNT(*) AS race_categories
    FROM RaceCounts
    GROUP BY doctor_name, doctor_id
),
DiversityScores AS (
    SELECT rc.doctor_name,rc.doctor_id,dt.total_patients,dt.race_categories,
        SUM(POWER(rc.race_patient_count / dt.total_patients,2)) AS concentration
    FROM RaceCounts AS rc
    INNER JOIN DoctorTotals AS dt
        ON rc.doctor_id = dt.doctor_id
    GROUP BY rc.doctor_name,rc.doctor_id,dt.total_patients,
        dt.race_categories
)
SELECT doctor_name,doctor_id,total_patients,race_categories,
    ROUND(1 - concentration, 3) AS simpson_diversity_index
FROM DiversityScores
ORDER BY simpson_diversity_index DESC;

-- 20.	Calculate the ratio of total bills generated by male patients to female patients for each department. (SQL)

SELECT
    d.department_referral,
    ROUND(
        SUM(CASE WHEN p.patient_gender = 'M' THEN d.`Total Bill` ELSE 0 END),
        2
    ) AS male_total_bill,
    ROUND(
        SUM(CASE WHEN p.patient_gender = 'F' THEN d.`Total Bill` ELSE 0 END),
        2
    ) AS female_total_bill,
    ROUND(
        SUM(CASE WHEN p.patient_gender = 'M' THEN d.`Total Bill` ELSE 0 END)
        /
        NULLIF(
            SUM(CASE WHEN p.patient_gender = 'F' THEN d.`Total Bill` ELSE 0 END),
            0
        ),
        2
    ) AS male_female_bill_ratio
FROM doctors AS d
INNER JOIN patients AS p
    ON d.patient_id = p.patient_id
GROUP BY d.department_referral
ORDER BY male_female_bill_ratio DESC;

-- 21.	Update the patient satisfaction score for all patients who visited the "General Practice" department and had a waiting time of more than 30 minutes. Increase their satisfaction score by 2 points, but ensure that the satisfaction score does not exceed 10. (SQL)

UPDATE patients AS p
SET p.patient_sat_score =
    LEAST(CAST(p.patient_sat_score AS DECIMAL(4,2)) + 2, 10)
WHERE p.patient_id IN (
    SELECT eligible.patient_id
    FROM (
        SELECT DISTINCT p2.patient_id
        FROM patients AS p2
        INNER JOIN doctors AS d2
            ON p2.patient_id = d2.patient_id
        WHERE d2.department_referral = 'General Practice'
          AND p2.patient_waittime > 30
          AND p2.patient_sat_score IS NOT NULL
          AND TRIM(CAST(p2.patient_sat_score AS CHAR)) <> ''
    ) AS eligible
);

SELECT
    COUNT(*) AS eligible_records,
    SUM(CASE WHEN p.patient_sat_score = 10 THEN 1 ELSE 0 END) AS scores_at_10,
    SUM(CASE WHEN p.patient_sat_score < 10 THEN 1 ELSE 0 END) AS scores_below_10
FROM patients AS p
INNER JOIN doctors AS d
    ON p.patient_id = d.patient_id
WHERE d.department_referral = 'General Practice'
  AND p.patient_waittime > 30
  AND p.patient_sat_score IS NOT NULL;