select
    e.id_emprunteur,
    e.lb_civilite_emprunteur,
    e.lb_nom_emprunteur,
    e.lb_prenom_emprunteur,
    e.dt_naissance_emprunteur,
    e.lb_email_emprunteur,
    e.cd_postal_emprunteur,
    te.lb_type_emprunteur,
    se.lb_statut_emprunteur
from {{ ref('emprunteur') }} e
left join {{ ref('seed_type_emprunteur') }} te
    on e.cd_type_emprunteur = te.cd_type_emprunteur
left join {{ ref('seed_statut_emprunteur') }} se
    on e.cd_statut_emprunteur = se.cd_statut_emprunteur