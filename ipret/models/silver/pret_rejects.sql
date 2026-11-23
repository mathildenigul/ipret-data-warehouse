select *
from {{ ref('pret_prepared') }}
where reject_reason is not null