-- dev 판(KNIT_DEV)이 쓰는 테이블. 상용판의 projects와 모양은 같고, 데이터만 따로 둔다
-- (dev에서 만든 원형 차트·글 설명 파트가 상용판으로 내려가지 않게). SQL Editor에서 한 번 실행한다.

create table if not exists public.dev_projects (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  data jsonb not null,
  deleted boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists dev_projects_user_updated on public.dev_projects (user_id, updated_at);

-- 서버 시각으로 고친 때를 적는다 (다른 기기에서 '이 시각 이후 바뀐 것'만 받아 가게)
create or replace function public.dev_projects_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists dev_projects_touch on public.dev_projects;
create trigger dev_projects_touch before insert or update on public.dev_projects
for each row execute function public.dev_projects_touch();

-- 자기 작품만 보고 쓸 수 있다
alter table public.dev_projects enable row level security;

drop policy if exists "dev_projects: own select" on public.dev_projects;
drop policy if exists "dev_projects: own insert" on public.dev_projects;
drop policy if exists "dev_projects: own update" on public.dev_projects;
drop policy if exists "dev_projects: own delete" on public.dev_projects;

create policy "dev_projects: own select" on public.dev_projects
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "dev_projects: own insert" on public.dev_projects
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "dev_projects: own update" on public.dev_projects
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "dev_projects: own delete" on public.dev_projects
  for delete to authenticated using ((select auth.uid()) = user_id);
