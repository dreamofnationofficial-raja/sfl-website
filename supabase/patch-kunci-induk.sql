-- Pengaman tim & pemain: kunci induk (service_role) diperlakukan seperti admin.
-- Aman dijalankan berulang. Aturan untuk sekolah & pengunjung tidak berubah.

create or replace function public.teams_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- admin, atau kunci induk (service_role: skrip pemeliharaan/pengujian di server) → tidak dibatasi
  if public.is_admin() or auth.role() = 'service_role' then return new; end if;
  if tg_op = 'INSERT' then
    new.status := 'draft'; new.status_bayar := 'belum'; new.catatan_admin := null;
    new.submitted_at := null; new.bukti_bayar_path := null;
    return new;
  end if;
  -- UPDATE oleh sekolah
  new.id := old.id; new.school_id := old.school_id; new.season := old.season;
  new.kompetisi := old.kompetisi; new.catatan_admin := old.catatan_admin; new.created_at := old.created_at;
  -- pembayaran: sekolah hanya bisa mengirim bukti (→ menunggu_cek) selama belum lunas
  if old.status_bayar = 'lunas' then
    new.status_bayar := old.status_bayar; new.bukti_bayar_path := old.bukti_bayar_path;
  elsif new.status_bayar is distinct from old.status_bayar
        and not (new.status_bayar = 'menunggu_cek' and new.bukti_bayar_path is not null) then
    new.status_bayar := old.status_bayar;
  end if;
  -- data tim terkunci selama diverifikasi / setelah disetujui
  if old.status in ('diajukan','disetujui') then
    new.kategori := old.kategori; new.kota := old.kota; new.head_coach := old.head_coach;
    new.head_coach_wa := old.head_coach_wa; new.surat_path := old.surat_path;
    new.persetujuan_ortu := old.persetujuan_ortu; new.status := old.status; new.submitted_at := old.submitted_at;
  else
    if new.status not in ('draft','diajukan') then new.status := old.status; end if;
    if new.status = 'diajukan' then
      if new.surat_path is null or not new.persetujuan_ortu then
        raise exception 'Lengkapi surat keterangan sekolah dan centang persetujuan orang tua sebelum mengajukan.';
      end if;
      if not exists (select 1 from public.players where team_id = new.id) then
        raise exception 'Tambahkan pemain sebelum mengajukan verifikasi.';
      end if;
      if (select logo_path from public.schools where id = new.school_id) is null then
        raise exception 'Upload logo sekolah dulu (bagian Profil sekolah di halaman utama portal).';
      end if;
      if exists (select 1 from public.players where team_id = new.id
                 and (foto_path is null or akta_path is null or raport_path is null or no_punggung is null)) then
        raise exception 'Masih ada pemain yang data/dokumennya belum lengkap (nomor punggung, foto, akta, rapor).';
      end if;
      new.submitted_at := now();
    end if;
  end if;
  return new;
end $$;

create or replace function public.players_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if public.is_admin() or auth.role() = 'service_role' then
    -- nomor ID card dibuat otomatis saat pemain pertama kali disetujui, contoh: SFL27-U10-0007
    if new.status = 'disetujui' and new.kode_id is null then
      select 'SFL' || right(t.season::text, 2) || '-' || replace(t.kategori, '-', '') into k
        from public.teams t where t.id = new.team_id;
      new.kode_id := k || '-' || lpad(nextval('public.player_kode_seq')::text, 4, '0');
    end if;
    return new;
  end if;
  -- oleh sekolah: status kembali "menunggu" setiap kali data diubah
  if tg_op = 'UPDATE' then
    new.id := old.id; new.team_id := old.team_id; new.kode_id := old.kode_id; new.created_at := old.created_at;
  else
    new.kode_id := null;
  end if;
  new.school_id := auth.uid(); new.status := 'menunggu'; new.catatan_admin := null;
  return new;
end $$;
