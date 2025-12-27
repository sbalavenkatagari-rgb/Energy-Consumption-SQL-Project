------------------------------------------------
-- 1. CREATE DATABASE
------------------------------------------------

CREATE DATABASE EnergyDB;

---------------------------------------------------------------
-- USE DATABASE
---------------------------------------------------------------
USE EnergyDB;

-------------------------------------------------------
-- 2. CREATING TABLES
-------------------------------------------------------

/* 
IMPORTANT NOTE:
The CSV files were imported using SSMS "Import Flat File", which automatically
creates the database tables. Therefore, this script uses conditional table
creation (IF OBJECT_ID IS NULL) to avoid errors when re-running the script
and to ensure compatibility with already existing tables.
*/


------------------------------------------------
-- 1. COUNTRY TABLE
------------------------------------------------
IF OBJECT_ID('Country', 'U') IS NULL     --- U: User-defined table
BEGIN
    CREATE TABLE Country(
        CID VARCHAR(10) PRIMARY KEY,
        Country VARCHAR(100) UNIQUE
    );
END
GO

SELECT * FROM Country;
GO


------------------------------------------------
-- 2. POPULATION TABLE
------------------------------------------------
IF OBJECT_ID('Population', 'U') IS NULL
BEGIN
    CREATE TABLE Population(
        countries VARCHAR(100),
        year INT,
        Value FLOAT,
        FOREIGN KEY (countries) REFERENCES Country(Country)
    );
END
GO

SELECT * FROM Population;
GO


------------------------------------------------
-- 3. GDP TABLE
------------------------------------------------
IF OBJECT_ID('Gdp', 'U') IS NULL
BEGIN    
    CREATE TABLE Gdp (
        Country VARCHAR(100),
        year INT,
        Value FLOAT,
        FOREIGN KEY (Country) REFERENCES Country(Country)
    );
END
GO


SELECT * FROM Gdp;
GO


------------------------------------------------
-- 4. PRODUCTION TABLE
------------------------------------------------
IF OBJECT_ID('Production', 'U') IS NULL
BEGIN
    CREATE TABLE Production (
        country VARCHAR(100),
        energy VARCHAR(50),
        year INT,
        production FLOAT NULL,
        FOREIGN KEY (country) REFERENCES Country(Country)
    );
END
GO

SELECT * FROM Production;
GO

------------------------------------------------
-- 5. CONSUMPTION TABLE 
------------------------------------------------
IF OBJECT_ID('Consumption', 'U') IS NULL
BEGIN
    CREATE TABLE Consumption (
        country VARCHAR(100),
        energy VARCHAR(50),
        year INT,
        consumption FLOAT NULL,
        FOREIGN KEY (country) REFERENCES Country(Country)
    );
END
GO

SELECT * FROM Consumption;
GO

------------------------------------------------
-- 6. EMISSION TABLE 
------------------------------------------------
IF OBJECT_ID('Emission', 'U') IS NULL
BEGIN
    CREATE TABLE Emission (
        country VARCHAR(100),
        energy_type VARCHAR(50),
        year INT,
        emission FLOAT NULL,
        per_capita_emission FLOAT,
        FOREIGN KEY (country) REFERENCES Country(Country)
    );
END
GO

SELECT * FROM Emission;
GO



------------------------------------------------
-- 4. DATA IMPORT NOTE
------------------------------------------------
/*
IMPORT CSV DATA USING SSMS:
Right click ENERGYDB → Tasks → Import Flat File

IMPORT ORDER (IMPORTANT):
1. country
2. population
3. gdp
4. production
5. consumption
6. emission
*/

-------------------------------------------
--- 5.Data Analysis Questions
--------------------------------------------

--------------------------------------
-- 1.General & Comparative Analysis
--------------------------------------

/*What is the total emission per country for the most recent year available?*/

WITH LatestYear AS (
    SELECT
        country,
        MAX(year) AS latest_year
    FROM Emission
    GROUP BY country
)
SELECT
    e.country,
    e.year,
    SUM(e.emission) AS total_emission
FROM Emission e
JOIN LatestYear ly
    ON e.country = ly.country
   AND e.year = ly.latest_year
GROUP BY e.country, e.year
ORDER BY total_emission DESC;

/*What are the top 5 countries by GDP in the most recent year?*/

WITH LatestYear AS (
    SELECT
        Country,
        MAX(year) AS latest_year
    FROM Gdp
    GROUP BY Country
)
SELECT TOP 5
    g.Country,
    g.year,
    g.Value AS gdp
FROM Gdp g
JOIN LatestYear ly
    ON g.Country = ly.Country
   AND g.year = ly.latest_year
ORDER BY g.Value DESC;


/*Compare energy production and consumption by country and year. */

SELECT
    p.country,
    p.year,
    p.energy,
    SUM(p.production) AS total_production,
    SUM(c.consumption) AS total_consumption
FROM Production p
JOIN Consumption c
    ON p.country = c.country
   AND p.energy = c.energy
   AND p.year = c.year
GROUP BY
    p.country,
    p.year,
    p.energy
ORDER BY
    p.country,
    p.year;


/*Which energy types contribute most to emissions across all countries?*/

SELECT
    energy_type,
    SUM(emission) AS total_emission
FROM Emission
GROUP BY energy_type
ORDER BY total_emission DESC;


------------------------------------------
-- 2.Trend Analysis Over Time
------------------------------------------

/*How have global emissions changed year over year?*/

SELECT
    year,
    SUM(emission) AS global_emission
FROM Emission
GROUP BY year
ORDER BY year;

/*What is the trend in GDP for each country over the given years?*/

SELECT
    Country,
    year,
    Value AS gdp
FROM Gdp
ORDER BY Country, year;

/*How has population growth affected total emissions in each country?*/

SELECT
    p.countries AS country,
    p.year,
    p.Value AS population,
    SUM(e.emission) AS total_emission
FROM Population p
JOIN Emission e
    ON p.countries = e.country
   AND p.year = e.year
GROUP BY
    p.countries,
    p.year,
    p.Value
ORDER BY
    p.countries,
    p.year;

/*Has energy consumption increased or decreased over the years for major economies?*/

WITH LatestGDPYear AS (
    SELECT
        Country,
        MAX(year) AS latest_year
    FROM Gdp
    GROUP BY Country
),
MajorEconomies AS (
    SELECT TOP 5
        g.Country
    FROM Gdp g
    JOIN LatestGDPYear l
        ON g.Country = l.Country
       AND g.year = l.latest_year
    ORDER BY g.Value DESC
)
SELECT * FROM MajorEconomies;

SELECT
    c.country,
    c.year,
    SUM(c.consumption) AS total_energy_consumption
FROM Consumption c
WHERE c.country IN (
    SELECT Country FROM (
        SELECT TOP 5
            g.Country
        FROM Gdp g
        JOIN (
            SELECT Country, MAX(year) AS latest_year
            FROM Gdp
            GROUP BY Country
        ) ly
        ON g.Country = ly.Country
       AND g.year = ly.latest_year
        ORDER BY g.Value DESC
    ) AS MajorCountries
)
GROUP BY
    c.country,
    c.year
ORDER BY
    c.country,
    c.year;

/*What is the average yearly change in emissions per capita for each country?*/

WITH PerCapitaChange AS (
    SELECT
        country,
        year,
        per_capita_emission,
        per_capita_emission
          - LAG(per_capita_emission) OVER (
                PARTITION BY country
                ORDER BY year
            ) AS yearly_change
    FROM Emission
)
SELECT
    country,
    AVG(yearly_change) AS avg_yearly_change_per_capita
FROM PerCapitaChange
WHERE yearly_change IS NOT NULL
GROUP BY country
ORDER BY avg_yearly_change_per_capita DESC;

-----------------------------------------
-- 3.Ratio & Per Capita Analysis
-----------------------------------------

/*What is the emission-to-GDP ratio for each country by year?*/

SELECT
    e.country,
    e.year,
    SUM(e.emission) AS total_emission,
    g.Value AS gdp,
    CASE
        WHEN g.Value = 0 OR g.Value IS NULL THEN NULL
        ELSE ROUND(SUM(e.emission) / g.Value, 6)
    END AS emission_to_gdp_ratio
FROM Emission e
JOIN Gdp g
    ON e.country = g.Country
   AND e.year = g.year
GROUP BY
    e.country,
    e.year,
    g.Value
ORDER BY
    e.country,
    e.year;

/*What is the energy consumption per capita for each country over the last
decade?*/

WITH LastTenYears AS (
    SELECT DISTINCT year
    FROM Consumption
    WHERE year >= (
        SELECT MAX(year) - 9 FROM Consumption
    )
)
SELECT
    c.country,
    c.year,
    SUM(c.consumption) AS total_consumption,
    p.Value AS population,
    CASE
        WHEN p.Value = 0 OR p.Value IS NULL THEN NULL
        ELSE ROUND(SUM(c.consumption) / p.Value, 6)
    END AS consumption_per_capita
FROM Consumption c
JOIN Population p
    ON c.country = p.countries
   AND c.year = p.year
JOIN LastTenYears l
    ON c.year = l.year
GROUP BY
    c.country,
    c.year,
    p.Value
ORDER BY
    c.country,
    c.year;

/*How does energy production per capita vary across countries?*/

SELECT
    country,
    ROUND(AVG(production_per_capita), 6) AS avg_production_per_capita
FROM (
    SELECT
        pr.country,
        pr.year,
        SUM(pr.production) / p.Value AS production_per_capita
    FROM Production pr
    JOIN Population p
        ON pr.country = p.countries
       AND pr.year = p.year
    GROUP BY pr.country, pr.year, p.Value
) t
GROUP BY country
ORDER BY avg_production_per_capita DESC;

/*Which countries have the highest energy consumption relative to GDP?*/

WITH CommonYears AS (
    SELECT MAX(c.year) AS latest_common_year
    FROM Consumption c
    INNER JOIN Gdp g
        ON c.country = g.Country
       AND c.year = g.year
)
SELECT
    c.country,
    SUM(c.consumption) AS total_consumption,
    g.Value AS gdp,
    ROUND(SUM(c.consumption) / g.Value, 6) AS consumption_to_gdp_ratio
FROM Consumption c
JOIN Gdp g
    ON c.country = g.Country
   AND c.year = g.year
JOIN CommonYears cy
    ON c.year = cy.latest_common_year
WHERE g.Value IS NOT NULL
  AND g.Value <> 0
GROUP BY
    c.country,
    g.Value
ORDER BY
    consumption_to_gdp_ratio DESC;

/*What is the correlation between GDP growth and energy production growth?*/

WITH GDP_Growth AS (
    SELECT
        Country,
        year,
        (Value - LAG(Value) OVER (PARTITION BY Country ORDER BY year))
        / NULLIF(LAG(Value) OVER (PARTITION BY Country ORDER BY year), 0) AS gdp_growth
    FROM Gdp
),
Production_Growth AS (
    SELECT
        country,
        year,
        (SUM(production) - LAG(SUM(production)) OVER (PARTITION BY country ORDER BY year))
        / NULLIF(LAG(SUM(production)) OVER (PARTITION BY country ORDER BY year), 0) AS production_growth
    FROM Production
    GROUP BY country, year
),
Growth_Data AS (
    SELECT
        g.Country,
        g.year,
        g.gdp_growth,
        p.production_growth
    FROM GDP_Growth g
    JOIN Production_Growth p
        ON g.Country = p.country
       AND g.year = p.year
    WHERE g.gdp_growth IS NOT NULL
      AND p.production_growth IS NOT NULL
)
SELECT
    Country,
    ROUND(
        (
            COUNT(*) * SUM(gdp_growth * production_growth)
            - SUM(gdp_growth) * SUM(production_growth)
        )
        /
        NULLIF(
            SQRT(
                (COUNT(*) * SUM(gdp_growth * gdp_growth)
                 - POWER(SUM(gdp_growth), 2))
                *
                (COUNT(*) * SUM(production_growth * production_growth)
                 - POWER(SUM(production_growth), 2))
            ), 0
        ), 4
    ) AS correlation_coefficient
FROM Growth_Data
GROUP BY Country
ORDER BY correlation_coefficient DESC;

----------------------------------------
-- 4.Global Comparisons
----------------------------------------

/*What are the top 10 countries by population and how do their emissions
compare?*/

WITH LatestCommonYear AS (
    SELECT MIN(max_year) AS latest_year
    FROM (
        SELECT MAX(year) AS max_year FROM Population
        UNION ALL
        SELECT MAX(year) AS max_year FROM Emission
    ) t
),
Top10Population AS (
    SELECT TOP 10
        p.countries AS country,
        p.Value AS population
    FROM Population p
    JOIN LatestCommonYear y
        ON p.year = y.latest_year
    ORDER BY p.Value DESC
)
SELECT
    t.country,
    t.population,
    SUM(e.emission) AS total_emission
FROM Top10Population t
LEFT JOIN Emission e
    ON t.country = e.country
JOIN LatestCommonYear y
    ON e.year = y.latest_year
GROUP BY
    t.country,
    t.population
ORDER BY
    t.population DESC;

/*Which countries have improved (reduced) their per capita emissions the most
over the last decade?*/

WITH PerCapitaEmission AS (
    SELECT
        LTRIM(RTRIM(e.country)) AS country,
        e.year,
        SUM(e.emission) / p.Value AS per_capita_emission
    FROM Emission e
    JOIN Population p
        ON LTRIM(RTRIM(e.country)) = LTRIM(RTRIM(p.countries))
       AND e.year = p.year
    GROUP BY LTRIM(RTRIM(e.country)), e.year, p.Value
),
StartEnd AS (
    SELECT
        country,
        MIN(year) AS start_year,
        MAX(year) AS end_year
    FROM PerCapitaEmission
    GROUP BY country
)
SELECT
    s.country,
    pe1.per_capita_emission AS start_emission,
    pe2.per_capita_emission AS end_emission,
    ROUND(pe1.per_capita_emission - pe2.per_capita_emission, 6) AS reduction
FROM StartEnd s
JOIN PerCapitaEmission pe1
    ON s.country = pe1.country AND s.start_year = pe1.year
JOIN PerCapitaEmission pe2
    ON s.country = pe2.country AND s.end_year = pe2.year
ORDER BY reduction DESC;

/*What is the global share (%) of emissions by country?*/

WITH LatestYear AS (
    SELECT MAX(year) AS latest_year
    FROM Emission
),
CountryEmissions AS (
    SELECT
        country,
        SUM(emission) AS country_emission
    FROM Emission
    JOIN LatestYear ly
        ON Emission.year = ly.latest_year
    GROUP BY country
),
GlobalEmission AS (
    SELECT SUM(country_emission) AS global_emission
    FROM CountryEmissions
)
SELECT
    c.country,
    c.country_emission,
    ROUND((c.country_emission * 100.0) / g.global_emission, 2) AS global_share_percent
FROM CountryEmissions c
CROSS JOIN GlobalEmission g
ORDER BY global_share_percent DESC;

/*What is the global average GDP, emission, and population by year?*/

WITH CountryYearEmission AS (
    SELECT
        country,
        year,
        SUM(emission) AS total_emission
    FROM Emission
    GROUP BY country, year
)
SELECT
    g.year,
    ROUND(AVG(g.Value), 2) AS avg_gdp,
    ROUND(AVG(e.total_emission), 2) AS avg_emission,
    ROUND(AVG(p.Value), 2) AS avg_population
FROM Gdp g
JOIN Population p
    ON g.Country = p.countries
   AND g.year = p.year
JOIN CountryYearEmission e
    ON g.Country = e.country
   AND g.year = e.year
GROUP BY g.year
ORDER BY g.year;

