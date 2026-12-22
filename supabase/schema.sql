-- 뜨개한단 서버 저장소 (Supabase). 대시보드 SQL Editor에서 한 번 실행한다.
-- 사람(계정)은 Supabase가 auth.users에서 관리한다. 여기에는 작품만 둔다.
-- 작품 하나 = 한 줄: 앱이 쓰는 작품 JSON(파트·진행 포함)을 그대로 data에 넣는다.
-- 도안 PDF·사진은 아직 올리지 않는다 (폰 안에만 있다).

create table if not exists public.projects (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  data jsonb not null,
  deleted boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists projects_user_updated on public.projects (user_id, updated_at);

-- 서버 시각으로 고친 때를 적는다 (다른 기기에서 '이 시각 이후 바뀐 것'만 받아 가게)
create or replace function public.projects_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists projects_touch on public.projects;
create trigger projects_touch before insert or update on public.projects
for each row execute function public.projects_touch();

-- 자기 작품만 보고 쓸 수 있다
alter table public.projects enable row level security;

drop policy if exists "projects: own select" on public.projects;
drop policy if exists "projects: own insert" on public.projects;
drop policy if exists "projects: own update" on public.projects;
drop policy if exists "projects: own delete" on public.projects;

create policy "projects: own select" on public.projects
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "projects: own insert" on public.projects
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "projects: own update" on public.projects
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "projects: own delete" on public.projects
  for delete to authenticated using ((select auth.uid()) = user_id);
