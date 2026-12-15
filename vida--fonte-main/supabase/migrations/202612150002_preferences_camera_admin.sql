-- Extensão VidaFonte: preferências sincronizadas e metadados das medições por câmara.
-- Executar depois de 202612150001_vidafonte.sql.
alter table public.profiles
  add column if not exists accessibility_preferences jsonb not null default '{"fontSize":16,"contrast":false,"dyslexia":false}'::jsonb,
  add column if not exists notification_preferences jsonb not null default '{}'::jsonb;

alter table public.growth_measurements
  add column if not exists measurement_method text not null default 'manual',
  add column if not exists camera_estimate_cm numeric(6,2),
  add column if not exists camera_reference_cm numeric(6,2),
  add column if not exists camera_photo_path text;

alter table public.growth_measurements
  drop constraint if exists growth_measurements_method_check;
alter table public.growth_measurements
  add constraint growth_measurements_method_check
  check (measurement_method in ('manual','camera_reference_2d'));


-- Fotografias da medição: bucket privado; cada encarregado só pode gerir a sua pasta.
insert into storage.buckets (id,name,public)
values ('measurement-photos','measurement-photos',false)
on conflict (id) do nothing;

drop policy if exists "guardian_upload_measurement_photos" on storage.objects;
create policy "guardian_upload_measurement_photos" on storage.objects
for insert to authenticated with check (
  bucket_id='measurement-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "guardian_read_measurement_photos" on storage.objects;
create policy "guardian_read_measurement_photos" on storage.objects
for select to authenticated using (
  bucket_id='measurement-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "guardian_delete_measurement_photos" on storage.objects;
create policy "guardian_delete_measurement_photos" on storage.objects
for delete to authenticated using (
  bucket_id='measurement-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
