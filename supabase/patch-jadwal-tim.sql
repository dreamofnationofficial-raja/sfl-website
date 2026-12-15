-- Patch: Jadwal & hasil di akun tim. Aman dijalankan berulang; hanya membuat fungsi baca.

-- =====================================================================
-- JADWAL & HASIL TIM SAYA (akun tim): kompetisi yang diikuti tim sekolah yang login,
-- termasuk yang belum ditampilkan di website. Nama pemain lawan disingkat; pemain sendiri lengkap.
-- =====================================================================
create or replace function public.tim_laga(p_season int default 2027) returns jsonb
language sql stable security definer set search_path = public as $$
  with saya as (select id from public.teams where school_id = auth.uid() and season = p_season),
  ev as (select e.* from public.events e where e.season = p_season
         and exists (select 1 from public.event_teams et where et.event_id = e.id and et.team_id in (select id from saya)))
  select jsonb_build_object(
    'saya', coalesce((select jsonb_agg(id) from saya), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object(
        'id', e.id, 'kompetisi', e.kompetisi, 'kota', e.kota, 'kategori', e.kategori, 'venue', e.venue,
        'tgl_hari1', e.tgl_hari1, 'tgl_hari2', e.tgl_hari2, 'jumlah_grup', e.jumlah_grup,
        'ukuran_gugur', e.ukuran_gugur, 'status', e.status)) from ev e), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'event_id', et.event_id, 'team_id', et.team_id, 'nama', s.nama, 'logo', s.logo_path, 'grup', et.grup,
        'seed', et.seed, 'peringkat_manual', et.peringkat_manual))
      from public.event_teams et join ev on ev.id = et.event_id
      join public.teams t on t.id = et.team_id join public.schools s on s.id = t.school_id), '[]'::jsonb),
    'matches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'event_id', m.event_id, 'kode', m.kode, 'no_laga', m.no_laga, 'fase', m.fase, 'grup', m.grup,
        'ronde', m.ronde, 'posisi', m.posisi, 'hari', m.hari, 'jam', m.jam, 'lapangan', m.lapangan,
        'home_team_id', m.home_team_id, 'away_team_id', m.away_team_id, 'home_label', m.home_label, 'away_label', m.away_label,
        'skor_home', m.skor_home, 'skor_away', m.skor_away, 'status', m.status,
        'glad_pemenang', m.glad_pemenang, 'glad_fase', m.glad_fase, 'glad_detik', m.glad_detik, 'glad_no', m.glad_no,
        'pen_home', m.pen_home, 'pen_away', m.pen_away) order by m.hari, m.jam, m.no_laga)
      from public.matches m join ev on ev.id = m.event_id), '[]'::jsonb),
    'goals', coalesce((select jsonb_agg(jsonb_build_object(
        'match_id', g.match_id, 'team_id', g.team_id, 'jenis', g.jenis, 'no', g.no_punggung, 'menit', g.menit, 'player_id', g.player_id,
        'nama', case when g.team_id in (select id from saya) then p.nama else public.nama_publik(p.nama) end) order by g.menit nulls last, g.created_at)
      from public.goals g join public.matches m on m.id = g.match_id join ev on ev.id = m.event_id
      left join public.players p on p.id = g.player_id), '[]'::jsonb),
    'kartu', coalesce((select jsonb_agg(jsonb_build_object(
        'match_id', k.match_id, 'team_id', k.team_id, 'jenis', k.jenis, 'no', k.no_punggung, 'menit', k.menit, 'nama', p.nama))
      from public.kartu k join public.matches m on m.id = k.match_id join ev on ev.id = m.event_id
      left join public.players p on p.id = k.player_id where k.team_id in (select id from saya)), '[]'::jsonb),
    'waktu', now());
$$;
revoke all on function public.tim_laga(int) from public, anon;
grant execute on function public.tim_laga(int) to authenticated;
