{% snapshot pret_snapshot %}

{{
    config(
        target_schema='snapshots',
        unique_key='id_pret',
        strategy='check',
        check_cols=['cd_statut_pret', 'mt_pret', 'nb_duree_remboursement']
    )
}}

select
    id_pret,
    dt_pret,
    mt_pret,
    nb_duree_remboursement,
    tx_interet_pret,
    cd_type_pret,
    id_emprunteur,
    cd_statut_pret,
    cd_periodicite_remboursement
from {{ ref('pret') }}

{% endsnapshot %}