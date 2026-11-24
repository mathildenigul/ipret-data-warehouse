select
    p.id_pret,
    p.dt_pret,
    p.mt_pret,
    p.nb_duree_remboursement,
    p.tx_interet_pret,
    p.id_emprunteur,
    tp.lb_type_pret,
    sp.lb_statut_pret,
    pr.lb_periodicite_remboursement
from {{ ref('pret') }} p
left join {{ ref('seed_type_pret') }} tp
    on p.cd_type_pret = tp.cd_type_pret
left join {{ ref('seed_statut_pret') }} sp
    on p.cd_statut_pret = sp.cd_statut_pret
left join {{ ref('seed_periodicite_remboursement') }} pr
    on p.cd_periodicite_remboursement = pr.cd_periodicite_remboursement