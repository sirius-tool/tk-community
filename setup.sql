-- たちこくコミュニティ用セットアップ（Supabase の SQL Editor に貼り付けて Run）

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 40),
  body text not null check (char_length(body) between 1 and 600),
  parent_id uuid references public.comments(id) on delete cascade,
  pinned boolean not null default false,
  created_at timestamptz not null default now()
);
create index on public.comments (parent_id);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 100),
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);

-- 管理パスワード置き場（ブラウザからは一切読めない）
create table public.settings (key text primary key, value text not null);
insert into public.settings values ('admin_password', 'kanri4138');

alter table public.comments enable row level security;
alter table public.announcements enable row level security;
alter table public.settings enable row level security;
revoke all on public.settings from anon, authenticated;

create policy "誰でも読める" on public.comments for select using (true);
create policy "誰でも投稿できる" on public.comments for insert with check (pinned = false);
create policy "誰でも読める" on public.announcements for select using (true);
-- 更新・削除・お知らせ作成のポリシーは作らない = 下の管理用関数だけが実行できる

-- 管理用関数（パスワードが違えば拒否。失敗時は1秒待たせて総当たりを遅くする）
create or replace function public.admin_check(pw text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from settings where key = 'admin_password' and value = pw) then return true; end if;
  perform pg_sleep(1);
  return false;
end $$;

create or replace function public.admin_pin(pw text, cid uuid, v boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not admin_check(pw) then raise exception 'denied'; end if;
  update comments set pinned = v where id = cid;
end $$;

create or replace function public.admin_delete(pw text, cid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not admin_check(pw) then raise exception 'denied'; end if;
  delete from comments where id = cid; -- 返信も連動して削除
end $$;

create or replace function public.admin_announce(pw text, t text, b text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not admin_check(pw) then raise exception 'denied'; end if;
  insert into announcements (title, body) values (t, b);
end $$;

create or replace function public.admin_del_announce(pw text, aid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not admin_check(pw) then raise exception 'denied'; end if;
  delete from announcements where id = aid;
end $$;

-- リアルタイム配信を有効化
alter publication supabase_realtime add table public.comments, public.announcements;
