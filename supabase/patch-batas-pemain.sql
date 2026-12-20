-- Batas 100 pemain tersimpan per akun tim (menu Pemain). Aman dijalankan berulang, tidak menghapus data.

create or replace function public.anggota_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  if public.is_admin() or auth.role() = 'service_role' or auth.uid() is null then return new; end if;
  if split_part(coalesce(new.foto_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.akta_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.raport_path, auth.uid()::text), '/', 1) <> auth.uid()::text then
    raise exception 'File dokumen tidak valid.';
  end if;
  if tg_op = 'UPDATE' then new.id := old.id; new.created_at := old.created_at; end if;
  new.school_id := auth.uid();
  -- batas 100 pemain tersimpan per akun
  if new.jenis = 'pemain' and (tg_op = 'INSERT' or old.jenis <> 'pemain')
     and (select count(*) from public.anggota a where a.school_id = new.school_id and a.jenis = 'pemain' and a.id <> new.id) >= 100 then
    raise exception 'Batas 100 pemain per akun sudah tercapai. Hapus pemain lama yang sudah tidak ikut.';
  end if;
  return new;
end $$;
drop trigger if exists anggota_guard on public.anggota;
create trigger anggota_guard before insert or update on public.anggota
  for each row execute function public.anggota_guard();
