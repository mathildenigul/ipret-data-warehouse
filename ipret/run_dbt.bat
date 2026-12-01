@echo off
call C:\Users\mathi\dbt-env\Scripts\activate.bat
cd /d C:\Users\mathi\ipret-data-warehouse\ipret
dbt seed
dbt run
dbt test
dbt snapshot