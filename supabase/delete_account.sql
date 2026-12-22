-- 회원 탈퇴: 로그인한 사람이 자기 계정을 지운다. 작품(projects, dev_projects)은 외래키 on delete cascade로 같이 지워진다.
-- SQL Editor에서 한 번 실행한다. 앱은 rpc('delete_my_account')로 부른다
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not signed in';
  end if;
  delete from auth.users where id = uid;
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
