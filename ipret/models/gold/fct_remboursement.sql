select
    r.id_remboursement,
    r.dt_remboursement,
    r.mt_rembourse,
    r.mt_capital_paye,
    r.mt_interet_paye,
    mr.lb_mode_remboursement,
    r.id_pret,
    p.id_emprunteur
from {{ ref('remboursement') }} r
left join {{ ref('seed_mode_remboursement') }} mr
    on r.cd_mode_remboursement = mr.cd_mode_remboursement
left join {{ ref('pret') }} p
    on r.id_pret = p.id_pret