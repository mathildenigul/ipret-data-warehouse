select *
from {{ ref('remboursement_prepared') }}
where reject_reason is not null