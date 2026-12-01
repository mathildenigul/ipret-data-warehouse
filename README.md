# IPRET — Loan Tracking Data Warehouse

End-to-end data warehouse project for ISTIC's EDD module (Data Warehouse — Part 1: Snowflake, Talend, dbt).

Raw loan-tracking CSV files are ingested into Snowflake, cleaned and modeled with dbt, and orchestrated both locally and on dbt Cloud. The project follows a classic **ELT** (Extract, Load, Transform) architecture with a **bronze / silver / gold** layered design.

## Architecture

```
9 CSV files (Google Drive)
        │
        ▼
   Talend Open Studio          →  one job per table + a master job (.bat/.sh launcher)
        │
        ▼
 Snowflake · BRONZE schema     →  raw data, untouched, all columns as text
        │
        ▼
   dbt (SILVER models)         →  cleaned dates, numbers, duplicates removed,
        │                          invalid rows routed to *_rejects tables
        ├── dbt SEEDS           →  clean lookup/reference tables (loaded by dbt itself)
        │
        ▼
 Snowflake · GOLD schema       →  star schema: fct_remboursement, dim_pret, dim_emprunteur
        │
        ├── dbt SNAPSHOTS       →  SCD Type 2 history on loan status (pret_snapshot)
        ├── dbt TESTS           →  uniqueness, not-null, referential integrity
        └── dbt DOCS            →  auto-generated lineage graph & documentation
```

The same project runs identically from a local machine (dbt Core) and from **dbt Cloud** (scheduled/triggerable job), proving the pipeline is portable and not just a one-off script.

## Tools used, and why

| Tool | Role |
|---|---|
| **Google Drive / local folder** | Source location for the 9 raw CSV files |
| **Talend Open Studio** | Extract & Load: reads the CSVs, loads them unmodified into Snowflake's bronze schema |
| **Snowflake** | Cloud data warehouse hosting all three layers (bronze, silver, gold) |
| **dbt (Core + Cloud)** | Transform: all cleaning, modeling, testing, documentation and historization logic, written in SQL |

Talend is deliberately kept as a "dumb" loader: all business logic and data-quality decisions live in dbt, where they're version-controlled, testable and documented. This separation is the core idea of ELT (as opposed to the older ETL pattern).

## Data quality problems found and solved

The raw CSVs were intentionally messy. Each problem was identified by profiling the bronze data before writing any cleaning logic, then handled explicitly in the silver layer:

- **Mixed date formats** across the same column: `DD/MM/YYYY`, `DD-MM-YYYY`, `DD.MM.YYYY`, `YYYY-MM-DD`, 2-digit years, and dates with leading invisible/whitespace characters. Each row's format is detected with a regex before conversion, rather than trying formats sequentially (which can silently produce wrong dates).
- **French-style numbers**: thousands separators as spaces (`444 000,00`), comma decimals, plain dot decimals, and values corrupted with invisible/non-printable characters. Cleaned by stripping everything except digits and separators, then normalizing the decimal mark.
- **Missing values** encoded as `-` instead of being left empty (postal codes, emails), converted to real `NULL`s rather than treated as valid text.
- **Whitespace and duplicate lookup rows** (e.g. `"En cours"` vs `"  En cours  "` for the same code), fixed with `TRIM` + deduplication before loading lookup values as dbt seeds.
- **Duplicate records**: ~2,000 exact duplicate loan rows, detected with `ROW_NUMBER() OVER (PARTITION BY id ...)` and routed to a rejects table rather than silently dropped or silently kept.

Every silver model follows the same pattern: a `*_prepared` (ephemeral) model cleans the data and flags a `reject_reason`; a clean model keeps valid rows; a `*_rejects` model keeps everything that failed validation, with the reason. Nothing is ever silently discarded.

## Repository structure

```
ipret-data-warehouse/
├── README.md
├── snowflake/
│   └── create_bronze.sql          #database + schema + bronze table creation script
├── talend/
│   └── (screenshots only — job exports are not committed; see note below)
├── ipret/                          #dbt project
│   ├── models/
│   │   ├── bronze/sources.yml      #declares the 9 raw Talend-loaded tables
│   │   ├── silver/                 #cleaning models + rejects tables
│   │   └── gold/                   #star schema: fact + dimensions
│   ├── seeds/                      #clean, hand-maintained lookup CSVs
│   ├── snapshots/                  #SCD Type 2 history (pret_snapshot)
│   ├── macros/
│   └── dbt_project.yml
└── docs/
    └── (lineage graph & pipeline screenshots)
```

**Note on Talend exports:** the Talend job export (XML) is not included in this repository, since it would contain connection details. The project structure and logic are documented via screenshots and the description below instead.

## Talend jobs

- One job per bronze table (9 total), each: `tFileInputDelimited` (reads a CSV with `|` delimiter, all columns typed as `String`) → `tSnowflakeOutput` (truncates and reloads the matching bronze table).
- Shared Snowflake connection and file paths managed through a single context group (`ipret_ctx`), so credentials and paths are never hardcoded per job.
- A `master_ingestion` job runs all 9 jobs in a fixed dependency order (lookups → borrowers → loans → repayments) using `OnSubjobOk` triggers, so a failure stops the chain instead of partially loading data.
- Exported as a standalone `.bat`/`.sh` launcher, runnable without Talend Studio installed, which is what the live demo uses.

## dbt layers

- **Sources**: the 9 raw bronze tables, declared once in `sources.yml` and referenced everywhere with `source()`.
- **Silver**: cleaned borrowers, loans and repayments, plus 6 cleaned lookup tables. Each of the 3 main tables has a paired `_rejects` table.
- **Seeds**: the 6 lookup tables, also maintained as clean CSVs inside the dbt project itself and loaded with `dbt seed`, used by the gold layer.
- **Gold** (star schema):
  - `fct_remboursement` — one row per repayment (the fact table)
  - `dim_pret` — one row per loan, enriched with readable labels
  - `dim_emprunteur` — one row per borrower, enriched with readable labels
- **Snapshots**: `pret_snapshot` tracks loan status history using dbt's `check` strategy (SCD Type 2). Verified by updating a loan's status in Snowflake and re-running `dbt snapshot`: the old version is closed (`dbt_valid_to` set) and a new current version is inserted (`dbt_valid_to` null).
- **Tests**: `unique`, `not_null`, `relationships` and `accepted_values` across all three business tables, 12 tests total, all passing.
- **Docs**: generated with `dbt docs generate` / `dbt docs serve`, producing a full lineage graph from bronze sources through silver, seeds and gold.

## Running it

**Prerequisites:** Snowflake account, Python 3.9–3.12, Talend Open Studio (optional — only needed to regenerate bronze data; the `.bat` launcher can also be used directly).

```bash
# 1. Create the bronze layer
# run snowflake/create_bronze.sql in a Snowflake worksheet

# 2. Load bronze data
# run the Talend master job's exported launcher (master_ingestion_run.bat / .sh)

# 3. Set up dbt
python -m venv dbt-env
dbt-env\Scripts\Activate.ps1        #Windows PowerShell
pip install dbt-snowflake
cd ipret
dbt debug                           #confirm the Snowflake connection

# 4. Build everything
dbt seed
dbt run
dbt test
dbt snapshot

# 5. Explore
dbt docs generate
dbt docs serve
```

Connection credentials are stored in `~/.dbt/profiles.yml`, outside the repository, and are never committed.

## dbt Cloud

The same project is connected to dbt Cloud (GitHub-linked, project subdirectory `ipret`), with a deploy job (`ipret_full_pipeline`) running `dbt seed → dbt run → dbt test → dbt snapshot` against a separate production schema. This confirms the pipeline is reproducible outside the original development machine.

## Author

Mathilde — ISTIC, EDD module (Data Warehouse — Part 1), December 2026.
