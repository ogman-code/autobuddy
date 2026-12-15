-- AutoBuddy: Grundschema
--
-- Grundsätze
--  * Strecken in Metern, Beträge in der kleinsten Währungseinheit.
--  * `id` und `updated_at` vergibt das Gerät, `server_updated_at` der Server.
--  * Fremdschlüssel enthalten `user_id`. So kann niemand Daten an das Fahrzeug
--    eines anderen Nutzers hängen, selbst wenn er dessen ID kennt.
--  * Clients löschen nicht, sondern setzen `deleted_at`. Endgültig löschen
--    Kontolöschung (Kaskade) und `purge_deleted_rows`.

-- ---------------------------------------------------------------- Funktionen

create schema if not exists private;
revoke all on schema private from public;

-- Neuere Änderung gewinnt. Eine veraltete Änderung wird verworfen; der neue
-- Serverzeitstempel sorgt dafür, dass das Gerät den gültigen Stand nachlädt.
create function private.apply_sync_rules() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    if new.updated_at < old.updated_at then
      new := old;
    end if;
    new.user_id := old.user_id;
    new.created_at := old.created_at;
  end if;
  -- Eine vorgehende Geräteuhr darf spätere Änderungen nicht blockieren.
  new.updated_at := least(new.updated_at, now() + interval '5 minutes');
  new.server_updated_at := clock_timestamp();
  return new;
end $$;

create function private.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- --------------------------------------------------------------- Nutzerdaten

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (char_length(display_name) <= 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.vehicles (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  make text not null check (char_length(make) between 1 and 60),
  model text not null check (char_length(model) between 1 and 60),
  model_year integer check (model_year between 1886 and 2200),
  first_registration timestamptz,
  plate text check (char_length(plate) <= 15),
  vin text check (vin ~ '^[A-HJ-NPR-Z0-9]{17}$'),
  fuel_type text not null check (fuel_type in ('petrol', 'diesel', 'hybrid', 'phev', 'electric', 'lpg', 'cng')),
  engine text check (char_length(engine) <= 60),
  power_kw integer check (power_kw between 0 and 9999),
  purchase_date timestamptz,
  purchase_price_minor bigint check (purchase_price_minor >= 0),
  color text check (char_length(color) <= 40),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  unique (id, user_id)
);

-- Gekoppelte Sender (Bluetooth, BLE, SmartTag) zur Fahrzeugerkennung.
create table public.vehicle_devices (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  kind text not null check (kind in ('bluetooth', 'ble', 'smart_tag')),
  -- Gerätespezifischer Hash statt MAC-Adresse.
  identifier_hash text not null check (char_length(identifier_hash) <= 128),
  label text check (char_length(label) <= 80),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.mileage_records (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  reading_m bigint not null check (reading_m between 0 and 10000000000),
  recorded_at timestamptz not null,
  source text not null check (source in ('manual', 'ocr', 'gps', 'obd', 'manufacturer')),
  previous_estimate_m bigint,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

-- Korrekturprotokoll. Schreibt nur der Trigger, in derselben Transaktion wie
-- die Ablesung.
create table public.mileage_corrections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  mileage_record_id uuid not null unique,
  estimate_before_m bigint not null,
  reading_m bigint not null,
  difference_m bigint generated always as (reading_m - estimate_before_m) stored,
  created_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade,
  foreign key (mileage_record_id, user_id) references public.mileage_records (id, user_id) on delete cascade
);

create table public.trips (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid,
  suggested_vehicle_id uuid,
  started_at timestamptz not null,
  ended_at timestamptz not null,
  distance_m bigint not null check (distance_m between 0 and 10000000),
  start_label text check (char_length(start_label) <= 120),
  end_label text check (char_length(end_label) <= 120),
  category text not null check (category in ('private', 'business', 'commute', 'other')),
  source text not null check (source in ('manual', 'ocr', 'gps', 'obd', 'manufacturer')),
  status text not null check (status in ('pending', 'confirmed', 'rejected')),
  rejection_reason text check (rejection_reason in ('otherVehicle', 'publicTransport', 'ignored')),
  note text check (char_length(note) <= 500),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  unique (id, user_id),
  check (ended_at > started_at),
  -- Nur zugeordnete Fahrten dürfen zählen.
  check (status <> 'confirmed' or vehicle_id is not null),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade,
  foreign key (suggested_vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

-- Streckenverläufe. Die App lädt sie derzeit nicht hoch; die Tabelle ist für
-- eine ausdrücklich eingewilligte Cloud-Sicherung vorgesehen.
create table public.trip_points (
  trip_id uuid not null,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  seq integer not null check (seq >= 0),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m real,
  speed_mps real,
  recorded_at timestamptz not null,
  primary key (trip_id, seq),
  foreign key (trip_id, user_id) references public.trips (id, user_id) on delete cascade
);

create table public.maintenance_tasks (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  type text not null check (char_length(type) <= 40),
  title text check (char_length(title) <= 60),
  interval_months integer check (interval_months between 1 and 999),
  interval_m bigint check (interval_m > 0),
  fixed_due_date timestamptz,
  last_done_at timestamptz,
  last_done_m bigint check (last_done_m >= 0),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.maintenance_records (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  task_id uuid,
  type text not null check (char_length(type) <= 40),
  title text check (char_length(title) <= 60),
  done_at timestamptz not null,
  odometer_m bigint check (odometer_m >= 0),
  note text check (char_length(note) <= 300),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade,
  foreign key (task_id, user_id) references public.maintenance_tasks (id, user_id) on delete cascade
);

create table public.expenses (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  category text not null check (category in (
    'fuel', 'charging', 'insurance', 'tax', 'repair', 'inspection', 'parts', 'tyres',
    'tuv', 'parking', 'toll', 'wash', 'financing', 'leasing', 'other')),
  amount_minor bigint not null check (amount_minor between 0 and 100000000000),
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  occurred_at timestamptz not null,
  recurrence text not null default 'none' check (recurrence in ('none', 'monthly', 'quarterly', 'yearly')),
  recurrence_end timestamptz,
  note text check (char_length(note) <= 300),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.fuel_logs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  expense_id uuid not null unique,
  filled_at timestamptz not null,
  quantity_milli bigint not null check (quantity_milli > 0),
  unit text not null check (unit in ('l', 'kg')),
  is_full boolean not null,
  odometer_m bigint check (odometer_m >= 0),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade,
  foreign key (expense_id, user_id) references public.expenses (id, user_id) on delete cascade
);

create table public.charging_logs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  expense_id uuid not null unique,
  charged_at timestamptz not null,
  energy_wh bigint not null check (energy_wh > 0),
  is_full boolean not null,
  odometer_m bigint check (odometer_m >= 0),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade,
  foreign key (expense_id, user_id) references public.expenses (id, user_id) on delete cascade
);

create table public.consent_records (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind text not null check (char_length(kind) <= 60),
  granted boolean not null,
  policy_version text not null check (char_length(policy_version) <= 60),
  decided_at timestamptz not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now()
);

-- ------------------------------------ Vorbereitet für spätere Entwicklungsphasen

create table public.documents (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  category text not null check (category in (
    'registration', 'title', 'insurance', 'inspection', 'invoice', 'purchase', 'service_book', 'warranty', 'other')),
  title text not null check (char_length(title) between 1 and 120),
  -- `<user_id>/<dokument>` im privaten Bucket `documents`.
  storage_path text not null unique,
  mime_type text not null check (mime_type in ('application/pdf', 'image/jpeg', 'image/png', 'image/heic')),
  size_bytes bigint not null check (size_bytes between 1 and 20971520),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  check (split_part(storage_path, '/', 1) = user_id::text),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.reminders (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid,
  title text not null check (char_length(title) between 1 and 120),
  remind_at timestamptz not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.parking_locations (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  parked_at timestamptz not null,
  ticket_expires_at timestamptz,
  note text check (char_length(note) <= 300),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.obd_devices (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  identifier_hash text not null check (char_length(identifier_hash) <= 128),
  label text check (char_length(label) <= 80),
  supported_pids text[] not null default '{}',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.notification_settings (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  tuv boolean not null default true,
  maintenance boolean not null default true,
  payments boolean not null default true,
  pending_trips boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_settings (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  language text check (language in ('de', 'en', 'tr', 'fr', 'it', 'es')),
  units text not null default 'km' check (units in ('km', 'mi')),
  currency text not null default 'EUR' check (currency ~ '^[A-Z]{3}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Schreibt ausschließlich der RevenueCat-Webhook mit service_role.
create table public.subscriptions (
  user_id uuid primary key references auth.users (id) on delete cascade,
  entitlement text not null default 'premium',
  status text not null check (status in ('active', 'in_grace_period', 'expired', 'revoked')),
  store text check (store in ('app_store', 'play_store')),
  product_id text,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- OAuth-Tokens der Hersteller gehören nicht hierher, sondern in den Vault.
create table public.vehicle_integrations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  vehicle_id uuid not null,
  provider text not null check (char_length(provider) <= 40),
  status text not null check (status in ('connected', 'expired', 'revoked')),
  last_sync_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  vehicle_id uuid,
  title text check (char_length(title) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (vehicle_id, user_id) references public.vehicles (id, user_id) on delete cascade
);

create table public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  conversation_id uuid not null,
  role text not null check (role in ('user', 'assistant')),
  content text not null check (char_length(content) <= 20000),
  created_at timestamptz not null default now(),
  foreign key (conversation_id, user_id) references public.ai_conversations (id, user_id) on delete cascade
);

create table public.ai_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  period date not null,
  requests integer not null default 0 check (requests >= 0),
  input_tokens bigint not null default 0,
  output_tokens bigint not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, period)
);

-- -------------------------------------------------------------------- Trigger

do $$
declare t text;
begin
  foreach t in array array[
    'vehicles', 'vehicle_devices', 'mileage_records', 'trips', 'maintenance_tasks',
    'maintenance_records', 'expenses', 'fuel_logs', 'charging_logs', 'documents',
    'reminders', 'parking_locations', 'obd_devices'
  ] loop
    execute format(
      'create trigger sync_rules before insert or update on public.%I
       for each row execute function private.apply_sync_rules()', t);
  end loop;
  foreach t in array array[
    'vehicles', 'vehicle_devices', 'mileage_records', 'trips', 'maintenance_tasks',
    'maintenance_records', 'expenses', 'fuel_logs', 'charging_logs', 'documents',
    'reminders', 'parking_locations', 'obd_devices', 'consent_records'
  ] loop
    execute format('create index on public.%I (user_id, server_updated_at, id)', t);
  end loop;
  foreach t in array array[
    'vehicle_devices', 'mileage_records', 'mileage_corrections', 'trips', 'maintenance_tasks',
    'maintenance_records', 'expenses', 'fuel_logs', 'charging_logs', 'documents', 'reminders',
    'parking_locations', 'obd_devices', 'vehicle_integrations', 'ai_conversations'
  ] loop
    execute format('create index on public.%I (vehicle_id)', t);
  end loop;
  foreach t in array array[
    'profiles', 'notification_settings', 'user_settings', 'subscriptions',
    'vehicle_integrations', 'ai_conversations', 'ai_usage'
  ] loop
    execute format(
      'create trigger touch before update on public.%I
       for each row execute function private.touch_updated_at()', t);
  end loop;
end $$;

create index on public.ai_messages (conversation_id, created_at);
create index on public.maintenance_records (task_id);

-- Einwilligungen sind Nachweise: Erneutes Hochladen ändert nichts.
create function private.freeze_consent() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    return old;
  end if;
  new.server_updated_at := clock_timestamp();
  return new;
end $$;

create trigger freeze_consent before insert or update on public.consent_records
  for each row execute function private.freeze_consent();

create function private.log_mileage_correction() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.previous_estimate_m is not null and new.previous_estimate_m <> new.reading_m then
    insert into public.mileage_corrections
      (user_id, vehicle_id, mileage_record_id, estimate_before_m, reading_m)
    values (new.user_id, new.vehicle_id, new.id, new.previous_estimate_m, new.reading_m)
    on conflict (mileage_record_id) do nothing;
  end if;
  return new;
end $$;

create trigger log_correction after insert on public.mileage_records
  for each row execute function private.log_mileage_correction();

create function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- --------------------------------------------------------- Rechte und Policies

revoke all on all tables in schema public from anon, authenticated;

do $$
declare t text;
begin
  -- Für alle Tabellen: RLS an, eigene Zeilen lesen.
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format(
      'create policy "eigene lesen" on public.%I for select to authenticated
       using ((select auth.uid()) = %I)', t, case when t = 'profiles' then 'id' else 'user_id' end);
  end loop;

  -- Vom Client beschreibbar. Nicht in dieser Liste und damit nur lesbar:
  -- subscriptions, ai_*, vehicle_integrations, mileage_corrections.
  foreach t in array array[
    'vehicles', 'vehicle_devices', 'mileage_records', 'trips', 'trip_points',
    'maintenance_tasks', 'maintenance_records', 'expenses', 'fuel_logs', 'charging_logs',
    'documents', 'reminders', 'parking_locations', 'obd_devices', 'consent_records',
    'notification_settings', 'user_settings'
  ] loop
    execute format('grant insert, update on public.%I to authenticated', t);
    execute format(
      'create policy "eigene anlegen" on public.%I for insert to authenticated
       with check ((select auth.uid()) = user_id)', t);
    execute format(
      'create policy "eigene ändern" on public.%I for update to authenticated
       using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)', t);
  end loop;
end $$;

grant update (display_name) on public.profiles to authenticated;
create policy "eigenes ändern" on public.profiles for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- Standortverlauf und Chatverläufe dürfen Nutzer jederzeit endgültig löschen.
grant delete on public.trip_points, public.ai_conversations, public.parking_locations to authenticated;
create policy "eigene löschen" on public.trip_points for delete to authenticated
  using ((select auth.uid()) = user_id);
create policy "eigene löschen" on public.ai_conversations for delete to authenticated
  using ((select auth.uid()) = user_id);
create policy "eigene löschen" on public.parking_locations for delete to authenticated
  using ((select auth.uid()) = user_id);

grant all on all tables in schema public to service_role;

-- Maßgebliche Premium-Prüfung für Edge Functions und künftige Policies.
create function public.is_premium() returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.subscriptions
    where user_id = (select auth.uid())
      and status in ('active', 'in_grace_period')
      and (expires_at is null or expires_at > now())
  )
$$;
revoke all on function public.is_premium() from public, anon;
grant execute on function public.is_premium() to authenticated, service_role;

-- Entfernt Grabsteine endgültig. Aufruf zeitgesteuert mit service_role. Geräte,
-- die länger offline waren, müssen danach neu abgleichen; daher großzügig.
create function public.purge_deleted_rows(older_than interval default interval '180 days')
returns void language plpgsql set search_path = '' as $$
declare t text;
begin
  foreach t in array array[
    'fuel_logs', 'charging_logs', 'documents', 'expenses', 'maintenance_records',
    'maintenance_tasks', 'trips', 'mileage_records', 'vehicle_devices', 'obd_devices',
    'parking_locations', 'reminders', 'vehicles'
  ] loop
    execute format('delete from public.%I where deleted_at < now() - $1', t) using older_than;
  end loop;
end $$;
revoke all on function public.purge_deleted_rows(interval) from public, anon, authenticated;
grant execute on function public.purge_deleted_rows(interval) to service_role;

-- -------------------------------------------------------------- Dateispeicher

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('documents', 'documents', false, 20971520,
        array['application/pdf', 'image/jpeg', 'image/png', 'image/heic'])
on conflict (id) do nothing;

-- Pfad: <user_id>/<datei>
create policy "eigene Dokumente lesen" on storage.objects for select to authenticated
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "eigene Dokumente hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'documents' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "eigene Dokumente löschen" on storage.objects for delete to authenticated
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = (select auth.uid())::text);
