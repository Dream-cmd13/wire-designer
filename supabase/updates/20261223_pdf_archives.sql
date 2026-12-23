begin;

-- 统一全格式原件归档与追溯索引表（保留现有所有数据，可重复执行）
create table if not exists public.pdf_archives (
  id uuid primary key default gen_random_uuid(),
  source text not null check (source in ('quote_request', 'ai_quote', 'ai_bom', 'internal_bom')),
  ref_id text not null,
  ref_code text not null default '',
  project_id text,
  file_index integer not null default 0 check (file_index >= 0),
  original_name text not null,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  size_bytes bigint not null check (size_bytes > 0),
  mime_type text not null default 'application/pdf',
  uploader_user_id uuid references auth.users(id) on delete set null,
  uploader_name text not null default '',
  uploader_email text not null default '',
  uploader_phone text not null default '',
  uploader_company text not null default '',
  uploader_role text not null default '',
  submitted_at timestamptz not null,
  storage_provider text not null default 'supabase' check (storage_provider in ('supabase', 'gdrive', 'local_server')),
  supabase_bucket text,
  supabase_path text,
  external_file_id text,
  external_path text,
  archive_status text not null default 'pending' check (archive_status in ('pending', 'archived', 'failed')),
  attempts integer not null default 0,
  archived_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source, ref_id, file_index)
);

alter table public.pdf_archives add column if not exists attempts integer not null default 0;

create index if not exists pdf_archives_sha256_idx on public.pdf_archives (sha256);
create index if not exists pdf_archives_submitted_idx on public.pdf_archives (submitted_at desc, id);
drop index if exists public.pdf_archives_status_idx;
create index if not exists pdf_archives_status_idx on public.pdf_archives (source, archive_status, attempts, submitted_at);
create index if not exists pdf_archives_ref_code_idx on public.pdf_archives (ref_code) where ref_code <> '';

alter table public.pdf_archives enable row level security;
revoke all on public.pdf_archives from public, anon, authenticated;
grant select on public.pdf_archives to authenticated;
grant select, insert, update on public.pdf_archives to service_role;

drop policy if exists "staff or owner read pdf archives" on public.pdf_archives;
create policy "staff or owner read pdf archives" on public.pdf_archives
for select to authenticated
using (
  not (select public.password_change_required())
  and (
    (select public.can_handle_quote_requests())
    or uploader_user_id = (select auth.uid())
  )
);

-- 公开询价提交完成后，原子登记其中的全格式原件元数据（保留追溯记录，不依赖外部网盘可用性）
create or replace function public.register_quote_request_pdf_archives() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.submitted_at is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.submitted_at is not null then
    return new;
  end if;

  insert into public.pdf_archives (
    source, ref_id, ref_code, file_index, original_name, sha256, size_bytes, mime_type,
    uploader_name, uploader_email, uploader_phone, uploader_company, uploader_role,
    submitted_at, storage_provider, supabase_bucket, supabase_path, archive_status
  )
  select
    'quote_request',
    new.id::text,
    new.receipt,
    (file.position - 1)::integer,
    file.entry->>'name',
    file.entry->>'sha256',
    (file.entry->>'size')::bigint,
    case
      when lower(coalesce(file.entry->>'name', '')) like '%.pdf' then 'application/pdf'
      when lower(coalesce(file.entry->>'name', '')) like '%.jpg' or lower(coalesce(file.entry->>'name', '')) like '%.jpeg' then 'image/jpeg'
      when lower(coalesce(file.entry->>'name', '')) like '%.png' then 'image/png'
      when lower(coalesce(file.entry->>'name', '')) like '%.dwg' then 'application/acad'
      when lower(coalesce(file.entry->>'name', '')) like '%.dxf' then 'application/dxf'
      else 'application/octet-stream'
    end,
    coalesce(new.payload->>'name', ''),
    coalesce(new.payload->>'email', ''),
    coalesce(new.payload->>'phone', ''),
    coalesce(new.payload->>'company', ''),
    'visitor',
    new.submitted_at,
    'supabase',
    'quote-request-files',
    new.id::text || '/' || (file.position - 1)::text,
    'pending'
  from jsonb_array_elements(coalesce(new.payload->'files', '[]'::jsonb)) with ordinality as file(entry, position)
  where lower(coalesce(file.entry->>'name', '')) ~ '\.(pdf|dwg|dxf|jpg|jpeg|png)$'
    and coalesce(file.entry->>'sha256', '') ~ '^[0-9a-f]{64}$'
    and coalesce((file.entry->>'size')::bigint, 0) > 0
  on conflict (source, ref_id, file_index) do nothing;

  return new;
end;
$$;

revoke all on function public.register_quote_request_pdf_archives() from public, anon, authenticated;

drop trigger if exists quote_requests_register_pdf_archives on public.quote_requests;
create trigger quote_requests_register_pdf_archives
after insert or update of submitted_at on public.quote_requests
for each row execute function public.register_quote_request_pdf_archives();

-- 幂等回填已提交的历史公开询价原件记录（保留既有数据，不修改 quote_requests 或 Storage 文件）
insert into public.pdf_archives (
  source, ref_id, ref_code, file_index, original_name, sha256, size_bytes, mime_type,
  uploader_name, uploader_email, uploader_phone, uploader_company, uploader_role,
  submitted_at, storage_provider, supabase_bucket, supabase_path, archive_status
)
select
  'quote_request',
  q.id::text,
  q.receipt,
  (file.position - 1)::integer,
  file.entry->>'name',
  file.entry->>'sha256',
  (file.entry->>'size')::bigint,
  case
    when lower(coalesce(file.entry->>'name', '')) like '%.pdf' then 'application/pdf'
    when lower(coalesce(file.entry->>'name', '')) like '%.jpg' or lower(coalesce(file.entry->>'name', '')) like '%.jpeg' then 'image/jpeg'
    when lower(coalesce(file.entry->>'name', '')) like '%.png' then 'image/png'
    when lower(coalesce(file.entry->>'name', '')) like '%.dwg' then 'application/acad'
    when lower(coalesce(file.entry->>'name', '')) like '%.dxf' then 'application/dxf'
    else 'application/octet-stream'
  end,
  coalesce(q.payload->>'name', ''),
  coalesce(q.payload->>'email', ''),
  coalesce(q.payload->>'phone', ''),
  coalesce(q.payload->>'company', ''),
  'visitor',
  q.submitted_at,
  'supabase',
  'quote-request-files',
  q.id::text || '/' || (file.position - 1)::text,
  'pending'
from public.quote_requests q
cross join lateral jsonb_array_elements(coalesce(q.payload->'files', '[]'::jsonb)) with ordinality as file(entry, position)
where q.submitted_at is not null
  and lower(coalesce(file.entry->>'name', '')) ~ '\.(pdf|dwg|dxf|jpg|jpeg|png)$'
  and coalesce(file.entry->>'sha256', '') ~ '^[0-9a-f]{64}$'
  and coalesce((file.entry->>'size')::bigint, 0) > 0
on conflict (source, ref_id, file_index) do nothing;

commit;
