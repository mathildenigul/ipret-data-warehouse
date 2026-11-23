{{ config(materialized='ephemeral') }}

with step1 as (

    select
        try_to_number(trim(id_pret))                              as id_pret,
        regexp_replace(dt_pret, '[^0-9/.-]', '')                  as dt_clean,
        replace(regexp_replace(mt_pret, '[^0-9,.]', ''), ',', '.')          as mt_clean,
        try_to_number(trim(nb_duree_remboursement))               as nb_duree_remboursement,
        replace(regexp_replace(tx_interet_pret, '[^0-9,.]', ''), ',', '.')  as tx_clean,
        nullif(trim(cd_type_pret), '')                            as cd_type_pret,
        try_to_number(trim(id_emprunteur))                        as id_emprunteur,
        nullif(trim(cd_statut_pret), '')                          as cd_statut_pret,
        nullif(trim(cd_periodicite_remboursement), '')            as cd_periodicite_remboursement
    from {{ source('bronze', 'tb_pret') }}

),

step2 as (

    select
        id_pret,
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
        end                                       as dt_pret,
        try_to_number(mt_clean, 18, 2)            as mt_pret,
        nb_duree_remboursement,
        try_to_number(tx_clean, 8, 4)             as tx_interet_pret,
        cd_type_pret,
        id_emprunteur,
        cd_statut_pret,
        cd_periodicite_remboursement
    from step1

),

numbered as (

    select
        *,
        row_number() over (
            partition by id_pret
            order by dt_pret, mt_pret, id_emprunteur
        ) as rn
    from step2

)

select
    id_pret,
    dt_pret,
    mt_pret,
    nb_duree_remboursement,
    tx_interet_pret,
    cd_type_pret,
    id_emprunteur,
    cd_statut_pret,
    cd_periodicite_remboursement,
    case
        when id_pret is null                 then 'ID prêt invalide'
        when rn > 1                          then 'Doublon sur ID'
        when dt_pret is null                 then 'Date de prêt illisible'
        when dt_pret > current_date()
          or dt_pret < '1990-01-01'::date    then 'Date de prêt incohérente'
        when mt_pret is null or mt_pret <= 0 then 'Montant invalide'
        when nb_duree_remboursement is null
          or nb_duree_remboursement <= 0     then 'Durée invalide'
        when tx_interet_pret is null         then 'Taux illisible'
        when id_emprunteur is null           then 'ID emprunteur invalide'
    end as reject_reason
from numbered