alter table public.transactions add column if not exists client text not null default '';
