-- Hộp thư riêng cho web "Chúc mừng bồ iu" (Supabase)
-- Chạy cả tệp này một lần trong SQL Editor. Khách chỉ gửi được thư, không đọc được thư nào.
-- Chỉ tài khoản có tên trong bảng chu_nha mới xem, ẩn, xóa được.

create table if not exists public.chu_nha (uid uuid primary key references auth.users(id) on delete cascade);
create table if not exists public.thu (
  id uuid primary key default gen_random_uuid(),
  luc timestamptz not null default now(),
  ten text not null check (char_length(btrim(ten)) between 1 and 60),
  loi text not null check (char_length(btrim(loi)) between 1 and 1500),
  giay text not null default 'kem' check (giay in ('kem', 'hồng', 'xanh', 'lá')),
  da_doc boolean not null default false,
  an boolean not null default false
);
create index if not exists thu_luc on public.thu (luc desc);

alter table public.chu_nha enable row level security;
alter table public.thu enable row level security;
revoke all on public.chu_nha from anon, authenticated;
revoke all on public.thu from anon, authenticated;

create or replace function public.la_chu() returns boolean
language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.chu_nha c where c.uid = auth.uid()) $$;
revoke all on function public.la_chu() from public;
grant execute on function public.la_chu() to anon, authenticated;

-- Khách chỉ được điền tên, lời chúc, màu giấy
grant insert (ten, loi, giay) on public.thu to anon, authenticated;
grant select, delete on public.thu to authenticated;
grant update (da_doc, an) on public.thu to authenticated;

drop policy if exists khach_gui on public.thu;
drop policy if exists chu_xem on public.thu;
drop policy if exists chu_sua on public.thu;
drop policy if exists chu_xoa on public.thu;
create policy khach_gui on public.thu for insert to anon, authenticated with check (true);
create policy chu_xem on public.thu for select to authenticated using (public.la_chu());
create policy chu_sua on public.thu for update to authenticated using (public.la_chu()) with check (public.la_chu());
create policy chu_xoa on public.thu for delete to authenticated using (public.la_chu());

-- Chặn spam: cả trang tối đa 20 thư mỗi phút
create or replace function public.chan_spam() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.thu where luc > now() - interval '1 minute') >= 20 then
    raise exception 'Nhiều thư quá, thử lại sau 1 phút';
  end if;
  return new;
end $$;
revoke all on function public.chan_spam() from public, anon, authenticated;
drop trigger if exists chan_spam on public.thu;
create trigger chan_spam before insert on public.thu for each row execute function public.chan_spam();

-- Bước cuối: tạo tài khoản của bồ ở Authentication > Users > Add user, rồi thay mail và chạy dòng dưới
-- insert into public.chu_nha (uid) select id from auth.users where email = 'mail-cua-bo@example.com';
