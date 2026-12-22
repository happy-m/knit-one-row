-- 가입 확인을 7일 안에 마치지 않은 계정을 매일 지운다 (개인정보 처리방침 제2조제2항).
-- SQL Editor에서 한 번 실행한다. 같은 이름으로 다시 실행하면 일정만 바뀐다
create extension if not exists pg_cron;

select cron.schedule(
  'delete-unconfirmed-users',
  '0 18 * * *', -- 매일 18:00 UTC = 한국 새벽 3시
  $$delete from auth.users where email_confirmed_at is null and created_at < now() - interval '7 days'$$
);
