{{ config(materialized='ephemeral') }}

with step1 as (

    select
        try_to_number(trim(id_remboursement))                                  as id_remboursement,
        regexp_replace(dt_remboursement, '[^0-9/.-]', '')                     as dt_clean,
        replace(regexp_replace(mt_rembourse, '[^0-9,.]', ''), ',', '.')                as mt_clean,
        replace(regexp_replace(mt_capital_paye, '[^0-9,.]', ''), ',', '.')             as capital_clean,
        replace(regexp_replace(mt_interet_paye, '[^0-9,.]', ''), ',', '.')             as interet_clean,
        nullif(trim(cd_mode_remboursement), '')                               as cd_mode_remboursement,
        try_to_number(trim(id_pret))                                          as id_pret
    from {{ source('bronze', 'tb_remboursement') }}

),

step2 as (

    select
        id_remboursement,
        case
            when regexp_like(dt_clean, '[0-9]{2}/[0-9]{2}/[0-9]{4}')
                then try_to_date(dt_clean, 'DD/MM/YYYY')
            when regexp_like(dt_clean, '[0-9]{2}-[0-9]{2}-[0-9]{4}')
                then try_to_date(dt_clean, 'DD-MM-YYYY')
            when regexp_like(dt_clean, '[0-9]{2}[.][0-9]{2}[.][0-9]{4}')
                then try_to_date(dt_clean, 'DD.MM.YYYY')
            when regexp_like(dt_clean, '[0-9]{4}-[0-9]{2}-[0-9]{2}')
                then try_to_date(dt_clean, 'YYYY-MM-DD')
            when regexp_like(dt_clean, '[0-9]{2}/[0-9]{2}/[0-9]{2}')
                then try_to_date(substr(dt_clean, 1, 6) || '20' || substr(dt_clean, 7, 2), 'DD/MM/YYYY')
        end                                           as dt_remboursement,
        try_to_number(mt_clean, 18, 2)                as mt_rembourse,
        try_to_number(capital_clean, 18, 2)           as mt_capital_paye,
        try_to_number(interet_clean, 18, 2)           as mt_interet_paye,
        cd_mode_remboursement,
        id_pret
    from step1

),

numbered as (

    select
        *,
        row_number() over (
            partition by id_remboursement
            order by dt_remboursement, mt_rembourse
        ) as rn
    from step2

)

select
    id_remboursement,
    dt_remboursement,
    mt_rembourse,
    mt_capital_paye,
    mt_interet_paye,
    cd_mode_remboursement,
    id_pret,
    case
        when id_remboursement is null          then 'ID remboursement invalide'
        when rn > 1                            then 'Doublon sur ID'
        when dt_remboursement is null          then 'Date de remboursement illisible'
        when dt_remboursement > current_date()
          or dt_remboursement < '1990-01-01'::date then 'Date de remboursement incohérente'
        when mt_rembourse is null or mt_rembourse <= 0  then 'Montant remboursé invalide'
        when mt_capital_paye is null or mt_capital_paye < 0 then 'Montant capital invalide'
        when mt_interet_paye is null or mt_interet_paye < 0 then 'Montant intérêt invalide'
        when id_pret is null                   then 'ID prêt invalide'
    end as reject_reason
from numbered