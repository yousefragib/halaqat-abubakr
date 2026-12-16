-- Schema-only test snapshot derived from production catalog on 2026-12-16.
-- No table rows, account IDs, login codes, passwords, or student data are included.
-- The admin-email bootstrap branch is deliberately disabled in this public test snapshot.

create schema if not exists private;

set search_path = public, extensions;

grant usage on schema private to anon;

grant usage on schema private to authenticated;

grant usage on schema private to service_role;

grant usage on schema public to anon;

grant usage on schema public to authenticated;

grant usage on schema public to service_role;

create type public.app_role as enum ('admin', 'supervisor', 'teacher', 'guardian');

create type public.attendance_status as enum ('present', 'absent', 'late', 'excused');

create type public.memorization_type as enum ('new', 'revision');

create type public.record_status as enum ('active', 'inactive');

create table public.attendance (\n  id uuid default gen_random_uuid() not null,\n  circle_id uuid not null,\n  student_id uuid not null,\n  attendance_date date default CURRENT_DATE not null,\n  status attendance_status not null,\n  note text,\n  recorded_by uuid,\n  created_at timestamp with time zone default now() not null,\n  client_record_id uuid\n);

create table public.circle_enrollments (\n  id uuid default gen_random_uuid() not null,\n  circle_id uuid not null,\n  student_id uuid not null,\n  started_on date default CURRENT_DATE not null,\n  ended_on date,\n  status record_status default 'active'::record_status not null,\n  created_at timestamp with time zone default now() not null\n);

create table public.circles (\n  id uuid default gen_random_uuid() not null,\n  name text not null,\n  description text,\n  teacher_id uuid,\n  location text,\n  capacity integer,\n  status record_status default 'active'::record_status not null,\n  created_at timestamp with time zone default now() not null,\n  updated_at timestamp with time zone default now() not null,\n  archived_at timestamp with time zone,\n  archived_by uuid\n);

create table public.evaluations (\n  id uuid default gen_random_uuid() not null,\n  student_id uuid not null,\n  circle_id uuid not null,\n  evaluation_date date default CURRENT_DATE not null,\n  memorization_score numeric(5,2),\n  revision_score numeric(5,2),\n  conduct_score numeric(5,2),\n  general_note text,\n  recorded_by uuid,\n  created_at timestamp with time zone default now() not null,\n  client_record_id uuid\n);

create table public.guardian_demo_assignments (\n  account_key text not null,\n  student_id uuid not null,\n  created_at timestamp with time zone default now() not null\n);

create table public.guardian_students (\n  guardian_id uuid not null,\n  student_id uuid not null,\n  relationship text,\n  is_primary boolean default false not null,\n  created_at timestamp with time zone default now() not null\n);

create table public.login_code_attempts (\n  id bigint generated always as identity not null,\n  code_hash text not null,\n  ip_hash text not null,\n  attempted_at timestamp with time zone default now() not null\n);

create table public.login_codes (\n  code_hash text not null,\n  account_key text not null,\n  full_name text not null,\n  role app_role not null,\n  auth_user_id uuid,\n  is_active boolean default true not null,\n  created_at timestamp with time zone default now() not null,\n  last_used_at timestamp with time zone,\n  assigned_circle_id uuid\n);

create table public.memorization_records (\n  id uuid default gen_random_uuid() not null,\n  student_id uuid not null,\n  circle_id uuid not null,\n  record_date date default CURRENT_DATE not null,\n  record_type memorization_type not null,\n  surah_name text not null,\n  from_ayah integer,\n  to_ayah integer,\n  pages_count numeric(5,2),\n  grade numeric(5,2),\n  notes text,\n  recorded_by uuid,\n  created_at timestamp with time zone default now() not null,\n  client_record_id uuid\n);

create table public.monthly_guardian_reports (\n  id uuid default gen_random_uuid() not null,\n  guardian_id uuid not null,\n  student_id uuid not null,\n  report_month date not null,\n  summary jsonb default '{}'::jsonb not null,\n  generated_at timestamp with time zone default now() not null,\n  created_at timestamp with time zone default now() not null\n);

create table public.notification_deliveries (\n  id uuid default gen_random_uuid() not null,\n  notification_id uuid not null,\n  recipient_id uuid not null,\n  channel text not null,\n  recipient_phone text,\n  status text default 'queued'::text not null,\n  provider text,\n  provider_message_id text,\n  attempts integer default 0 not null,\n  last_error text,\n  queued_at timestamp with time zone default now() not null,\n  sent_at timestamp with time zone,\n  delivered_at timestamp with time zone,\n  read_at timestamp with time zone,\n  failed_at timestamp with time zone,\n  created_at timestamp with time zone default now() not null,\n  updated_at timestamp with time zone default now() not null\n);

create table public.notifications (\n  id uuid default gen_random_uuid() not null,\n  recipient_id uuid not null,\n  title text not null,\n  body text not null,\n  category text default 'general'::text not null,\n  related_student_id uuid,\n  read_at timestamp with time zone,\n  created_at timestamp with time zone default now() not null,\n  priority text default 'normal'::text not null,\n  channel text default 'in_app'::text not null\n);

create table public.profiles (\n  id uuid not null,\n  full_name text not null,\n  phone text,\n  role app_role default 'guardian'::app_role not null,\n  status record_status default 'active'::record_status not null,\n  created_at timestamp with time zone default now() not null,\n  updated_at timestamp with time zone default now() not null,\n  whatsapp_opt_in boolean default false not null,\n  whatsapp_opt_in_at timestamp with time zone\n);

create table public.students (\n  id uuid default gen_random_uuid() not null,\n  full_name text not null,\n  birth_date date,\n  phone text,\n  address text,\n  notes text,\n  status record_status default 'active'::record_status not null,\n  created_at timestamp with time zone default now() not null,\n  updated_at timestamp with time zone default now() not null,\n  archived_at timestamp with time zone,\n  archived_by uuid\n);

alter table public.attendance add constraint attendance_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;

alter table public.attendance add constraint attendance_circle_id_student_id_attendance_date_key UNIQUE (circle_id, student_id, attendance_date);

alter table public.attendance add constraint attendance_client_record_id_key UNIQUE (client_record_id);

alter table public.attendance add constraint attendance_pkey PRIMARY KEY (id);

alter table public.attendance add constraint attendance_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.attendance add constraint attendance_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.circle_enrollments add constraint circle_enrollments_check CHECK (ended_on IS NULL OR ended_on >= started_on);

alter table public.circle_enrollments add constraint circle_enrollments_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;

alter table public.circle_enrollments add constraint circle_enrollments_pkey PRIMARY KEY (id);

alter table public.circle_enrollments add constraint circle_enrollments_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.circles add constraint circles_archived_by_fkey FOREIGN KEY (archived_by) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.circles add constraint circles_capacity_check CHECK (capacity IS NULL OR capacity > 0);

alter table public.circles add constraint circles_pkey PRIMARY KEY (id);

alter table public.circles add constraint circles_teacher_id_fkey FOREIGN KEY (teacher_id) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.evaluations add constraint evaluations_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;

alter table public.evaluations add constraint evaluations_client_record_id_key UNIQUE (client_record_id);

alter table public.evaluations add constraint evaluations_conduct_score_check CHECK (conduct_score IS NULL OR conduct_score >= 0::numeric AND conduct_score <= 100::numeric);

alter table public.evaluations add constraint evaluations_memorization_score_check CHECK (memorization_score IS NULL OR memorization_score >= 0::numeric AND memorization_score <= 100::numeric);

alter table public.evaluations add constraint evaluations_pkey PRIMARY KEY (id);

alter table public.evaluations add constraint evaluations_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.evaluations add constraint evaluations_revision_score_check CHECK (revision_score IS NULL OR revision_score >= 0::numeric AND revision_score <= 100::numeric);

alter table public.evaluations add constraint evaluations_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.guardian_demo_assignments add constraint guardian_demo_assignments_pkey PRIMARY KEY (account_key);

alter table public.guardian_demo_assignments add constraint guardian_demo_assignments_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.guardian_demo_assignments add constraint guardian_demo_assignments_student_id_key UNIQUE (student_id);

alter table public.guardian_students add constraint guardian_students_guardian_id_fkey FOREIGN KEY (guardian_id) REFERENCES profiles(id) ON DELETE CASCADE;

alter table public.guardian_students add constraint guardian_students_pkey PRIMARY KEY (guardian_id, student_id);

alter table public.guardian_students add constraint guardian_students_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.login_code_attempts add constraint login_code_attempts_pkey PRIMARY KEY (id);

alter table public.login_codes add constraint login_codes_account_key_key UNIQUE (account_key);

alter table public.login_codes add constraint login_codes_assigned_circle_id_fkey FOREIGN KEY (assigned_circle_id) REFERENCES circles(id) ON DELETE SET NULL;

alter table public.login_codes add constraint login_codes_auth_user_id_fkey FOREIGN KEY (auth_user_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.login_codes add constraint login_codes_auth_user_id_key UNIQUE (auth_user_id);

alter table public.login_codes add constraint login_codes_pkey PRIMARY KEY (code_hash);

alter table public.login_codes add constraint login_codes_role_check CHECK (role = ANY (ARRAY['admin'::app_role, 'supervisor'::app_role, 'teacher'::app_role, 'guardian'::app_role]));

alter table public.memorization_records add constraint memorization_records_check CHECK (from_ayah IS NULL OR to_ayah IS NULL OR to_ayah >= from_ayah);

alter table public.memorization_records add constraint memorization_records_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;

alter table public.memorization_records add constraint memorization_records_client_record_id_key UNIQUE (client_record_id);

alter table public.memorization_records add constraint memorization_records_from_ayah_check CHECK (from_ayah IS NULL OR from_ayah > 0);

alter table public.memorization_records add constraint memorization_records_grade_check CHECK (grade IS NULL OR grade >= 0::numeric AND grade <= 100::numeric);

alter table public.memorization_records add constraint memorization_records_pages_count_check CHECK (pages_count IS NULL OR pages_count > 0::numeric);

alter table public.memorization_records add constraint memorization_records_pkey PRIMARY KEY (id);

alter table public.memorization_records add constraint memorization_records_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.memorization_records add constraint memorization_records_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.memorization_records add constraint memorization_records_to_ayah_check CHECK (to_ayah IS NULL OR to_ayah > 0);

alter table public.monthly_guardian_reports add constraint monthly_guardian_reports_guardian_id_fkey FOREIGN KEY (guardian_id) REFERENCES profiles(id) ON DELETE CASCADE;

alter table public.monthly_guardian_reports add constraint monthly_guardian_reports_guardian_id_student_id_report_mont_key UNIQUE (guardian_id, student_id, report_month);

alter table public.monthly_guardian_reports add constraint monthly_guardian_reports_pkey PRIMARY KEY (id);

alter table public.monthly_guardian_reports add constraint monthly_guardian_reports_student_id_fkey FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE;

alter table public.notification_deliveries add constraint notification_deliveries_attempts_check CHECK (attempts >= 0);

alter table public.notification_deliveries add constraint notification_deliveries_channel_check CHECK (channel = ANY (ARRAY['in_app'::text, 'whatsapp'::text]));

alter table public.notification_deliveries add constraint notification_deliveries_notification_id_fkey FOREIGN KEY (notification_id) REFERENCES notifications(id) ON DELETE CASCADE;

alter table public.notification_deliveries add constraint notification_deliveries_notification_id_recipient_id_channe_key UNIQUE (notification_id, recipient_id, channel);

alter table public.notification_deliveries add constraint notification_deliveries_pkey PRIMARY KEY (id);

alter table public.notification_deliveries add constraint notification_deliveries_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES profiles(id) ON DELETE CASCADE;

alter table public.notification_deliveries add constraint notification_deliveries_status_check CHECK (status = ANY (ARRAY['queued'::text, 'sent'::text, 'delivered'::text, 'read'::text, 'failed'::text, 'skipped'::text]));

alter table public.notifications add constraint notifications_channel_check CHECK (channel = ANY (ARRAY['in_app'::text, 'whatsapp'::text, 'both'::text]));

alter table public.notifications add constraint notifications_pkey PRIMARY KEY (id);

alter table public.notifications add constraint notifications_priority_check CHECK (priority = ANY (ARRAY['low'::text, 'normal'::text, 'high'::text, 'urgent'::text]));

alter table public.notifications add constraint notifications_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES profiles(id) ON DELETE CASCADE;

alter table public.notifications add constraint notifications_related_student_id_fkey FOREIGN KEY (related_student_id) REFERENCES students(id) ON DELETE SET NULL;

alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.profiles add constraint profiles_pkey PRIMARY KEY (id);

alter table public.students add constraint students_archived_by_fkey FOREIGN KEY (archived_by) REFERENCES profiles(id) ON DELETE SET NULL;

alter table public.students add constraint students_pkey PRIMARY KEY (id);

CREATE INDEX attendance_circle_date_idx ON public.attendance USING btree (circle_id, attendance_date DESC);

CREATE INDEX attendance_recorded_by_idx ON public.attendance USING btree (recorded_by);

CREATE INDEX attendance_student_date_idx ON public.attendance USING btree (student_id, attendance_date DESC);

CREATE INDEX circle_enrollments_circle_id_idx ON public.circle_enrollments USING btree (circle_id);

CREATE UNIQUE INDEX circle_enrollments_one_active_per_student ON public.circle_enrollments USING btree (student_id) WHERE (status = 'active'::record_status);

CREATE INDEX circles_teacher_id_idx ON public.circles USING btree (teacher_id);

CREATE INDEX evaluations_circle_id_idx ON public.evaluations USING btree (circle_id);

CREATE INDEX evaluations_recorded_by_idx ON public.evaluations USING btree (recorded_by);

CREATE INDEX evaluations_student_date_idx ON public.evaluations USING btree (student_id, evaluation_date DESC);

CREATE INDEX guardian_students_student_id_idx ON public.guardian_students USING btree (student_id);

CREATE INDEX login_code_attempts_code_time_idx ON public.login_code_attempts USING btree (code_hash, attempted_at DESC);

CREATE INDEX login_code_attempts_ip_time_idx ON public.login_code_attempts USING btree (ip_hash, attempted_at DESC);

CREATE INDEX login_code_attempts_time_idx ON public.login_code_attempts USING btree (attempted_at);

CREATE INDEX idx_login_codes_assigned_circle_id ON public.login_codes USING btree (assigned_circle_id);

CREATE INDEX memorization_circle_id_idx ON public.memorization_records USING btree (circle_id);

CREATE INDEX memorization_recorded_by_idx ON public.memorization_records USING btree (recorded_by);

CREATE INDEX memorization_student_date_idx ON public.memorization_records USING btree (student_id, record_date DESC);

CREATE INDEX monthly_guardian_reports_guardian_month_idx ON public.monthly_guardian_reports USING btree (guardian_id, report_month DESC);

CREATE INDEX notification_deliveries_notification_idx ON public.notification_deliveries USING btree (notification_id, created_at DESC);

CREATE INDEX notification_deliveries_recipient_status_idx ON public.notification_deliveries USING btree (recipient_id, status, created_at DESC);

CREATE INDEX notifications_recipient_created_idx ON public.notifications USING btree (recipient_id, created_at DESC);

CREATE INDEX notifications_related_student_id_idx ON public.notifications USING btree (related_student_id);

CREATE OR REPLACE FUNCTION private.has_any_role(_roles app_role[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.status = 'active'::public.record_status
      and p.role = any(_roles)
  );
$function$
;

CREATE OR REPLACE FUNCTION private.can_access_student(_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    private.has_any_role(array['admin','supervisor']::public.app_role[])
    or exists (
      select 1
      from public.guardian_students gs
      where gs.student_id = _student_id
        and gs.guardian_id = (select auth.uid())
    )
    or exists (
      select 1
      from public.circle_enrollments ce
      join public.circles c on c.id = ce.circle_id
      where ce.student_id = _student_id
        and ce.status = 'active'::public.record_status
        and c.status = 'active'::public.record_status
        and c.teacher_id = (select auth.uid())
        and private.has_any_role(array['teacher']::public.app_role[])
    );
$function$
;

CREATE OR REPLACE FUNCTION private.teacher_has_student_in_circle(_student_id uuid, _circle_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.circle_enrollments ce
    join public.circles c on c.id = ce.circle_id
    where ce.student_id = _student_id
      and ce.circle_id = _circle_id
      and ce.status = 'active'::public.record_status
      and c.status = 'active'::public.record_status
      and (
        private.has_any_role(array['admin','supervisor']::public.app_role[])
        or (
          c.teacher_id = (select auth.uid())
          and private.has_any_role(array['teacher']::public.app_role[])
        )
      )
  );
$function$
;

CREATE OR REPLACE FUNCTION private.can_manage_circle(_circle_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    private.has_any_role(array['admin','supervisor']::public.app_role[])
    or (
      private.has_any_role(array['teacher']::public.app_role[])
      and exists (
        select 1 from public.circles c
        where c.id = _circle_id and c.teacher_id = (select auth.uid())
      )
    );
$function$
;

CREATE OR REPLACE FUNCTION private.guardian_has_circle(_circle_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.circle_enrollments ce
    join public.guardian_students gs on gs.student_id = ce.student_id
    where ce.circle_id = _circle_id
      and ce.status = 'active'::public.record_status
      and gs.guardian_id = (select auth.uid())
  );
$function$
;

CREATE OR REPLACE FUNCTION private.notify_guardians_for_student(p_student_id uuid, p_title text, p_body text, p_category text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  insert into public.notifications (recipient_id, title, body, category, related_student_id)
  select gs.guardian_id, p_title, p_body, p_category, p_student_id
  from public.guardian_students gs
  join public.profiles p on p.id = gs.guardian_id and p.role = 'guardian' and p.status = 'active'
  where gs.student_id = p_student_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION private.notify_guardians_on_attendance()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_status text;
begin
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    v_status := case new.status
      when 'present' then 'حاضر'
      when 'absent' then 'غائب'
      when 'late' then 'متأخر'
      when 'excused' then 'بعذر'
      else 'تم تحديث الحضور'
    end;
    perform private.notify_guardians_for_student(
      new.student_id,
      'تحديث الحضور',
      'تم تسجيل حالة الطالب: ' || v_status || ' بتاريخ ' || new.attendance_date::text ||
        case when coalesce(new.note, '') <> '' then '. ملاحظة: ' || new.note else '' end,
      'attendance'
    );
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION private.notify_guardians_on_evaluation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.notify_guardians_for_student(
    new.student_id,
    'تقييم جديد للطالب',
    'تم تسجيل تقييم جديد بتاريخ ' || new.evaluation_date::text ||
      case when new.memorization_score is not null then '، الحفظ: ' || new.memorization_score::text else '' end ||
      case when new.revision_score is not null then '، المراجعة: ' || new.revision_score::text else '' end ||
      case when new.conduct_score is not null then '، السلوك: ' || new.conduct_score::text else '' end ||
      case when coalesce(new.general_note, '') <> '' then '. ملاحظة: ' || new.general_note else '' end,
    'evaluation'
  );
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION private.notify_guardians_on_memorization()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.notify_guardians_for_student(
    new.student_id,
    case when new.record_type = 'new' then 'تسجيل حفظ جديد' else 'تسجيل مراجعة' end,
    'تم تسجيل ' || case when new.record_type = 'new' then 'حفظ جديد' else 'مراجعة' end ||
      ' لسورة ' || new.surah_name ||
      case when new.pages_count is not null then '، المقدار: ' || new.pages_count::text || ' صفحة' else '' end ||
      case when new.grade is not null then '، الدرجة: ' || new.grade::text else '' end ||
      case when coalesce(new.notes, '') <> '' then '. ملاحظة: ' || new.notes else '' end,
    'memorization'
  );
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.generate_monthly_guardian_reports(p_month date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_month date := date_trunc('month', coalesce(p_month, (current_date - interval '1 month')::date))::date;
  v_next_month date := (date_trunc('month', coalesce(p_month, (current_date - interval '1 month')::date)) + interval '1 month')::date;
  r record;
  v_summary jsonb;
  v_report_id uuid;
  v_inserted boolean;
  v_count integer := 0;
  v_attendance_total integer;
  v_present integer;
  v_absent integer;
  v_late integer;
  v_excused integer;
  v_new_pages numeric;
  v_revision_pages numeric;
  v_memorization_avg numeric;
  v_revision_avg numeric;
  v_conduct_avg numeric;
begin
  if auth.uid() is null or not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.status = 'active'
      and p.role in ('admin','supervisor')
  ) then
    raise exception 'ليست لديك صلاحية إصدار التقارير الشهرية.' using errcode = '42501';
  end if;

  for r in
    select gs.guardian_id, gs.student_id, s.full_name
    from public.guardian_students gs
    join public.profiles gp on gp.id = gs.guardian_id and gp.status = 'active'
    join public.students s on s.id = gs.student_id and s.status = 'active'
  loop
    select count(*),
      count(*) filter (where a.status = 'present'),
      count(*) filter (where a.status = 'absent'),
      count(*) filter (where a.status = 'late'),
      count(*) filter (where a.status = 'excused')
    into v_attendance_total, v_present, v_absent, v_late, v_excused
    from public.attendance a
    where a.student_id = r.student_id and a.attendance_date >= v_month and a.attendance_date < v_next_month;

    select coalesce(sum(m.pages_count) filter (where m.record_type = 'new'),0),
      coalesce(sum(m.pages_count) filter (where m.record_type = 'revision'),0)
    into v_new_pages, v_revision_pages
    from public.memorization_records m
    where m.student_id = r.student_id and m.record_date >= v_month and m.record_date < v_next_month;

    select avg(e.memorization_score), avg(e.revision_score), avg(e.conduct_score)
    into v_memorization_avg, v_revision_avg, v_conduct_avg
    from public.evaluations e
    where e.student_id = r.student_id and e.evaluation_date >= v_month and e.evaluation_date < v_next_month;

    v_summary := jsonb_build_object(
      'student_name', r.full_name, 'month', to_char(v_month, 'YYYY-MM'),
      'attendance_total', v_attendance_total, 'present', v_present,
      'absent', v_absent, 'late', v_late, 'excused', v_excused,
      'new_memorization_pages', round(coalesce(v_new_pages,0),2),
      'revision_pages', round(coalesce(v_revision_pages,0),2),
      'memorization_average', round(v_memorization_avg,2),
      'revision_average', round(v_revision_avg,2),
      'conduct_average', round(v_conduct_avg,2)
    );

    insert into public.monthly_guardian_reports(guardian_id,student_id,report_month,summary)
    values(r.guardian_id,r.student_id,v_month,v_summary)
    on conflict(guardian_id,student_id,report_month)
    do update set summary=excluded.summary, generated_at=now()
    returning id, (xmax = 0) into v_report_id, v_inserted;

    if v_inserted then
      insert into public.notifications(recipient_id,title,body,category,related_student_id,priority,channel)
      values(
        r.guardian_id, 'التقرير الشهري للطالب ' || r.full_name,
        'تم إصدار تقرير شهر ' || to_char(v_month,'YYYY-MM') ||
        '. الحضور: ' || v_present || ' من ' || v_attendance_total ||
        '، الحفظ الجديد: ' || round(coalesce(v_new_pages,0),2) ||
        ' صفحة، المراجعة: ' || round(coalesce(v_revision_pages,0),2) || ' صفحة.',
        'monthly_report', r.student_id, 'normal', 'in_app'
      );
    end if;
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare requested_role text;
begin
  requested_role := coalesce(new.raw_app_meta_data ->> 'role', '');
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1)),
    case
      when false then 'admin'::public.app_role
      when requested_role in ('admin','supervisor','teacher','guardian') then requested_role::public.app_role
      else 'guardian'::public.app_role
    end
  )
  on conflict (id) do nothing;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.set_archive_audit_fields()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.status = 'inactive'::public.record_status
     and old.status <> 'inactive'::public.record_status then
    new.archived_at := coalesce(new.archived_at, now());
    new.archived_by := coalesce(new.archived_by, auth.uid());
  elsif new.status = 'active'::public.record_status
     and old.status = 'inactive'::public.record_status then
    new.archived_at := null;
    new.archived_by := null;
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.sync_notification_delivery_read()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.read_at IS NOT NULL AND OLD.read_at IS NULL THEN
    UPDATE public.notification_deliveries
       SET status = 'read',
           read_at = NEW.read_at,
           updated_at = now()
     WHERE notification_id = NEW.id
       AND recipient_id = NEW.recipient_id
       AND status <> 'read';
  END IF;
  RETURN NEW;
END;
$function$
;

alter table public.attendance enable row level security;

alter table public.circle_enrollments enable row level security;

alter table public.circles enable row level security;

alter table public.evaluations enable row level security;

alter table public.guardian_demo_assignments enable row level security;

alter table public.guardian_students enable row level security;

alter table public.login_code_attempts enable row level security;

alter table public.login_codes enable row level security;

alter table public.memorization_records enable row level security;

alter table public.monthly_guardian_reports enable row level security;

alter table public.notification_deliveries enable row level security;

alter table public.notifications enable row level security;

alter table public.profiles enable row level security;

alter table public.students enable row level security;

create policy attendance_delete_admin on public.attendance as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy attendance_delete_teacher_scoped on public.attendance as permissive for delete to authenticated using (((recorded_by = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND ( SELECT private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id) AS teacher_has_student_in_circle)));

create policy attendance_insert_scoped on public.attendance as permissive for insert to authenticated with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy attendance_select_scoped on public.attendance as permissive for select to authenticated using (( SELECT private.can_access_student(attendance.student_id) AS can_access_student));

create policy attendance_update_scoped on public.attendance as permissive for update to authenticated using ((( SELECT private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))) with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy enrollments_delete_admin on public.circle_enrollments as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy enrollments_delete_teacher_scoped on public.circle_enrollments as permissive for delete to authenticated using ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM circles c
  WHERE ((c.id = circle_enrollments.circle_id) AND (c.teacher_id = ( SELECT auth.uid() AS uid)))))));

create policy enrollments_insert_admin on public.circle_enrollments as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy enrollments_insert_teacher_scoped on public.circle_enrollments as permissive for insert to authenticated with check ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM circles c
  WHERE ((c.id = circle_enrollments.circle_id) AND (c.teacher_id = ( SELECT auth.uid() AS uid)) AND (c.status = 'active'::record_status))))));

create policy enrollments_select_scoped on public.circle_enrollments as permissive for select to authenticated using ((( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role) OR ( SELECT private.can_access_student(circle_enrollments.student_id) AS can_access_student)));

create policy enrollments_update_admin on public.circle_enrollments as permissive for update to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)) with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy enrollments_update_teacher_scoped on public.circle_enrollments as permissive for update to authenticated using ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM circles c
  WHERE ((c.id = circle_enrollments.circle_id) AND (c.teacher_id = ( SELECT auth.uid() AS uid))))))) with check ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM circles c
  WHERE ((c.id = circle_enrollments.circle_id) AND (c.teacher_id = ( SELECT auth.uid() AS uid)))))));

create policy circles_delete_admin on public.circles as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy circles_insert_admin on public.circles as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy circles_insert_teacher_scoped on public.circles as permissive for insert to authenticated with check (((teacher_id = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role)));

create policy circles_select_scoped on public.circles as permissive for select to authenticated using ((( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role) OR (teacher_id = ( SELECT auth.uid() AS uid)) OR ( SELECT private.guardian_has_circle(circles.id) AS guardian_has_circle)));

create policy circles_update_managers on public.circles as permissive for update to authenticated using ((( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role) OR ((teacher_id = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role)))) with check ((( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role) OR ((teacher_id = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role))));

create policy evaluations_delete_admin on public.evaluations as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy evaluations_delete_teacher_scoped on public.evaluations as permissive for delete to authenticated using (((recorded_by = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND ( SELECT private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id) AS teacher_has_student_in_circle)));

create policy evaluations_insert_scoped on public.evaluations as permissive for insert to authenticated with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy evaluations_select_scoped on public.evaluations as permissive for select to authenticated using (( SELECT private.can_access_student(evaluations.student_id) AS can_access_student));

create policy evaluations_update_scoped on public.evaluations as permissive for update to authenticated using ((( SELECT private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))) with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy guardian_links_delete_admin on public.guardian_students as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy guardian_links_insert_admin on public.guardian_students as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy guardian_links_select_scoped on public.guardian_students as permissive for select to authenticated using (((guardian_id = ( SELECT auth.uid() AS uid)) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)));

create policy guardian_links_update_admin on public.guardian_students as permissive for update to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)) with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy memorization_delete_admin on public.memorization_records as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy memorization_delete_teacher_scoped on public.memorization_records as permissive for delete to authenticated using (((recorded_by = ( SELECT auth.uid() AS uid)) AND ( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND ( SELECT private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id) AS teacher_has_student_in_circle)));

create policy memorization_insert_scoped on public.memorization_records as permissive for insert to authenticated with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy memorization_select_scoped on public.memorization_records as permissive for select to authenticated using (( SELECT private.can_access_student(memorization_records.student_id) AS can_access_student));

create policy memorization_update_scoped on public.memorization_records as permissive for update to authenticated using ((( SELECT private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))) with check (((recorded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id) AS teacher_has_student_in_circle) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role))));

create policy monthly_reports_delete_admin on public.monthly_guardian_reports as permissive for delete to authenticated using (private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]));

create policy monthly_reports_guardian_read on public.monthly_guardian_reports as permissive for select to authenticated using ((guardian_id = auth.uid()));

create policy monthly_reports_manager_read on public.monthly_guardian_reports as permissive for select to authenticated using ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = ANY (ARRAY['admin'::app_role, 'supervisor'::app_role]))))));

create policy monthly_reports_teacher_read on public.monthly_guardian_reports as permissive for select to authenticated using ((EXISTS ( SELECT 1
   FROM (circle_enrollments ce
     JOIN circles c ON ((c.id = ce.circle_id)))
  WHERE ((ce.student_id = monthly_guardian_reports.student_id) AND (ce.status = 'active'::record_status) AND (c.teacher_id = auth.uid())))));

create policy notification_deliveries_admin_insert on public.notification_deliveries as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy notification_deliveries_admin_read on public.notification_deliveries as permissive for select to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy notification_deliveries_admin_update on public.notification_deliveries as permissive for update to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)) with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy notification_deliveries_recipient_read on public.notification_deliveries as permissive for select to authenticated using ((recipient_id = ( SELECT auth.uid() AS uid)));

create policy notifications_admin_delete on public.notifications as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy notifications_admin_insert on public.notifications as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy notifications_recipient_mark_read on public.notifications as permissive for update to authenticated using ((recipient_id = auth.uid())) with check ((recipient_id = auth.uid()));

create policy notifications_select_recipient on public.notifications as permissive for select to authenticated using ((recipient_id = ( SELECT auth.uid() AS uid)));

create policy profiles_select_scoped on public.profiles as permissive for select to authenticated using (((id = ( SELECT auth.uid() AS uid)) OR ( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)));

create policy profiles_update_self on public.profiles as permissive for update to authenticated using ((id = ( SELECT auth.uid() AS uid))) with check ((id = ( SELECT auth.uid() AS uid)));

create policy students_delete_admin on public.students as permissive for delete to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy students_insert_admin on public.students as permissive for insert to authenticated with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy students_insert_teacher_scoped on public.students as permissive for insert to authenticated with check ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM circles c
  WHERE ((c.teacher_id = ( SELECT auth.uid() AS uid)) AND (c.status = 'active'::record_status))))));

create policy students_select_scoped on public.students as permissive for select to authenticated using (( SELECT private.can_access_student(students.id) AS can_access_student));

create policy students_update_admin on public.students as permissive for update to authenticated using (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role)) with check (( SELECT private.has_any_role(ARRAY['admin'::app_role, 'supervisor'::app_role]) AS has_any_role));

create policy students_update_teacher_scoped on public.students as permissive for update to authenticated using ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM (circle_enrollments ce
     JOIN circles c ON ((c.id = ce.circle_id)))
  WHERE ((ce.student_id = students.id) AND (ce.status = 'active'::record_status) AND (c.status = 'active'::record_status) AND (c.teacher_id = ( SELECT auth.uid() AS uid))))))) with check ((( SELECT private.has_any_role(ARRAY['teacher'::app_role]) AS has_any_role) AND (EXISTS ( SELECT 1
   FROM (circle_enrollments ce
     JOIN circles c ON ((c.id = ce.circle_id)))
  WHERE ((ce.student_id = students.id) AND (ce.status = 'active'::record_status) AND (c.status = 'active'::record_status) AND (c.teacher_id = ( SELECT auth.uid() AS uid))))) AND ((status <> 'inactive'::record_status) OR (NOT (EXISTS ( SELECT 1
   FROM (circle_enrollments other_ce
     JOIN circles other_c ON ((other_c.id = other_ce.circle_id)))
  WHERE ((other_ce.student_id = students.id) AND (other_ce.status = 'active'::record_status) AND (other_c.status = 'active'::record_status) AND (other_c.teacher_id IS DISTINCT FROM ( SELECT auth.uid() AS uid)))))))));

CREATE TRIGGER attendance_notify_guardians AFTER INSERT OR UPDATE OF status ON attendance FOR EACH ROW EXECUTE FUNCTION private.notify_guardians_on_attendance();

CREATE TRIGGER circles_archive_audit BEFORE UPDATE OF status ON circles FOR EACH ROW EXECUTE FUNCTION set_archive_audit_fields();

CREATE TRIGGER circles_set_updated_at BEFORE UPDATE ON circles FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER evaluations_notify_guardians AFTER INSERT ON evaluations FOR EACH ROW EXECUTE FUNCTION private.notify_guardians_on_evaluation();

CREATE TRIGGER memorization_notify_guardians AFTER INSERT ON memorization_records FOR EACH ROW EXECUTE FUNCTION private.notify_guardians_on_memorization();

CREATE TRIGGER trg_sync_notification_delivery_read AFTER UPDATE OF read_at ON notifications FOR EACH ROW EXECUTE FUNCTION sync_notification_delivery_read();

CREATE TRIGGER profiles_set_updated_at BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER students_archive_audit BEFORE UPDATE OF status ON students FOR EACH ROW EXECUTE FUNCTION set_archive_audit_fields();

CREATE TRIGGER students_set_updated_at BEFORE UPDATE ON students FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.attendance to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.attendance to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.attendance to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circle_enrollments to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circle_enrollments to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circle_enrollments to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circles to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circles to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.circles to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.evaluations to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.evaluations to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.evaluations to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.guardian_demo_assignments to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.guardian_demo_assignments to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.guardian_students to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.guardian_students to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.guardian_students to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.login_code_attempts to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.login_code_attempts to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.login_codes to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.login_codes to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.memorization_records to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.memorization_records to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.memorization_records to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.monthly_guardian_reports to anon;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.monthly_guardian_reports to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.monthly_guardian_reports to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.monthly_guardian_reports to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notification_deliveries to anon;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notification_deliveries to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notification_deliveries to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notification_deliveries to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE on table public.notifications to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notifications to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.notifications to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE on table public.profiles to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.profiles to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.profiles to service_role;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.students to authenticated;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.students to postgres with grant option;

grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.students to service_role;

grant UPDATE (attendance_date) on table public.attendance to authenticated;

grant INSERT (attendance_date) on table public.attendance to authenticated;

grant REFERENCES (attendance_date) on table public.attendance to authenticated;

grant SELECT (attendance_date) on table public.attendance to authenticated;

grant UPDATE (attendance_date) on table public.attendance to postgres;

grant SELECT (attendance_date) on table public.attendance to postgres;

grant REFERENCES (attendance_date) on table public.attendance to postgres;

grant INSERT (attendance_date) on table public.attendance to postgres;

grant UPDATE (attendance_date) on table public.attendance to service_role;

grant SELECT (attendance_date) on table public.attendance to service_role;

grant REFERENCES (attendance_date) on table public.attendance to service_role;

grant INSERT (attendance_date) on table public.attendance to service_role;

grant INSERT (circle_id) on table public.attendance to authenticated;

grant REFERENCES (circle_id) on table public.attendance to authenticated;

grant UPDATE (circle_id) on table public.attendance to authenticated;

grant SELECT (circle_id) on table public.attendance to authenticated;

grant REFERENCES (circle_id) on table public.attendance to postgres;

grant INSERT (circle_id) on table public.attendance to postgres;

grant SELECT (circle_id) on table public.attendance to postgres;

grant UPDATE (circle_id) on table public.attendance to postgres;

grant INSERT (circle_id) on table public.attendance to service_role;

grant REFERENCES (circle_id) on table public.attendance to service_role;

grant SELECT (circle_id) on table public.attendance to service_role;

grant UPDATE (circle_id) on table public.attendance to service_role;

grant REFERENCES (client_record_id) on table public.attendance to authenticated;

grant UPDATE (client_record_id) on table public.attendance to authenticated;

grant SELECT (client_record_id) on table public.attendance to authenticated;

grant INSERT (client_record_id) on table public.attendance to authenticated;

grant SELECT (client_record_id) on table public.attendance to postgres;

grant UPDATE (client_record_id) on table public.attendance to postgres;

grant REFERENCES (client_record_id) on table public.attendance to postgres;

grant INSERT (client_record_id) on table public.attendance to postgres;

grant SELECT (client_record_id) on table public.attendance to service_role;

grant REFERENCES (client_record_id) on table public.attendance to service_role;

grant INSERT (client_record_id) on table public.attendance to service_role;

grant UPDATE (client_record_id) on table public.attendance to service_role;

grant SELECT (created_at) on table public.attendance to authenticated;

grant UPDATE (created_at) on table public.attendance to authenticated;

grant REFERENCES (created_at) on table public.attendance to authenticated;

grant INSERT (created_at) on table public.attendance to authenticated;

grant INSERT (created_at) on table public.attendance to postgres;

grant SELECT (created_at) on table public.attendance to postgres;

grant REFERENCES (created_at) on table public.attendance to postgres;

grant UPDATE (created_at) on table public.attendance to postgres;

grant SELECT (created_at) on table public.attendance to service_role;

grant REFERENCES (created_at) on table public.attendance to service_role;

grant INSERT (created_at) on table public.attendance to service_role;

grant UPDATE (created_at) on table public.attendance to service_role;

grant UPDATE (id) on table public.attendance to authenticated;

grant SELECT (id) on table public.attendance to authenticated;

grant REFERENCES (id) on table public.attendance to authenticated;

grant INSERT (id) on table public.attendance to authenticated;

grant INSERT (id) on table public.attendance to postgres;

grant SELECT (id) on table public.attendance to postgres;

grant REFERENCES (id) on table public.attendance to postgres;

grant UPDATE (id) on table public.attendance to postgres;

grant INSERT (id) on table public.attendance to service_role;

grant UPDATE (id) on table public.attendance to service_role;

grant SELECT (id) on table public.attendance to service_role;

grant REFERENCES (id) on table public.attendance to service_role;

grant UPDATE (note) on table public.attendance to authenticated;

grant SELECT (note) on table public.attendance to authenticated;

grant REFERENCES (note) on table public.attendance to authenticated;

grant INSERT (note) on table public.attendance to authenticated;

grant INSERT (note) on table public.attendance to postgres;

grant REFERENCES (note) on table public.attendance to postgres;

grant SELECT (note) on table public.attendance to postgres;

grant UPDATE (note) on table public.attendance to postgres;

grant INSERT (note) on table public.attendance to service_role;

grant UPDATE (note) on table public.attendance to service_role;

grant SELECT (note) on table public.attendance to service_role;

grant REFERENCES (note) on table public.attendance to service_role;

grant INSERT (recorded_by) on table public.attendance to authenticated;

grant UPDATE (recorded_by) on table public.attendance to authenticated;

grant SELECT (recorded_by) on table public.attendance to authenticated;

grant REFERENCES (recorded_by) on table public.attendance to authenticated;

grant SELECT (recorded_by) on table public.attendance to postgres;

grant REFERENCES (recorded_by) on table public.attendance to postgres;

grant INSERT (recorded_by) on table public.attendance to postgres;

grant UPDATE (recorded_by) on table public.attendance to postgres;

grant REFERENCES (recorded_by) on table public.attendance to service_role;

grant UPDATE (recorded_by) on table public.attendance to service_role;

grant SELECT (recorded_by) on table public.attendance to service_role;

grant INSERT (recorded_by) on table public.attendance to service_role;

grant UPDATE (status) on table public.attendance to authenticated;

grant INSERT (status) on table public.attendance to authenticated;

grant REFERENCES (status) on table public.attendance to authenticated;

grant SELECT (status) on table public.attendance to authenticated;

grant UPDATE (status) on table public.attendance to postgres;

grant INSERT (status) on table public.attendance to postgres;

grant REFERENCES (status) on table public.attendance to postgres;

grant SELECT (status) on table public.attendance to postgres;

grant REFERENCES (status) on table public.attendance to service_role;

grant UPDATE (status) on table public.attendance to service_role;

grant SELECT (status) on table public.attendance to service_role;

grant INSERT (status) on table public.attendance to service_role;

grant UPDATE (student_id) on table public.attendance to authenticated;

grant SELECT (student_id) on table public.attendance to authenticated;

grant REFERENCES (student_id) on table public.attendance to authenticated;

grant INSERT (student_id) on table public.attendance to authenticated;

grant INSERT (student_id) on table public.attendance to postgres;

grant REFERENCES (student_id) on table public.attendance to postgres;

grant SELECT (student_id) on table public.attendance to postgres;

grant UPDATE (student_id) on table public.attendance to postgres;

grant UPDATE (student_id) on table public.attendance to service_role;

grant REFERENCES (student_id) on table public.attendance to service_role;

grant SELECT (student_id) on table public.attendance to service_role;

grant INSERT (student_id) on table public.attendance to service_role;

grant SELECT (circle_id) on table public.circle_enrollments to authenticated;

grant UPDATE (circle_id) on table public.circle_enrollments to authenticated;

grant REFERENCES (circle_id) on table public.circle_enrollments to authenticated;

grant INSERT (circle_id) on table public.circle_enrollments to authenticated;

grant UPDATE (circle_id) on table public.circle_enrollments to postgres;

grant INSERT (circle_id) on table public.circle_enrollments to postgres;

grant REFERENCES (circle_id) on table public.circle_enrollments to postgres;

grant SELECT (circle_id) on table public.circle_enrollments to postgres;

grant INSERT (circle_id) on table public.circle_enrollments to service_role;

grant UPDATE (circle_id) on table public.circle_enrollments to service_role;

grant SELECT (circle_id) on table public.circle_enrollments to service_role;

grant REFERENCES (circle_id) on table public.circle_enrollments to service_role;

grant INSERT (created_at) on table public.circle_enrollments to authenticated;

grant UPDATE (created_at) on table public.circle_enrollments to authenticated;

grant SELECT (created_at) on table public.circle_enrollments to authenticated;

grant REFERENCES (created_at) on table public.circle_enrollments to authenticated;

grant INSERT (created_at) on table public.circle_enrollments to postgres;

grant UPDATE (created_at) on table public.circle_enrollments to postgres;

grant SELECT (created_at) on table public.circle_enrollments to postgres;

grant REFERENCES (created_at) on table public.circle_enrollments to postgres;

grant SELECT (created_at) on table public.circle_enrollments to service_role;

grant UPDATE (created_at) on table public.circle_enrollments to service_role;

grant REFERENCES (created_at) on table public.circle_enrollments to service_role;

grant INSERT (created_at) on table public.circle_enrollments to service_role;

grant SELECT (ended_on) on table public.circle_enrollments to authenticated;

grant UPDATE (ended_on) on table public.circle_enrollments to authenticated;

grant INSERT (ended_on) on table public.circle_enrollments to authenticated;

grant REFERENCES (ended_on) on table public.circle_enrollments to authenticated;

grant INSERT (ended_on) on table public.circle_enrollments to postgres;

grant UPDATE (ended_on) on table public.circle_enrollments to postgres;

grant SELECT (ended_on) on table public.circle_enrollments to postgres;

grant REFERENCES (ended_on) on table public.circle_enrollments to postgres;

grant INSERT (ended_on) on table public.circle_enrollments to service_role;

grant REFERENCES (ended_on) on table public.circle_enrollments to service_role;

grant SELECT (ended_on) on table public.circle_enrollments to service_role;

grant UPDATE (ended_on) on table public.circle_enrollments to service_role;

grant UPDATE (id) on table public.circle_enrollments to authenticated;

grant SELECT (id) on table public.circle_enrollments to authenticated;

grant REFERENCES (id) on table public.circle_enrollments to authenticated;

grant INSERT (id) on table public.circle_enrollments to authenticated;

grant INSERT (id) on table public.circle_enrollments to postgres;

grant UPDATE (id) on table public.circle_enrollments to postgres;

grant SELECT (id) on table public.circle_enrollments to postgres;

grant REFERENCES (id) on table public.circle_enrollments to postgres;

grant UPDATE (id) on table public.circle_enrollments to service_role;

grant SELECT (id) on table public.circle_enrollments to service_role;

grant REFERENCES (id) on table public.circle_enrollments to service_role;

grant INSERT (id) on table public.circle_enrollments to service_role;

grant INSERT (started_on) on table public.circle_enrollments to authenticated;

grant REFERENCES (started_on) on table public.circle_enrollments to authenticated;

grant SELECT (started_on) on table public.circle_enrollments to authenticated;

grant UPDATE (started_on) on table public.circle_enrollments to authenticated;

grant REFERENCES (started_on) on table public.circle_enrollments to postgres;

grant UPDATE (started_on) on table public.circle_enrollments to postgres;

grant INSERT (started_on) on table public.circle_enrollments to postgres;

grant SELECT (started_on) on table public.circle_enrollments to postgres;

grant REFERENCES (started_on) on table public.circle_enrollments to service_role;

grant UPDATE (started_on) on table public.circle_enrollments to service_role;

grant SELECT (started_on) on table public.circle_enrollments to service_role;

grant INSERT (started_on) on table public.circle_enrollments to service_role;

grant UPDATE (status) on table public.circle_enrollments to authenticated;

grant INSERT (status) on table public.circle_enrollments to authenticated;

grant REFERENCES (status) on table public.circle_enrollments to authenticated;

grant SELECT (status) on table public.circle_enrollments to authenticated;

grant UPDATE (status) on table public.circle_enrollments to postgres;

grant SELECT (status) on table public.circle_enrollments to postgres;

grant INSERT (status) on table public.circle_enrollments to postgres;

grant REFERENCES (status) on table public.circle_enrollments to postgres;

grant UPDATE (status) on table public.circle_enrollments to service_role;

grant REFERENCES (status) on table public.circle_enrollments to service_role;

grant INSERT (status) on table public.circle_enrollments to service_role;

grant SELECT (status) on table public.circle_enrollments to service_role;

grant UPDATE (student_id) on table public.circle_enrollments to authenticated;

grant REFERENCES (student_id) on table public.circle_enrollments to authenticated;

grant INSERT (student_id) on table public.circle_enrollments to authenticated;

grant SELECT (student_id) on table public.circle_enrollments to authenticated;

grant SELECT (student_id) on table public.circle_enrollments to postgres;

grant UPDATE (student_id) on table public.circle_enrollments to postgres;

grant INSERT (student_id) on table public.circle_enrollments to postgres;

grant REFERENCES (student_id) on table public.circle_enrollments to postgres;

grant REFERENCES (student_id) on table public.circle_enrollments to service_role;

grant SELECT (student_id) on table public.circle_enrollments to service_role;

grant UPDATE (student_id) on table public.circle_enrollments to service_role;

grant INSERT (student_id) on table public.circle_enrollments to service_role;

grant INSERT (archived_at) on table public.circles to authenticated;

grant SELECT (archived_at) on table public.circles to authenticated;

grant UPDATE (archived_at) on table public.circles to authenticated;

grant REFERENCES (archived_at) on table public.circles to authenticated;

grant INSERT (archived_at) on table public.circles to postgres;

grant UPDATE (archived_at) on table public.circles to postgres;

grant SELECT (archived_at) on table public.circles to postgres;

grant REFERENCES (archived_at) on table public.circles to postgres;

grant INSERT (archived_at) on table public.circles to service_role;

grant UPDATE (archived_at) on table public.circles to service_role;

grant SELECT (archived_at) on table public.circles to service_role;

grant REFERENCES (archived_at) on table public.circles to service_role;

grant UPDATE (archived_by) on table public.circles to authenticated;

grant SELECT (archived_by) on table public.circles to authenticated;

grant REFERENCES (archived_by) on table public.circles to authenticated;

grant INSERT (archived_by) on table public.circles to authenticated;

grant INSERT (archived_by) on table public.circles to postgres;

grant REFERENCES (archived_by) on table public.circles to postgres;

grant SELECT (archived_by) on table public.circles to postgres;

grant UPDATE (archived_by) on table public.circles to postgres;

grant UPDATE (archived_by) on table public.circles to service_role;

grant SELECT (archived_by) on table public.circles to service_role;

grant REFERENCES (archived_by) on table public.circles to service_role;

grant INSERT (archived_by) on table public.circles to service_role;

grant UPDATE (capacity) on table public.circles to authenticated;

grant SELECT (capacity) on table public.circles to authenticated;

grant REFERENCES (capacity) on table public.circles to authenticated;

grant INSERT (capacity) on table public.circles to authenticated;

grant SELECT (capacity) on table public.circles to postgres;

grant REFERENCES (capacity) on table public.circles to postgres;

grant INSERT (capacity) on table public.circles to postgres;

grant UPDATE (capacity) on table public.circles to postgres;

grant SELECT (capacity) on table public.circles to service_role;

grant REFERENCES (capacity) on table public.circles to service_role;

grant INSERT (capacity) on table public.circles to service_role;

grant UPDATE (capacity) on table public.circles to service_role;

grant SELECT (created_at) on table public.circles to authenticated;

grant INSERT (created_at) on table public.circles to authenticated;

grant REFERENCES (created_at) on table public.circles to authenticated;

grant UPDATE (created_at) on table public.circles to authenticated;

grant INSERT (created_at) on table public.circles to postgres;

grant REFERENCES (created_at) on table public.circles to postgres;

grant SELECT (created_at) on table public.circles to postgres;

grant UPDATE (created_at) on table public.circles to postgres;

grant UPDATE (created_at) on table public.circles to service_role;

grant REFERENCES (created_at) on table public.circles to service_role;

grant SELECT (created_at) on table public.circles to service_role;

grant INSERT (created_at) on table public.circles to service_role;

grant REFERENCES (description) on table public.circles to authenticated;

grant UPDATE (description) on table public.circles to authenticated;

grant SELECT (description) on table public.circles to authenticated;

grant INSERT (description) on table public.circles to authenticated;

grant INSERT (description) on table public.circles to postgres;

grant UPDATE (description) on table public.circles to postgres;

grant SELECT (description) on table public.circles to postgres;

grant REFERENCES (description) on table public.circles to postgres;

grant REFERENCES (description) on table public.circles to service_role;

grant UPDATE (description) on table public.circles to service_role;

grant SELECT (description) on table public.circles to service_role;

grant INSERT (description) on table public.circles to service_role;

grant INSERT (id) on table public.circles to authenticated;

grant REFERENCES (id) on table public.circles to authenticated;

grant SELECT (id) on table public.circles to authenticated;

grant UPDATE (id) on table public.circles to authenticated;

grant INSERT (id) on table public.circles to postgres;

grant UPDATE (id) on table public.circles to postgres;

grant SELECT (id) on table public.circles to postgres;

grant REFERENCES (id) on table public.circles to postgres;

grant SELECT (id) on table public.circles to service_role;

grant UPDATE (id) on table public.circles to service_role;

grant REFERENCES (id) on table public.circles to service_role;

grant INSERT (id) on table public.circles to service_role;

grant INSERT (location) on table public.circles to authenticated;

grant UPDATE (location) on table public.circles to authenticated;

grant SELECT (location) on table public.circles to authenticated;

grant REFERENCES (location) on table public.circles to authenticated;

grant REFERENCES (location) on table public.circles to postgres;

grant UPDATE (location) on table public.circles to postgres;

grant SELECT (location) on table public.circles to postgres;

grant INSERT (location) on table public.circles to postgres;

grant UPDATE (location) on table public.circles to service_role;

grant REFERENCES (location) on table public.circles to service_role;

grant INSERT (location) on table public.circles to service_role;

grant SELECT (location) on table public.circles to service_role;

grant SELECT (name) on table public.circles to authenticated;

grant REFERENCES (name) on table public.circles to authenticated;

grant UPDATE (name) on table public.circles to authenticated;

grant INSERT (name) on table public.circles to authenticated;

grant REFERENCES (name) on table public.circles to postgres;

grant UPDATE (name) on table public.circles to postgres;

grant SELECT (name) on table public.circles to postgres;

grant INSERT (name) on table public.circles to postgres;

grant SELECT (name) on table public.circles to service_role;

grant REFERENCES (name) on table public.circles to service_role;

grant INSERT (name) on table public.circles to service_role;

grant UPDATE (name) on table public.circles to service_role;

grant SELECT (status) on table public.circles to authenticated;

grant UPDATE (status) on table public.circles to authenticated;

grant REFERENCES (status) on table public.circles to authenticated;

grant INSERT (status) on table public.circles to authenticated;

grant UPDATE (status) on table public.circles to postgres;

grant INSERT (status) on table public.circles to postgres;

grant REFERENCES (status) on table public.circles to postgres;

grant SELECT (status) on table public.circles to postgres;

grant SELECT (status) on table public.circles to service_role;

grant REFERENCES (status) on table public.circles to service_role;

grant INSERT (status) on table public.circles to service_role;

grant UPDATE (status) on table public.circles to service_role;

grant REFERENCES (teacher_id) on table public.circles to authenticated;

grant SELECT (teacher_id) on table public.circles to authenticated;

grant INSERT (teacher_id) on table public.circles to authenticated;

grant UPDATE (teacher_id) on table public.circles to authenticated;

grant REFERENCES (teacher_id) on table public.circles to postgres;

grant UPDATE (teacher_id) on table public.circles to postgres;

grant INSERT (teacher_id) on table public.circles to postgres;

grant SELECT (teacher_id) on table public.circles to postgres;

grant UPDATE (teacher_id) on table public.circles to service_role;

grant SELECT (teacher_id) on table public.circles to service_role;

grant REFERENCES (teacher_id) on table public.circles to service_role;

grant INSERT (teacher_id) on table public.circles to service_role;

grant REFERENCES (updated_at) on table public.circles to authenticated;

grant SELECT (updated_at) on table public.circles to authenticated;

grant UPDATE (updated_at) on table public.circles to authenticated;

grant INSERT (updated_at) on table public.circles to authenticated;

grant REFERENCES (updated_at) on table public.circles to postgres;

grant SELECT (updated_at) on table public.circles to postgres;

grant UPDATE (updated_at) on table public.circles to postgres;

grant INSERT (updated_at) on table public.circles to postgres;

grant SELECT (updated_at) on table public.circles to service_role;

grant UPDATE (updated_at) on table public.circles to service_role;

grant REFERENCES (updated_at) on table public.circles to service_role;

grant INSERT (updated_at) on table public.circles to service_role;

grant REFERENCES (circle_id) on table public.evaluations to authenticated;

grant UPDATE (circle_id) on table public.evaluations to authenticated;

grant SELECT (circle_id) on table public.evaluations to authenticated;

grant INSERT (circle_id) on table public.evaluations to authenticated;

grant INSERT (circle_id) on table public.evaluations to postgres;

grant UPDATE (circle_id) on table public.evaluations to postgres;

grant SELECT (circle_id) on table public.evaluations to postgres;

grant REFERENCES (circle_id) on table public.evaluations to postgres;

grant REFERENCES (circle_id) on table public.evaluations to service_role;

grant UPDATE (circle_id) on table public.evaluations to service_role;

grant SELECT (circle_id) on table public.evaluations to service_role;

grant INSERT (circle_id) on table public.evaluations to service_role;

grant UPDATE (client_record_id) on table public.evaluations to authenticated;

grant INSERT (client_record_id) on table public.evaluations to authenticated;

grant REFERENCES (client_record_id) on table public.evaluations to authenticated;

grant SELECT (client_record_id) on table public.evaluations to authenticated;

grant SELECT (client_record_id) on table public.evaluations to postgres;

grant REFERENCES (client_record_id) on table public.evaluations to postgres;

grant INSERT (client_record_id) on table public.evaluations to postgres;

grant UPDATE (client_record_id) on table public.evaluations to postgres;

grant SELECT (client_record_id) on table public.evaluations to service_role;

grant INSERT (client_record_id) on table public.evaluations to service_role;

grant REFERENCES (client_record_id) on table public.evaluations to service_role;

grant UPDATE (client_record_id) on table public.evaluations to service_role;

grant UPDATE (conduct_score) on table public.evaluations to authenticated;

grant INSERT (conduct_score) on table public.evaluations to authenticated;

grant REFERENCES (conduct_score) on table public.evaluations to authenticated;

grant SELECT (conduct_score) on table public.evaluations to authenticated;

grant UPDATE (conduct_score) on table public.evaluations to postgres;

grant INSERT (conduct_score) on table public.evaluations to postgres;

grant REFERENCES (conduct_score) on table public.evaluations to postgres;

grant SELECT (conduct_score) on table public.evaluations to postgres;

grant INSERT (conduct_score) on table public.evaluations to service_role;

grant UPDATE (conduct_score) on table public.evaluations to service_role;

grant SELECT (conduct_score) on table public.evaluations to service_role;

grant REFERENCES (conduct_score) on table public.evaluations to service_role;

grant INSERT (created_at) on table public.evaluations to authenticated;

grant UPDATE (created_at) on table public.evaluations to authenticated;

grant SELECT (created_at) on table public.evaluations to authenticated;

grant REFERENCES (created_at) on table public.evaluations to authenticated;

grant INSERT (created_at) on table public.evaluations to postgres;

grant REFERENCES (created_at) on table public.evaluations to postgres;

grant SELECT (created_at) on table public.evaluations to postgres;

grant UPDATE (created_at) on table public.evaluations to postgres;

grant UPDATE (created_at) on table public.evaluations to service_role;

grant INSERT (created_at) on table public.evaluations to service_role;

grant REFERENCES (created_at) on table public.evaluations to service_role;

grant SELECT (created_at) on table public.evaluations to service_role;

grant UPDATE (evaluation_date) on table public.evaluations to authenticated;

grant SELECT (evaluation_date) on table public.evaluations to authenticated;

grant REFERENCES (evaluation_date) on table public.evaluations to authenticated;

grant INSERT (evaluation_date) on table public.evaluations to authenticated;

grant REFERENCES (evaluation_date) on table public.evaluations to postgres;

grant UPDATE (evaluation_date) on table public.evaluations to postgres;

grant SELECT (evaluation_date) on table public.evaluations to postgres;

grant INSERT (evaluation_date) on table public.evaluations to postgres;

grant UPDATE (evaluation_date) on table public.evaluations to service_role;

grant REFERENCES (evaluation_date) on table public.evaluations to service_role;

grant INSERT (evaluation_date) on table public.evaluations to service_role;

grant SELECT (evaluation_date) on table public.evaluations to service_role;

grant REFERENCES (general_note) on table public.evaluations to authenticated;

grant SELECT (general_note) on table public.evaluations to authenticated;

grant UPDATE (general_note) on table public.evaluations to authenticated;

grant INSERT (general_note) on table public.evaluations to authenticated;

grant INSERT (general_note) on table public.evaluations to postgres;

grant UPDATE (general_note) on table public.evaluations to postgres;

grant SELECT (general_note) on table public.evaluations to postgres;

grant REFERENCES (general_note) on table public.evaluations to postgres;

grant SELECT (general_note) on table public.evaluations to service_role;

grant UPDATE (general_note) on table public.evaluations to service_role;

grant INSERT (general_note) on table public.evaluations to service_role;

grant REFERENCES (general_note) on table public.evaluations to service_role;

grant UPDATE (id) on table public.evaluations to authenticated;

grant INSERT (id) on table public.evaluations to authenticated;

grant REFERENCES (id) on table public.evaluations to authenticated;

grant SELECT (id) on table public.evaluations to authenticated;

grant UPDATE (id) on table public.evaluations to postgres;

grant REFERENCES (id) on table public.evaluations to postgres;

grant INSERT (id) on table public.evaluations to postgres;

grant SELECT (id) on table public.evaluations to postgres;

grant SELECT (id) on table public.evaluations to service_role;

grant INSERT (id) on table public.evaluations to service_role;

grant UPDATE (id) on table public.evaluations to service_role;

grant REFERENCES (id) on table public.evaluations to service_role;

grant SELECT (memorization_score) on table public.evaluations to authenticated;

grant REFERENCES (memorization_score) on table public.evaluations to authenticated;

grant INSERT (memorization_score) on table public.evaluations to authenticated;

grant UPDATE (memorization_score) on table public.evaluations to authenticated;

grant REFERENCES (memorization_score) on table public.evaluations to postgres;

grant SELECT (memorization_score) on table public.evaluations to postgres;

grant UPDATE (memorization_score) on table public.evaluations to postgres;

grant INSERT (memorization_score) on table public.evaluations to postgres;

grant SELECT (memorization_score) on table public.evaluations to service_role;

grant INSERT (memorization_score) on table public.evaluations to service_role;

grant UPDATE (memorization_score) on table public.evaluations to service_role;

grant REFERENCES (memorization_score) on table public.evaluations to service_role;

grant SELECT (recorded_by) on table public.evaluations to authenticated;

grant UPDATE (recorded_by) on table public.evaluations to authenticated;

grant INSERT (recorded_by) on table public.evaluations to authenticated;

grant REFERENCES (recorded_by) on table public.evaluations to authenticated;

grant INSERT (recorded_by) on table public.evaluations to postgres;

grant REFERENCES (recorded_by) on table public.evaluations to postgres;

grant SELECT (recorded_by) on table public.evaluations to postgres;

grant UPDATE (recorded_by) on table public.evaluations to postgres;

grant SELECT (recorded_by) on table public.evaluations to service_role;

grant INSERT (recorded_by) on table public.evaluations to service_role;

grant UPDATE (recorded_by) on table public.evaluations to service_role;

grant REFERENCES (recorded_by) on table public.evaluations to service_role;

grant REFERENCES (revision_score) on table public.evaluations to authenticated;

grant INSERT (revision_score) on table public.evaluations to authenticated;

grant SELECT (revision_score) on table public.evaluations to authenticated;

grant UPDATE (revision_score) on table public.evaluations to authenticated;

grant INSERT (revision_score) on table public.evaluations to postgres;

grant UPDATE (revision_score) on table public.evaluations to postgres;

grant SELECT (revision_score) on table public.evaluations to postgres;

grant REFERENCES (revision_score) on table public.evaluations to postgres;

grant UPDATE (revision_score) on table public.evaluations to service_role;

grant SELECT (revision_score) on table public.evaluations to service_role;

grant REFERENCES (revision_score) on table public.evaluations to service_role;

grant INSERT (revision_score) on table public.evaluations to service_role;

grant INSERT (student_id) on table public.evaluations to authenticated;

grant SELECT (student_id) on table public.evaluations to authenticated;

grant REFERENCES (student_id) on table public.evaluations to authenticated;

grant UPDATE (student_id) on table public.evaluations to authenticated;

grant INSERT (student_id) on table public.evaluations to postgres;

grant REFERENCES (student_id) on table public.evaluations to postgres;

grant SELECT (student_id) on table public.evaluations to postgres;

grant UPDATE (student_id) on table public.evaluations to postgres;

grant INSERT (student_id) on table public.evaluations to service_role;

grant REFERENCES (student_id) on table public.evaluations to service_role;

grant SELECT (student_id) on table public.evaluations to service_role;

grant UPDATE (student_id) on table public.evaluations to service_role;

grant UPDATE (account_key) on table public.guardian_demo_assignments to postgres;

grant SELECT (account_key) on table public.guardian_demo_assignments to postgres;

grant REFERENCES (account_key) on table public.guardian_demo_assignments to postgres;

grant INSERT (account_key) on table public.guardian_demo_assignments to postgres;

grant INSERT (account_key) on table public.guardian_demo_assignments to service_role;

grant UPDATE (account_key) on table public.guardian_demo_assignments to service_role;

grant SELECT (account_key) on table public.guardian_demo_assignments to service_role;

grant REFERENCES (account_key) on table public.guardian_demo_assignments to service_role;

grant REFERENCES (created_at) on table public.guardian_demo_assignments to postgres;

grant UPDATE (created_at) on table public.guardian_demo_assignments to postgres;

grant SELECT (created_at) on table public.guardian_demo_assignments to postgres;

grant INSERT (created_at) on table public.guardian_demo_assignments to postgres;

grant UPDATE (created_at) on table public.guardian_demo_assignments to service_role;

grant SELECT (created_at) on table public.guardian_demo_assignments to service_role;

grant REFERENCES (created_at) on table public.guardian_demo_assignments to service_role;

grant INSERT (created_at) on table public.guardian_demo_assignments to service_role;

grant UPDATE (student_id) on table public.guardian_demo_assignments to postgres;

grant INSERT (student_id) on table public.guardian_demo_assignments to postgres;

grant REFERENCES (student_id) on table public.guardian_demo_assignments to postgres;

grant SELECT (student_id) on table public.guardian_demo_assignments to postgres;

grant UPDATE (student_id) on table public.guardian_demo_assignments to service_role;

grant INSERT (student_id) on table public.guardian_demo_assignments to service_role;

grant REFERENCES (student_id) on table public.guardian_demo_assignments to service_role;

grant SELECT (student_id) on table public.guardian_demo_assignments to service_role;

grant INSERT (created_at) on table public.guardian_students to authenticated;

grant UPDATE (created_at) on table public.guardian_students to authenticated;

grant SELECT (created_at) on table public.guardian_students to authenticated;

grant REFERENCES (created_at) on table public.guardian_students to authenticated;

grant REFERENCES (created_at) on table public.guardian_students to postgres;

grant UPDATE (created_at) on table public.guardian_students to postgres;

grant SELECT (created_at) on table public.guardian_students to postgres;

grant INSERT (created_at) on table public.guardian_students to postgres;

grant INSERT (created_at) on table public.guardian_students to service_role;

grant UPDATE (created_at) on table public.guardian_students to service_role;

grant SELECT (created_at) on table public.guardian_students to service_role;

grant REFERENCES (created_at) on table public.guardian_students to service_role;

grant UPDATE (guardian_id) on table public.guardian_students to authenticated;

grant REFERENCES (guardian_id) on table public.guardian_students to authenticated;

grant INSERT (guardian_id) on table public.guardian_students to authenticated;

grant SELECT (guardian_id) on table public.guardian_students to authenticated;

grant UPDATE (guardian_id) on table public.guardian_students to postgres;

grant SELECT (guardian_id) on table public.guardian_students to postgres;

grant REFERENCES (guardian_id) on table public.guardian_students to postgres;

grant INSERT (guardian_id) on table public.guardian_students to postgres;

grant REFERENCES (guardian_id) on table public.guardian_students to service_role;

grant INSERT (guardian_id) on table public.guardian_students to service_role;

grant UPDATE (guardian_id) on table public.guardian_students to service_role;

grant SELECT (guardian_id) on table public.guardian_students to service_role;

grant INSERT (is_primary) on table public.guardian_students to authenticated;

grant REFERENCES (is_primary) on table public.guardian_students to authenticated;

grant SELECT (is_primary) on table public.guardian_students to authenticated;

grant UPDATE (is_primary) on table public.guardian_students to authenticated;

grant REFERENCES (is_primary) on table public.guardian_students to postgres;

grant UPDATE (is_primary) on table public.guardian_students to postgres;

grant SELECT (is_primary) on table public.guardian_students to postgres;

grant INSERT (is_primary) on table public.guardian_students to postgres;

grant INSERT (is_primary) on table public.guardian_students to service_role;

grant UPDATE (is_primary) on table public.guardian_students to service_role;

grant SELECT (is_primary) on table public.guardian_students to service_role;

grant REFERENCES (is_primary) on table public.guardian_students to service_role;

grant SELECT (relationship) on table public.guardian_students to authenticated;

grant INSERT (relationship) on table public.guardian_students to authenticated;

grant REFERENCES (relationship) on table public.guardian_students to authenticated;

grant UPDATE (relationship) on table public.guardian_students to authenticated;

grant SELECT (relationship) on table public.guardian_students to postgres;

grant INSERT (relationship) on table public.guardian_students to postgres;

grant REFERENCES (relationship) on table public.guardian_students to postgres;

grant UPDATE (relationship) on table public.guardian_students to postgres;

grant INSERT (relationship) on table public.guardian_students to service_role;

grant REFERENCES (relationship) on table public.guardian_students to service_role;

grant SELECT (relationship) on table public.guardian_students to service_role;

grant UPDATE (relationship) on table public.guardian_students to service_role;

grant INSERT (student_id) on table public.guardian_students to authenticated;

grant UPDATE (student_id) on table public.guardian_students to authenticated;

grant SELECT (student_id) on table public.guardian_students to authenticated;

grant REFERENCES (student_id) on table public.guardian_students to authenticated;

grant SELECT (student_id) on table public.guardian_students to postgres;

grant UPDATE (student_id) on table public.guardian_students to postgres;

grant REFERENCES (student_id) on table public.guardian_students to postgres;

grant INSERT (student_id) on table public.guardian_students to postgres;

grant REFERENCES (student_id) on table public.guardian_students to service_role;

grant UPDATE (student_id) on table public.guardian_students to service_role;

grant INSERT (student_id) on table public.guardian_students to service_role;

grant SELECT (student_id) on table public.guardian_students to service_role;

grant SELECT (attempted_at) on table public.login_code_attempts to postgres;

grant INSERT (attempted_at) on table public.login_code_attempts to postgres;

grant REFERENCES (attempted_at) on table public.login_code_attempts to postgres;

grant UPDATE (attempted_at) on table public.login_code_attempts to postgres;

grant INSERT (attempted_at) on table public.login_code_attempts to service_role;

grant UPDATE (attempted_at) on table public.login_code_attempts to service_role;

grant REFERENCES (attempted_at) on table public.login_code_attempts to service_role;

grant SELECT (attempted_at) on table public.login_code_attempts to service_role;

grant REFERENCES (code_hash) on table public.login_code_attempts to postgres;

grant UPDATE (code_hash) on table public.login_code_attempts to postgres;

grant SELECT (code_hash) on table public.login_code_attempts to postgres;

grant INSERT (code_hash) on table public.login_code_attempts to postgres;

grant UPDATE (code_hash) on table public.login_code_attempts to service_role;

grant SELECT (code_hash) on table public.login_code_attempts to service_role;

grant REFERENCES (code_hash) on table public.login_code_attempts to service_role;

grant INSERT (code_hash) on table public.login_code_attempts to service_role;

grant SELECT (id) on table public.login_code_attempts to postgres;

grant UPDATE (id) on table public.login_code_attempts to postgres;

grant INSERT (id) on table public.login_code_attempts to postgres;

grant REFERENCES (id) on table public.login_code_attempts to postgres;

grant SELECT (id) on table public.login_code_attempts to service_role;

grant INSERT (id) on table public.login_code_attempts to service_role;

grant REFERENCES (id) on table public.login_code_attempts to service_role;

grant UPDATE (id) on table public.login_code_attempts to service_role;

grant SELECT (ip_hash) on table public.login_code_attempts to postgres;

grant INSERT (ip_hash) on table public.login_code_attempts to postgres;

grant UPDATE (ip_hash) on table public.login_code_attempts to postgres;

grant REFERENCES (ip_hash) on table public.login_code_attempts to postgres;

grant SELECT (ip_hash) on table public.login_code_attempts to service_role;

grant UPDATE (ip_hash) on table public.login_code_attempts to service_role;

grant INSERT (ip_hash) on table public.login_code_attempts to service_role;

grant REFERENCES (ip_hash) on table public.login_code_attempts to service_role;

grant SELECT (account_key) on table public.login_codes to postgres;

grant INSERT (account_key) on table public.login_codes to postgres;

grant REFERENCES (account_key) on table public.login_codes to postgres;

grant UPDATE (account_key) on table public.login_codes to postgres;

grant INSERT (account_key) on table public.login_codes to service_role;

grant UPDATE (account_key) on table public.login_codes to service_role;

grant SELECT (account_key) on table public.login_codes to service_role;

grant REFERENCES (account_key) on table public.login_codes to service_role;

grant INSERT (assigned_circle_id) on table public.login_codes to postgres;

grant SELECT (assigned_circle_id) on table public.login_codes to postgres;

grant UPDATE (assigned_circle_id) on table public.login_codes to postgres;

grant REFERENCES (assigned_circle_id) on table public.login_codes to postgres;

grant REFERENCES (assigned_circle_id) on table public.login_codes to service_role;

grant INSERT (assigned_circle_id) on table public.login_codes to service_role;

grant SELECT (assigned_circle_id) on table public.login_codes to service_role;

grant UPDATE (assigned_circle_id) on table public.login_codes to service_role;

grant UPDATE (auth_user_id) on table public.login_codes to postgres;

grant SELECT (auth_user_id) on table public.login_codes to postgres;

grant INSERT (auth_user_id) on table public.login_codes to postgres;

grant REFERENCES (auth_user_id) on table public.login_codes to postgres;

grant UPDATE (auth_user_id) on table public.login_codes to service_role;

grant INSERT (auth_user_id) on table public.login_codes to service_role;

grant SELECT (auth_user_id) on table public.login_codes to service_role;

grant REFERENCES (auth_user_id) on table public.login_codes to service_role;

grant INSERT (code_hash) on table public.login_codes to postgres;

grant SELECT (code_hash) on table public.login_codes to postgres;

grant REFERENCES (code_hash) on table public.login_codes to postgres;

grant UPDATE (code_hash) on table public.login_codes to postgres;

grant SELECT (code_hash) on table public.login_codes to service_role;

grant INSERT (code_hash) on table public.login_codes to service_role;

grant REFERENCES (code_hash) on table public.login_codes to service_role;

grant UPDATE (code_hash) on table public.login_codes to service_role;

grant SELECT (created_at) on table public.login_codes to postgres;

grant REFERENCES (created_at) on table public.login_codes to postgres;

grant UPDATE (created_at) on table public.login_codes to postgres;

grant INSERT (created_at) on table public.login_codes to postgres;

grant UPDATE (created_at) on table public.login_codes to service_role;

grant SELECT (created_at) on table public.login_codes to service_role;

grant REFERENCES (created_at) on table public.login_codes to service_role;

grant INSERT (created_at) on table public.login_codes to service_role;

grant REFERENCES (full_name) on table public.login_codes to postgres;

grant SELECT (full_name) on table public.login_codes to postgres;

grant UPDATE (full_name) on table public.login_codes to postgres;

grant INSERT (full_name) on table public.login_codes to postgres;

grant SELECT (full_name) on table public.login_codes to service_role;

grant INSERT (full_name) on table public.login_codes to service_role;

grant REFERENCES (full_name) on table public.login_codes to service_role;

grant UPDATE (full_name) on table public.login_codes to service_role;

grant SELECT (is_active) on table public.login_codes to postgres;

grant UPDATE (is_active) on table public.login_codes to postgres;

grant INSERT (is_active) on table public.login_codes to postgres;

grant REFERENCES (is_active) on table public.login_codes to postgres;

grant INSERT (is_active) on table public.login_codes to service_role;

grant UPDATE (is_active) on table public.login_codes to service_role;

grant SELECT (is_active) on table public.login_codes to service_role;

grant REFERENCES (is_active) on table public.login_codes to service_role;

grant UPDATE (last_used_at) on table public.login_codes to postgres;

grant INSERT (last_used_at) on table public.login_codes to postgres;

grant REFERENCES (last_used_at) on table public.login_codes to postgres;

grant SELECT (last_used_at) on table public.login_codes to postgres;

grant SELECT (last_used_at) on table public.login_codes to service_role;

grant INSERT (last_used_at) on table public.login_codes to service_role;

grant UPDATE (last_used_at) on table public.login_codes to service_role;

grant REFERENCES (last_used_at) on table public.login_codes to service_role;

grant INSERT (role) on table public.login_codes to postgres;

grant REFERENCES (role) on table public.login_codes to postgres;

grant SELECT (role) on table public.login_codes to postgres;

grant UPDATE (role) on table public.login_codes to postgres;

grant REFERENCES (role) on table public.login_codes to service_role;

grant UPDATE (role) on table public.login_codes to service_role;

grant INSERT (role) on table public.login_codes to service_role;

grant SELECT (role) on table public.login_codes to service_role;

grant INSERT (circle_id) on table public.memorization_records to authenticated;

grant REFERENCES (circle_id) on table public.memorization_records to authenticated;

grant SELECT (circle_id) on table public.memorization_records to authenticated;

grant UPDATE (circle_id) on table public.memorization_records to authenticated;

grant SELECT (circle_id) on table public.memorization_records to postgres;

grant UPDATE (circle_id) on table public.memorization_records to postgres;

grant INSERT (circle_id) on table public.memorization_records to postgres;

grant REFERENCES (circle_id) on table public.memorization_records to postgres;

grant INSERT (circle_id) on table public.memorization_records to service_role;

grant REFERENCES (circle_id) on table public.memorization_records to service_role;

grant UPDATE (circle_id) on table public.memorization_records to service_role;

grant SELECT (circle_id) on table public.memorization_records to service_role;

grant INSERT (client_record_id) on table public.memorization_records to authenticated;

grant SELECT (client_record_id) on table public.memorization_records to authenticated;

grant REFERENCES (client_record_id) on table public.memorization_records to authenticated;

grant UPDATE (client_record_id) on table public.memorization_records to authenticated;

grant REFERENCES (client_record_id) on table public.memorization_records to postgres;

grant SELECT (client_record_id) on table public.memorization_records to postgres;

grant UPDATE (client_record_id) on table public.memorization_records to postgres;

grant INSERT (client_record_id) on table public.memorization_records to postgres;

grant REFERENCES (client_record_id) on table public.memorization_records to service_role;

grant SELECT (client_record_id) on table public.memorization_records to service_role;

grant UPDATE (client_record_id) on table public.memorization_records to service_role;

grant INSERT (client_record_id) on table public.memorization_records to service_role;

grant REFERENCES (created_at) on table public.memorization_records to authenticated;

grant SELECT (created_at) on table public.memorization_records to authenticated;

grant INSERT (created_at) on table public.memorization_records to authenticated;

grant UPDATE (created_at) on table public.memorization_records to authenticated;

grant REFERENCES (created_at) on table public.memorization_records to postgres;

grant SELECT (created_at) on table public.memorization_records to postgres;

grant UPDATE (created_at) on table public.memorization_records to postgres;

grant INSERT (created_at) on table public.memorization_records to postgres;

grant REFERENCES (created_at) on table public.memorization_records to service_role;

grant UPDATE (created_at) on table public.memorization_records to service_role;

grant INSERT (created_at) on table public.memorization_records to service_role;

grant SELECT (created_at) on table public.memorization_records to service_role;

grant REFERENCES (from_ayah) on table public.memorization_records to authenticated;

grant SELECT (from_ayah) on table public.memorization_records to authenticated;

grant UPDATE (from_ayah) on table public.memorization_records to authenticated;

grant INSERT (from_ayah) on table public.memorization_records to authenticated;

grant UPDATE (from_ayah) on table public.memorization_records to postgres;

grant SELECT (from_ayah) on table public.memorization_records to postgres;

grant REFERENCES (from_ayah) on table public.memorization_records to postgres;

grant INSERT (from_ayah) on table public.memorization_records to postgres;

grant REFERENCES (from_ayah) on table public.memorization_records to service_role;

grant UPDATE (from_ayah) on table public.memorization_records to service_role;

grant SELECT (from_ayah) on table public.memorization_records to service_role;

grant INSERT (from_ayah) on table public.memorization_records to service_role;

grant SELECT (grade) on table public.memorization_records to authenticated;

grant REFERENCES (grade) on table public.memorization_records to authenticated;

grant UPDATE (grade) on table public.memorization_records to authenticated;

grant INSERT (grade) on table public.memorization_records to authenticated;

grant REFERENCES (grade) on table public.memorization_records to postgres;

grant UPDATE (grade) on table public.memorization_records to postgres;

grant SELECT (grade) on table public.memorization_records to postgres;

grant INSERT (grade) on table public.memorization_records to postgres;

grant INSERT (grade) on table public.memorization_records to service_role;

grant UPDATE (grade) on table public.memorization_records to service_role;

grant SELECT (grade) on table public.memorization_records to service_role;

grant REFERENCES (grade) on table public.memorization_records to service_role;

grant SELECT (id) on table public.memorization_records to authenticated;

grant INSERT (id) on table public.memorization_records to authenticated;

grant REFERENCES (id) on table public.memorization_records to authenticated;

grant UPDATE (id) on table public.memorization_records to authenticated;

grant INSERT (id) on table public.memorization_records to postgres;

grant UPDATE (id) on table public.memorization_records to postgres;

grant SELECT (id) on table public.memorization_records to postgres;

grant REFERENCES (id) on table public.memorization_records to postgres;

grant INSERT (id) on table public.memorization_records to service_role;

grant REFERENCES (id) on table public.memorization_records to service_role;

grant SELECT (id) on table public.memorization_records to service_role;

grant UPDATE (id) on table public.memorization_records to service_role;

grant UPDATE (notes) on table public.memorization_records to authenticated;

grant INSERT (notes) on table public.memorization_records to authenticated;

grant SELECT (notes) on table public.memorization_records to authenticated;

grant REFERENCES (notes) on table public.memorization_records to authenticated;

grant REFERENCES (notes) on table public.memorization_records to postgres;

grant UPDATE (notes) on table public.memorization_records to postgres;

grant SELECT (notes) on table public.memorization_records to postgres;

grant INSERT (notes) on table public.memorization_records to postgres;

grant UPDATE (notes) on table public.memorization_records to service_role;

grant INSERT (notes) on table public.memorization_records to service_role;

grant REFERENCES (notes) on table public.memorization_records to service_role;

grant SELECT (notes) on table public.memorization_records to service_role;

grant INSERT (pages_count) on table public.memorization_records to authenticated;

grant SELECT (pages_count) on table public.memorization_records to authenticated;

grant UPDATE (pages_count) on table public.memorization_records to authenticated;

grant REFERENCES (pages_count) on table public.memorization_records to authenticated;

grant INSERT (pages_count) on table public.memorization_records to postgres;

grant SELECT (pages_count) on table public.memorization_records to postgres;

grant REFERENCES (pages_count) on table public.memorization_records to postgres;

grant UPDATE (pages_count) on table public.memorization_records to postgres;

grant SELECT (pages_count) on table public.memorization_records to service_role;

grant INSERT (pages_count) on table public.memorization_records to service_role;

grant REFERENCES (pages_count) on table public.memorization_records to service_role;

grant UPDATE (pages_count) on table public.memorization_records to service_role;

grant SELECT (record_date) on table public.memorization_records to authenticated;

grant INSERT (record_date) on table public.memorization_records to authenticated;

grant UPDATE (record_date) on table public.memorization_records to authenticated;

grant REFERENCES (record_date) on table public.memorization_records to authenticated;

grant REFERENCES (record_date) on table public.memorization_records to postgres;

grant SELECT (record_date) on table public.memorization_records to postgres;

grant UPDATE (record_date) on table public.memorization_records to postgres;

grant INSERT (record_date) on table public.memorization_records to postgres;

grant SELECT (record_date) on table public.memorization_records to service_role;

grant REFERENCES (record_date) on table public.memorization_records to service_role;

grant UPDATE (record_date) on table public.memorization_records to service_role;

grant INSERT (record_date) on table public.memorization_records to service_role;

grant UPDATE (record_type) on table public.memorization_records to authenticated;

grant INSERT (record_type) on table public.memorization_records to authenticated;

grant REFERENCES (record_type) on table public.memorization_records to authenticated;

grant SELECT (record_type) on table public.memorization_records to authenticated;

grant INSERT (record_type) on table public.memorization_records to postgres;

grant UPDATE (record_type) on table public.memorization_records to postgres;

grant SELECT (record_type) on table public.memorization_records to postgres;

grant REFERENCES (record_type) on table public.memorization_records to postgres;

grant INSERT (record_type) on table public.memorization_records to service_role;

grant REFERENCES (record_type) on table public.memorization_records to service_role;

grant UPDATE (record_type) on table public.memorization_records to service_role;

grant SELECT (record_type) on table public.memorization_records to service_role;

grant UPDATE (recorded_by) on table public.memorization_records to authenticated;

grant REFERENCES (recorded_by) on table public.memorization_records to authenticated;

grant INSERT (recorded_by) on table public.memorization_records to authenticated;

grant SELECT (recorded_by) on table public.memorization_records to authenticated;

grant UPDATE (recorded_by) on table public.memorization_records to postgres;

grant INSERT (recorded_by) on table public.memorization_records to postgres;

grant REFERENCES (recorded_by) on table public.memorization_records to postgres;

grant SELECT (recorded_by) on table public.memorization_records to postgres;

grant UPDATE (recorded_by) on table public.memorization_records to service_role;

grant SELECT (recorded_by) on table public.memorization_records to service_role;

grant REFERENCES (recorded_by) on table public.memorization_records to service_role;

grant INSERT (recorded_by) on table public.memorization_records to service_role;

grant INSERT (student_id) on table public.memorization_records to authenticated;

grant UPDATE (student_id) on table public.memorization_records to authenticated;

grant SELECT (student_id) on table public.memorization_records to authenticated;

grant REFERENCES (student_id) on table public.memorization_records to authenticated;

grant SELECT (student_id) on table public.memorization_records to postgres;

grant REFERENCES (student_id) on table public.memorization_records to postgres;

grant INSERT (student_id) on table public.memorization_records to postgres;

grant UPDATE (student_id) on table public.memorization_records to postgres;

grant REFERENCES (student_id) on table public.memorization_records to service_role;

grant SELECT (student_id) on table public.memorization_records to service_role;

grant UPDATE (student_id) on table public.memorization_records to service_role;

grant INSERT (student_id) on table public.memorization_records to service_role;

grant INSERT (surah_name) on table public.memorization_records to authenticated;

grant REFERENCES (surah_name) on table public.memorization_records to authenticated;

grant SELECT (surah_name) on table public.memorization_records to authenticated;

grant UPDATE (surah_name) on table public.memorization_records to authenticated;

grant REFERENCES (surah_name) on table public.memorization_records to postgres;

grant UPDATE (surah_name) on table public.memorization_records to postgres;

grant INSERT (surah_name) on table public.memorization_records to postgres;

grant SELECT (surah_name) on table public.memorization_records to postgres;

grant REFERENCES (surah_name) on table public.memorization_records to service_role;

grant INSERT (surah_name) on table public.memorization_records to service_role;

grant UPDATE (surah_name) on table public.memorization_records to service_role;

grant SELECT (surah_name) on table public.memorization_records to service_role;

grant REFERENCES (to_ayah) on table public.memorization_records to authenticated;

grant INSERT (to_ayah) on table public.memorization_records to authenticated;

grant SELECT (to_ayah) on table public.memorization_records to authenticated;

grant UPDATE (to_ayah) on table public.memorization_records to authenticated;

grant UPDATE (to_ayah) on table public.memorization_records to postgres;

grant INSERT (to_ayah) on table public.memorization_records to postgres;

grant REFERENCES (to_ayah) on table public.memorization_records to postgres;

grant SELECT (to_ayah) on table public.memorization_records to postgres;

grant UPDATE (to_ayah) on table public.memorization_records to service_role;

grant INSERT (to_ayah) on table public.memorization_records to service_role;

grant REFERENCES (to_ayah) on table public.memorization_records to service_role;

grant SELECT (to_ayah) on table public.memorization_records to service_role;

grant SELECT (created_at) on table public.monthly_guardian_reports to anon;

grant UPDATE (created_at) on table public.monthly_guardian_reports to anon;

grant REFERENCES (created_at) on table public.monthly_guardian_reports to anon;

grant INSERT (created_at) on table public.monthly_guardian_reports to anon;

grant UPDATE (created_at) on table public.monthly_guardian_reports to authenticated;

grant SELECT (created_at) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (created_at) on table public.monthly_guardian_reports to authenticated;

grant INSERT (created_at) on table public.monthly_guardian_reports to authenticated;

grant SELECT (created_at) on table public.monthly_guardian_reports to postgres;

grant UPDATE (created_at) on table public.monthly_guardian_reports to postgres;

grant INSERT (created_at) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (created_at) on table public.monthly_guardian_reports to postgres;

grant SELECT (created_at) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (created_at) on table public.monthly_guardian_reports to service_role;

grant INSERT (created_at) on table public.monthly_guardian_reports to service_role;

grant UPDATE (created_at) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (generated_at) on table public.monthly_guardian_reports to anon;

grant SELECT (generated_at) on table public.monthly_guardian_reports to anon;

grant INSERT (generated_at) on table public.monthly_guardian_reports to anon;

grant UPDATE (generated_at) on table public.monthly_guardian_reports to anon;

grant UPDATE (generated_at) on table public.monthly_guardian_reports to authenticated;

grant SELECT (generated_at) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (generated_at) on table public.monthly_guardian_reports to authenticated;

grant INSERT (generated_at) on table public.monthly_guardian_reports to authenticated;

grant INSERT (generated_at) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (generated_at) on table public.monthly_guardian_reports to postgres;

grant SELECT (generated_at) on table public.monthly_guardian_reports to postgres;

grant UPDATE (generated_at) on table public.monthly_guardian_reports to postgres;

grant UPDATE (generated_at) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (generated_at) on table public.monthly_guardian_reports to service_role;

grant SELECT (generated_at) on table public.monthly_guardian_reports to service_role;

grant INSERT (generated_at) on table public.monthly_guardian_reports to service_role;

grant UPDATE (guardian_id) on table public.monthly_guardian_reports to anon;

grant SELECT (guardian_id) on table public.monthly_guardian_reports to anon;

grant REFERENCES (guardian_id) on table public.monthly_guardian_reports to anon;

grant INSERT (guardian_id) on table public.monthly_guardian_reports to anon;

grant INSERT (guardian_id) on table public.monthly_guardian_reports to authenticated;

grant UPDATE (guardian_id) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (guardian_id) on table public.monthly_guardian_reports to authenticated;

grant SELECT (guardian_id) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (guardian_id) on table public.monthly_guardian_reports to postgres;

grant INSERT (guardian_id) on table public.monthly_guardian_reports to postgres;

grant UPDATE (guardian_id) on table public.monthly_guardian_reports to postgres;

grant SELECT (guardian_id) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (guardian_id) on table public.monthly_guardian_reports to service_role;

grant UPDATE (guardian_id) on table public.monthly_guardian_reports to service_role;

grant INSERT (guardian_id) on table public.monthly_guardian_reports to service_role;

grant SELECT (guardian_id) on table public.monthly_guardian_reports to service_role;

grant UPDATE (id) on table public.monthly_guardian_reports to anon;

grant SELECT (id) on table public.monthly_guardian_reports to anon;

grant REFERENCES (id) on table public.monthly_guardian_reports to anon;

grant INSERT (id) on table public.monthly_guardian_reports to anon;

grant UPDATE (id) on table public.monthly_guardian_reports to authenticated;

grant SELECT (id) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (id) on table public.monthly_guardian_reports to authenticated;

grant INSERT (id) on table public.monthly_guardian_reports to authenticated;

grant UPDATE (id) on table public.monthly_guardian_reports to postgres;

grant INSERT (id) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (id) on table public.monthly_guardian_reports to postgres;

grant SELECT (id) on table public.monthly_guardian_reports to postgres;

grant UPDATE (id) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (id) on table public.monthly_guardian_reports to service_role;

grant SELECT (id) on table public.monthly_guardian_reports to service_role;

grant INSERT (id) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (report_month) on table public.monthly_guardian_reports to anon;

grant SELECT (report_month) on table public.monthly_guardian_reports to anon;

grant UPDATE (report_month) on table public.monthly_guardian_reports to anon;

grant INSERT (report_month) on table public.monthly_guardian_reports to anon;

grant REFERENCES (report_month) on table public.monthly_guardian_reports to authenticated;

grant SELECT (report_month) on table public.monthly_guardian_reports to authenticated;

grant UPDATE (report_month) on table public.monthly_guardian_reports to authenticated;

grant INSERT (report_month) on table public.monthly_guardian_reports to authenticated;

grant INSERT (report_month) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (report_month) on table public.monthly_guardian_reports to postgres;

grant SELECT (report_month) on table public.monthly_guardian_reports to postgres;

grant UPDATE (report_month) on table public.monthly_guardian_reports to postgres;

grant SELECT (report_month) on table public.monthly_guardian_reports to service_role;

grant INSERT (report_month) on table public.monthly_guardian_reports to service_role;

grant UPDATE (report_month) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (report_month) on table public.monthly_guardian_reports to service_role;

grant INSERT (student_id) on table public.monthly_guardian_reports to anon;

grant UPDATE (student_id) on table public.monthly_guardian_reports to anon;

grant SELECT (student_id) on table public.monthly_guardian_reports to anon;

grant REFERENCES (student_id) on table public.monthly_guardian_reports to anon;

grant SELECT (student_id) on table public.monthly_guardian_reports to authenticated;

grant UPDATE (student_id) on table public.monthly_guardian_reports to authenticated;

grant INSERT (student_id) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (student_id) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (student_id) on table public.monthly_guardian_reports to postgres;

grant UPDATE (student_id) on table public.monthly_guardian_reports to postgres;

grant SELECT (student_id) on table public.monthly_guardian_reports to postgres;

grant INSERT (student_id) on table public.monthly_guardian_reports to postgres;

grant SELECT (student_id) on table public.monthly_guardian_reports to service_role;

grant INSERT (student_id) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (student_id) on table public.monthly_guardian_reports to service_role;

grant UPDATE (student_id) on table public.monthly_guardian_reports to service_role;

grant UPDATE (summary) on table public.monthly_guardian_reports to anon;

grant INSERT (summary) on table public.monthly_guardian_reports to anon;

grant REFERENCES (summary) on table public.monthly_guardian_reports to anon;

grant SELECT (summary) on table public.monthly_guardian_reports to anon;

grant UPDATE (summary) on table public.monthly_guardian_reports to authenticated;

grant INSERT (summary) on table public.monthly_guardian_reports to authenticated;

grant REFERENCES (summary) on table public.monthly_guardian_reports to authenticated;

grant SELECT (summary) on table public.monthly_guardian_reports to authenticated;

grant SELECT (summary) on table public.monthly_guardian_reports to postgres;

grant INSERT (summary) on table public.monthly_guardian_reports to postgres;

grant REFERENCES (summary) on table public.monthly_guardian_reports to postgres;

grant UPDATE (summary) on table public.monthly_guardian_reports to postgres;

grant INSERT (summary) on table public.monthly_guardian_reports to service_role;

grant SELECT (summary) on table public.monthly_guardian_reports to service_role;

grant REFERENCES (summary) on table public.monthly_guardian_reports to service_role;

grant UPDATE (summary) on table public.monthly_guardian_reports to service_role;

grant INSERT (attempts) on table public.notification_deliveries to anon;

grant UPDATE (attempts) on table public.notification_deliveries to anon;

grant SELECT (attempts) on table public.notification_deliveries to anon;

grant REFERENCES (attempts) on table public.notification_deliveries to anon;

grant UPDATE (attempts) on table public.notification_deliveries to authenticated;

grant SELECT (attempts) on table public.notification_deliveries to authenticated;

grant REFERENCES (attempts) on table public.notification_deliveries to authenticated;

grant INSERT (attempts) on table public.notification_deliveries to authenticated;

grant UPDATE (attempts) on table public.notification_deliveries to postgres;

grant SELECT (attempts) on table public.notification_deliveries to postgres;

grant REFERENCES (attempts) on table public.notification_deliveries to postgres;

grant INSERT (attempts) on table public.notification_deliveries to postgres;

grant INSERT (attempts) on table public.notification_deliveries to service_role;

grant REFERENCES (attempts) on table public.notification_deliveries to service_role;

grant SELECT (attempts) on table public.notification_deliveries to service_role;

grant UPDATE (attempts) on table public.notification_deliveries to service_role;

grant REFERENCES (channel) on table public.notification_deliveries to anon;

grant SELECT (channel) on table public.notification_deliveries to anon;

grant UPDATE (channel) on table public.notification_deliveries to anon;

grant INSERT (channel) on table public.notification_deliveries to anon;

grant INSERT (channel) on table public.notification_deliveries to authenticated;

grant UPDATE (channel) on table public.notification_deliveries to authenticated;

grant REFERENCES (channel) on table public.notification_deliveries to authenticated;

grant SELECT (channel) on table public.notification_deliveries to authenticated;

grant UPDATE (channel) on table public.notification_deliveries to postgres;

grant INSERT (channel) on table public.notification_deliveries to postgres;

grant REFERENCES (channel) on table public.notification_deliveries to postgres;

grant SELECT (channel) on table public.notification_deliveries to postgres;

grant SELECT (channel) on table public.notification_deliveries to service_role;

grant REFERENCES (channel) on table public.notification_deliveries to service_role;

grant INSERT (channel) on table public.notification_deliveries to service_role;

grant UPDATE (channel) on table public.notification_deliveries to service_role;

grant INSERT (created_at) on table public.notification_deliveries to anon;

grant SELECT (created_at) on table public.notification_deliveries to anon;

grant UPDATE (created_at) on table public.notification_deliveries to anon;

grant REFERENCES (created_at) on table public.notification_deliveries to anon;

grant INSERT (created_at) on table public.notification_deliveries to authenticated;

grant SELECT (created_at) on table public.notification_deliveries to authenticated;

grant UPDATE (created_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (created_at) on table public.notification_deliveries to authenticated;

grant UPDATE (created_at) on table public.notification_deliveries to postgres;

grant SELECT (created_at) on table public.notification_deliveries to postgres;

grant REFERENCES (created_at) on table public.notification_deliveries to postgres;

grant INSERT (created_at) on table public.notification_deliveries to postgres;

grant SELECT (created_at) on table public.notification_deliveries to service_role;

grant UPDATE (created_at) on table public.notification_deliveries to service_role;

grant REFERENCES (created_at) on table public.notification_deliveries to service_role;

grant INSERT (created_at) on table public.notification_deliveries to service_role;

grant REFERENCES (delivered_at) on table public.notification_deliveries to anon;

grant UPDATE (delivered_at) on table public.notification_deliveries to anon;

grant INSERT (delivered_at) on table public.notification_deliveries to anon;

grant SELECT (delivered_at) on table public.notification_deliveries to anon;

grant SELECT (delivered_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (delivered_at) on table public.notification_deliveries to authenticated;

grant INSERT (delivered_at) on table public.notification_deliveries to authenticated;

grant UPDATE (delivered_at) on table public.notification_deliveries to authenticated;

grant INSERT (delivered_at) on table public.notification_deliveries to postgres;

grant REFERENCES (delivered_at) on table public.notification_deliveries to postgres;

grant UPDATE (delivered_at) on table public.notification_deliveries to postgres;

grant SELECT (delivered_at) on table public.notification_deliveries to postgres;

grant INSERT (delivered_at) on table public.notification_deliveries to service_role;

grant SELECT (delivered_at) on table public.notification_deliveries to service_role;

grant REFERENCES (delivered_at) on table public.notification_deliveries to service_role;

grant UPDATE (delivered_at) on table public.notification_deliveries to service_role;

grant INSERT (failed_at) on table public.notification_deliveries to anon;

grant REFERENCES (failed_at) on table public.notification_deliveries to anon;

grant SELECT (failed_at) on table public.notification_deliveries to anon;

grant UPDATE (failed_at) on table public.notification_deliveries to anon;

grant SELECT (failed_at) on table public.notification_deliveries to authenticated;

grant UPDATE (failed_at) on table public.notification_deliveries to authenticated;

grant INSERT (failed_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (failed_at) on table public.notification_deliveries to authenticated;

grant INSERT (failed_at) on table public.notification_deliveries to postgres;

grant REFERENCES (failed_at) on table public.notification_deliveries to postgres;

grant SELECT (failed_at) on table public.notification_deliveries to postgres;

grant UPDATE (failed_at) on table public.notification_deliveries to postgres;

grant INSERT (failed_at) on table public.notification_deliveries to service_role;

grant UPDATE (failed_at) on table public.notification_deliveries to service_role;

grant SELECT (failed_at) on table public.notification_deliveries to service_role;

grant REFERENCES (failed_at) on table public.notification_deliveries to service_role;

grant SELECT (id) on table public.notification_deliveries to anon;

grant REFERENCES (id) on table public.notification_deliveries to anon;

grant UPDATE (id) on table public.notification_deliveries to anon;

grant INSERT (id) on table public.notification_deliveries to anon;

grant REFERENCES (id) on table public.notification_deliveries to authenticated;

grant UPDATE (id) on table public.notification_deliveries to authenticated;

grant SELECT (id) on table public.notification_deliveries to authenticated;

grant INSERT (id) on table public.notification_deliveries to authenticated;

grant SELECT (id) on table public.notification_deliveries to postgres;

grant REFERENCES (id) on table public.notification_deliveries to postgres;

grant UPDATE (id) on table public.notification_deliveries to postgres;

grant INSERT (id) on table public.notification_deliveries to postgres;

grant INSERT (id) on table public.notification_deliveries to service_role;

grant UPDATE (id) on table public.notification_deliveries to service_role;

grant REFERENCES (id) on table public.notification_deliveries to service_role;

grant SELECT (id) on table public.notification_deliveries to service_role;

grant REFERENCES (last_error) on table public.notification_deliveries to anon;

grant UPDATE (last_error) on table public.notification_deliveries to anon;

grant SELECT (last_error) on table public.notification_deliveries to anon;

grant INSERT (last_error) on table public.notification_deliveries to anon;

grant INSERT (last_error) on table public.notification_deliveries to authenticated;

grant REFERENCES (last_error) on table public.notification_deliveries to authenticated;

grant UPDATE (last_error) on table public.notification_deliveries to authenticated;

grant SELECT (last_error) on table public.notification_deliveries to authenticated;

grant SELECT (last_error) on table public.notification_deliveries to postgres;

grant INSERT (last_error) on table public.notification_deliveries to postgres;

grant REFERENCES (last_error) on table public.notification_deliveries to postgres;

grant UPDATE (last_error) on table public.notification_deliveries to postgres;

grant INSERT (last_error) on table public.notification_deliveries to service_role;

grant UPDATE (last_error) on table public.notification_deliveries to service_role;

grant SELECT (last_error) on table public.notification_deliveries to service_role;

grant REFERENCES (last_error) on table public.notification_deliveries to service_role;

grant REFERENCES (notification_id) on table public.notification_deliveries to anon;

grant INSERT (notification_id) on table public.notification_deliveries to anon;

grant SELECT (notification_id) on table public.notification_deliveries to anon;

grant UPDATE (notification_id) on table public.notification_deliveries to anon;

grant SELECT (notification_id) on table public.notification_deliveries to authenticated;

grant INSERT (notification_id) on table public.notification_deliveries to authenticated;

grant UPDATE (notification_id) on table public.notification_deliveries to authenticated;

grant REFERENCES (notification_id) on table public.notification_deliveries to authenticated;

grant REFERENCES (notification_id) on table public.notification_deliveries to postgres;

grant UPDATE (notification_id) on table public.notification_deliveries to postgres;

grant INSERT (notification_id) on table public.notification_deliveries to postgres;

grant SELECT (notification_id) on table public.notification_deliveries to postgres;

grant REFERENCES (notification_id) on table public.notification_deliveries to service_role;

grant UPDATE (notification_id) on table public.notification_deliveries to service_role;

grant INSERT (notification_id) on table public.notification_deliveries to service_role;

grant SELECT (notification_id) on table public.notification_deliveries to service_role;

grant SELECT (provider) on table public.notification_deliveries to anon;

grant INSERT (provider) on table public.notification_deliveries to anon;

grant UPDATE (provider) on table public.notification_deliveries to anon;

grant REFERENCES (provider) on table public.notification_deliveries to anon;

grant SELECT (provider) on table public.notification_deliveries to authenticated;

grant INSERT (provider) on table public.notification_deliveries to authenticated;

grant REFERENCES (provider) on table public.notification_deliveries to authenticated;

grant UPDATE (provider) on table public.notification_deliveries to authenticated;

grant INSERT (provider) on table public.notification_deliveries to postgres;

grant UPDATE (provider) on table public.notification_deliveries to postgres;

grant SELECT (provider) on table public.notification_deliveries to postgres;

grant REFERENCES (provider) on table public.notification_deliveries to postgres;

grant SELECT (provider) on table public.notification_deliveries to service_role;

grant INSERT (provider) on table public.notification_deliveries to service_role;

grant UPDATE (provider) on table public.notification_deliveries to service_role;

grant REFERENCES (provider) on table public.notification_deliveries to service_role;

grant REFERENCES (provider_message_id) on table public.notification_deliveries to anon;

grant INSERT (provider_message_id) on table public.notification_deliveries to anon;

grant UPDATE (provider_message_id) on table public.notification_deliveries to anon;

grant SELECT (provider_message_id) on table public.notification_deliveries to anon;

grant REFERENCES (provider_message_id) on table public.notification_deliveries to authenticated;

grant UPDATE (provider_message_id) on table public.notification_deliveries to authenticated;

grant SELECT (provider_message_id) on table public.notification_deliveries to authenticated;

grant INSERT (provider_message_id) on table public.notification_deliveries to authenticated;

grant INSERT (provider_message_id) on table public.notification_deliveries to postgres;

grant REFERENCES (provider_message_id) on table public.notification_deliveries to postgres;

grant UPDATE (provider_message_id) on table public.notification_deliveries to postgres;

grant SELECT (provider_message_id) on table public.notification_deliveries to postgres;

grant UPDATE (provider_message_id) on table public.notification_deliveries to service_role;

grant INSERT (provider_message_id) on table public.notification_deliveries to service_role;

grant REFERENCES (provider_message_id) on table public.notification_deliveries to service_role;

grant SELECT (provider_message_id) on table public.notification_deliveries to service_role;

grant REFERENCES (queued_at) on table public.notification_deliveries to anon;

grant INSERT (queued_at) on table public.notification_deliveries to anon;

grant SELECT (queued_at) on table public.notification_deliveries to anon;

grant UPDATE (queued_at) on table public.notification_deliveries to anon;

grant REFERENCES (queued_at) on table public.notification_deliveries to authenticated;

grant UPDATE (queued_at) on table public.notification_deliveries to authenticated;

grant SELECT (queued_at) on table public.notification_deliveries to authenticated;

grant INSERT (queued_at) on table public.notification_deliveries to authenticated;

grant UPDATE (queued_at) on table public.notification_deliveries to postgres;

grant SELECT (queued_at) on table public.notification_deliveries to postgres;

grant REFERENCES (queued_at) on table public.notification_deliveries to postgres;

grant INSERT (queued_at) on table public.notification_deliveries to postgres;

grant REFERENCES (queued_at) on table public.notification_deliveries to service_role;

grant UPDATE (queued_at) on table public.notification_deliveries to service_role;

grant INSERT (queued_at) on table public.notification_deliveries to service_role;

grant SELECT (queued_at) on table public.notification_deliveries to service_role;

grant SELECT (read_at) on table public.notification_deliveries to anon;

grant INSERT (read_at) on table public.notification_deliveries to anon;

grant UPDATE (read_at) on table public.notification_deliveries to anon;

grant REFERENCES (read_at) on table public.notification_deliveries to anon;

grant SELECT (read_at) on table public.notification_deliveries to authenticated;

grant INSERT (read_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (read_at) on table public.notification_deliveries to authenticated;

grant UPDATE (read_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (read_at) on table public.notification_deliveries to postgres;

grant INSERT (read_at) on table public.notification_deliveries to postgres;

grant UPDATE (read_at) on table public.notification_deliveries to postgres;

grant SELECT (read_at) on table public.notification_deliveries to postgres;

grant SELECT (read_at) on table public.notification_deliveries to service_role;

grant UPDATE (read_at) on table public.notification_deliveries to service_role;

grant INSERT (read_at) on table public.notification_deliveries to service_role;

grant REFERENCES (read_at) on table public.notification_deliveries to service_role;

grant SELECT (recipient_id) on table public.notification_deliveries to anon;

grant INSERT (recipient_id) on table public.notification_deliveries to anon;

grant REFERENCES (recipient_id) on table public.notification_deliveries to anon;

grant UPDATE (recipient_id) on table public.notification_deliveries to anon;

grant UPDATE (recipient_id) on table public.notification_deliveries to authenticated;

grant INSERT (recipient_id) on table public.notification_deliveries to authenticated;

grant REFERENCES (recipient_id) on table public.notification_deliveries to authenticated;

grant SELECT (recipient_id) on table public.notification_deliveries to authenticated;

grant REFERENCES (recipient_id) on table public.notification_deliveries to postgres;

grant UPDATE (recipient_id) on table public.notification_deliveries to postgres;

grant SELECT (recipient_id) on table public.notification_deliveries to postgres;

grant INSERT (recipient_id) on table public.notification_deliveries to postgres;

grant REFERENCES (recipient_id) on table public.notification_deliveries to service_role;

grant UPDATE (recipient_id) on table public.notification_deliveries to service_role;

grant SELECT (recipient_id) on table public.notification_deliveries to service_role;

grant INSERT (recipient_id) on table public.notification_deliveries to service_role;

grant SELECT (recipient_phone) on table public.notification_deliveries to anon;

grant UPDATE (recipient_phone) on table public.notification_deliveries to anon;

grant INSERT (recipient_phone) on table public.notification_deliveries to anon;

grant REFERENCES (recipient_phone) on table public.notification_deliveries to anon;

grant INSERT (recipient_phone) on table public.notification_deliveries to authenticated;

grant UPDATE (recipient_phone) on table public.notification_deliveries to authenticated;

grant SELECT (recipient_phone) on table public.notification_deliveries to authenticated;

grant REFERENCES (recipient_phone) on table public.notification_deliveries to authenticated;

grant INSERT (recipient_phone) on table public.notification_deliveries to postgres;

grant REFERENCES (recipient_phone) on table public.notification_deliveries to postgres;

grant SELECT (recipient_phone) on table public.notification_deliveries to postgres;

grant UPDATE (recipient_phone) on table public.notification_deliveries to postgres;

grant UPDATE (recipient_phone) on table public.notification_deliveries to service_role;

grant INSERT (recipient_phone) on table public.notification_deliveries to service_role;

grant REFERENCES (recipient_phone) on table public.notification_deliveries to service_role;

grant SELECT (recipient_phone) on table public.notification_deliveries to service_role;

grant UPDATE (sent_at) on table public.notification_deliveries to anon;

grant REFERENCES (sent_at) on table public.notification_deliveries to anon;

grant INSERT (sent_at) on table public.notification_deliveries to anon;

grant SELECT (sent_at) on table public.notification_deliveries to anon;

grant INSERT (sent_at) on table public.notification_deliveries to authenticated;

grant REFERENCES (sent_at) on table public.notification_deliveries to authenticated;

grant UPDATE (sent_at) on table public.notification_deliveries to authenticated;

grant SELECT (sent_at) on table public.notification_deliveries to authenticated;

grant INSERT (sent_at) on table public.notification_deliveries to postgres;

grant UPDATE (sent_at) on table public.notification_deliveries to postgres;

grant SELECT (sent_at) on table public.notification_deliveries to postgres;

grant REFERENCES (sent_at) on table public.notification_deliveries to postgres;

grant SELECT (sent_at) on table public.notification_deliveries to service_role;

grant UPDATE (sent_at) on table public.notification_deliveries to service_role;

grant INSERT (sent_at) on table public.notification_deliveries to service_role;

grant REFERENCES (sent_at) on table public.notification_deliveries to service_role;

grant REFERENCES (status) on table public.notification_deliveries to anon;

grant INSERT (status) on table public.notification_deliveries to anon;

grant UPDATE (status) on table public.notification_deliveries to anon;

grant SELECT (status) on table public.notification_deliveries to anon;

grant INSERT (status) on table public.notification_deliveries to authenticated;

grant REFERENCES (status) on table public.notification_deliveries to authenticated;

grant SELECT (status) on table public.notification_deliveries to authenticated;

grant UPDATE (status) on table public.notification_deliveries to authenticated;

grant REFERENCES (status) on table public.notification_deliveries to postgres;

grant SELECT (status) on table public.notification_deliveries to postgres;

grant INSERT (status) on table public.notification_deliveries to postgres;

grant UPDATE (status) on table public.notification_deliveries to postgres;

grant UPDATE (status) on table public.notification_deliveries to service_role;

grant REFERENCES (status) on table public.notification_deliveries to service_role;

grant INSERT (status) on table public.notification_deliveries to service_role;

grant SELECT (status) on table public.notification_deliveries to service_role;

grant REFERENCES (updated_at) on table public.notification_deliveries to anon;

grant UPDATE (updated_at) on table public.notification_deliveries to anon;

grant INSERT (updated_at) on table public.notification_deliveries to anon;

grant SELECT (updated_at) on table public.notification_deliveries to anon;

grant REFERENCES (updated_at) on table public.notification_deliveries to authenticated;

grant INSERT (updated_at) on table public.notification_deliveries to authenticated;

grant UPDATE (updated_at) on table public.notification_deliveries to authenticated;

grant SELECT (updated_at) on table public.notification_deliveries to authenticated;

grant SELECT (updated_at) on table public.notification_deliveries to postgres;

grant UPDATE (updated_at) on table public.notification_deliveries to postgres;

grant INSERT (updated_at) on table public.notification_deliveries to postgres;

grant REFERENCES (updated_at) on table public.notification_deliveries to postgres;

grant SELECT (updated_at) on table public.notification_deliveries to service_role;

grant UPDATE (updated_at) on table public.notification_deliveries to service_role;

grant REFERENCES (updated_at) on table public.notification_deliveries to service_role;

grant INSERT (updated_at) on table public.notification_deliveries to service_role;

grant REFERENCES (body) on table public.notifications to authenticated;

grant INSERT (body) on table public.notifications to authenticated;

grant SELECT (body) on table public.notifications to authenticated;

grant REFERENCES (body) on table public.notifications to postgres;

grant INSERT (body) on table public.notifications to postgres;

grant SELECT (body) on table public.notifications to postgres;

grant UPDATE (body) on table public.notifications to postgres;

grant UPDATE (body) on table public.notifications to service_role;

grant SELECT (body) on table public.notifications to service_role;

grant INSERT (body) on table public.notifications to service_role;

grant REFERENCES (body) on table public.notifications to service_role;

grant REFERENCES (category) on table public.notifications to authenticated;

grant SELECT (category) on table public.notifications to authenticated;

grant INSERT (category) on table public.notifications to authenticated;

grant REFERENCES (category) on table public.notifications to postgres;

grant INSERT (category) on table public.notifications to postgres;

grant UPDATE (category) on table public.notifications to postgres;

grant SELECT (category) on table public.notifications to postgres;

grant UPDATE (category) on table public.notifications to service_role;

grant SELECT (category) on table public.notifications to service_role;

grant REFERENCES (category) on table public.notifications to service_role;

grant INSERT (category) on table public.notifications to service_role;

grant SELECT (channel) on table public.notifications to authenticated;

grant INSERT (channel) on table public.notifications to authenticated;

grant REFERENCES (channel) on table public.notifications to authenticated;

grant UPDATE (channel) on table public.notifications to postgres;

grant INSERT (channel) on table public.notifications to postgres;

grant REFERENCES (channel) on table public.notifications to postgres;

grant SELECT (channel) on table public.notifications to postgres;

grant INSERT (channel) on table public.notifications to service_role;

grant UPDATE (channel) on table public.notifications to service_role;

grant SELECT (channel) on table public.notifications to service_role;

grant REFERENCES (channel) on table public.notifications to service_role;

grant INSERT (created_at) on table public.notifications to authenticated;

grant SELECT (created_at) on table public.notifications to authenticated;

grant REFERENCES (created_at) on table public.notifications to authenticated;

grant UPDATE (created_at) on table public.notifications to postgres;

grant REFERENCES (created_at) on table public.notifications to postgres;

grant INSERT (created_at) on table public.notifications to postgres;

grant SELECT (created_at) on table public.notifications to postgres;

grant SELECT (created_at) on table public.notifications to service_role;

grant INSERT (created_at) on table public.notifications to service_role;

grant REFERENCES (created_at) on table public.notifications to service_role;

grant UPDATE (created_at) on table public.notifications to service_role;

grant INSERT (id) on table public.notifications to authenticated;

grant SELECT (id) on table public.notifications to authenticated;

grant REFERENCES (id) on table public.notifications to authenticated;

grant UPDATE (id) on table public.notifications to postgres;

grant INSERT (id) on table public.notifications to postgres;

grant REFERENCES (id) on table public.notifications to postgres;

grant SELECT (id) on table public.notifications to postgres;

grant SELECT (id) on table public.notifications to service_role;

grant REFERENCES (id) on table public.notifications to service_role;

grant UPDATE (id) on table public.notifications to service_role;

grant INSERT (id) on table public.notifications to service_role;

grant REFERENCES (priority) on table public.notifications to authenticated;

grant SELECT (priority) on table public.notifications to authenticated;

grant INSERT (priority) on table public.notifications to authenticated;

grant SELECT (priority) on table public.notifications to postgres;

grant INSERT (priority) on table public.notifications to postgres;

grant UPDATE (priority) on table public.notifications to postgres;

grant REFERENCES (priority) on table public.notifications to postgres;

grant SELECT (priority) on table public.notifications to service_role;

grant REFERENCES (priority) on table public.notifications to service_role;

grant INSERT (priority) on table public.notifications to service_role;

grant UPDATE (priority) on table public.notifications to service_role;

grant REFERENCES (read_at) on table public.notifications to authenticated;

grant INSERT (read_at) on table public.notifications to authenticated;

grant UPDATE (read_at) on table public.notifications to authenticated;

grant SELECT (read_at) on table public.notifications to authenticated;

grant SELECT (read_at) on table public.notifications to postgres;

grant UPDATE (read_at) on table public.notifications to postgres;

grant INSERT (read_at) on table public.notifications to postgres;

grant REFERENCES (read_at) on table public.notifications to postgres;

grant REFERENCES (read_at) on table public.notifications to service_role;

grant INSERT (read_at) on table public.notifications to service_role;

grant UPDATE (read_at) on table public.notifications to service_role;

grant SELECT (read_at) on table public.notifications to service_role;

grant REFERENCES (recipient_id) on table public.notifications to authenticated;

grant SELECT (recipient_id) on table public.notifications to authenticated;

grant INSERT (recipient_id) on table public.notifications to authenticated;

grant REFERENCES (recipient_id) on table public.notifications to postgres;

grant UPDATE (recipient_id) on table public.notifications to postgres;

grant SELECT (recipient_id) on table public.notifications to postgres;

grant INSERT (recipient_id) on table public.notifications to postgres;

grant SELECT (recipient_id) on table public.notifications to service_role;

grant INSERT (recipient_id) on table public.notifications to service_role;

grant REFERENCES (recipient_id) on table public.notifications to service_role;

grant UPDATE (recipient_id) on table public.notifications to service_role;

grant SELECT (related_student_id) on table public.notifications to authenticated;

grant INSERT (related_student_id) on table public.notifications to authenticated;

grant REFERENCES (related_student_id) on table public.notifications to authenticated;

grant SELECT (related_student_id) on table public.notifications to postgres;

grant INSERT (related_student_id) on table public.notifications to postgres;

grant UPDATE (related_student_id) on table public.notifications to postgres;

grant REFERENCES (related_student_id) on table public.notifications to postgres;

grant SELECT (related_student_id) on table public.notifications to service_role;

grant INSERT (related_student_id) on table public.notifications to service_role;

grant REFERENCES (related_student_id) on table public.notifications to service_role;

grant UPDATE (related_student_id) on table public.notifications to service_role;

grant REFERENCES (title) on table public.notifications to authenticated;

grant SELECT (title) on table public.notifications to authenticated;

grant INSERT (title) on table public.notifications to authenticated;

grant UPDATE (title) on table public.notifications to postgres;

grant REFERENCES (title) on table public.notifications to postgres;

grant INSERT (title) on table public.notifications to postgres;

grant SELECT (title) on table public.notifications to postgres;

grant REFERENCES (title) on table public.notifications to service_role;

grant INSERT (title) on table public.notifications to service_role;

grant UPDATE (title) on table public.notifications to service_role;

grant SELECT (title) on table public.notifications to service_role;

grant REFERENCES (created_at) on table public.profiles to authenticated;

grant SELECT (created_at) on table public.profiles to authenticated;

grant INSERT (created_at) on table public.profiles to authenticated;

grant SELECT (created_at) on table public.profiles to postgres;

grant UPDATE (created_at) on table public.profiles to postgres;

grant INSERT (created_at) on table public.profiles to postgres;

grant REFERENCES (created_at) on table public.profiles to postgres;

grant INSERT (created_at) on table public.profiles to service_role;

grant REFERENCES (created_at) on table public.profiles to service_role;

grant SELECT (created_at) on table public.profiles to service_role;

grant UPDATE (created_at) on table public.profiles to service_role;

grant REFERENCES (full_name) on table public.profiles to authenticated;

grant SELECT (full_name) on table public.profiles to authenticated;

grant UPDATE (full_name) on table public.profiles to authenticated;

grant INSERT (full_name) on table public.profiles to authenticated;

grant UPDATE (full_name) on table public.profiles to postgres;

grant REFERENCES (full_name) on table public.profiles to postgres;

grant INSERT (full_name) on table public.profiles to postgres;

grant SELECT (full_name) on table public.profiles to postgres;

grant UPDATE (full_name) on table public.profiles to service_role;

grant SELECT (full_name) on table public.profiles to service_role;

grant INSERT (full_name) on table public.profiles to service_role;

grant REFERENCES (full_name) on table public.profiles to service_role;

grant SELECT (id) on table public.profiles to authenticated;

grant INSERT (id) on table public.profiles to authenticated;

grant REFERENCES (id) on table public.profiles to authenticated;

grant SELECT (id) on table public.profiles to postgres;

grant INSERT (id) on table public.profiles to postgres;

grant UPDATE (id) on table public.profiles to postgres;

grant REFERENCES (id) on table public.profiles to postgres;

grant SELECT (id) on table public.profiles to service_role;

grant UPDATE (id) on table public.profiles to service_role;

grant INSERT (id) on table public.profiles to service_role;

grant REFERENCES (id) on table public.profiles to service_role;

grant INSERT (phone) on table public.profiles to authenticated;

grant UPDATE (phone) on table public.profiles to authenticated;

grant SELECT (phone) on table public.profiles to authenticated;

grant REFERENCES (phone) on table public.profiles to authenticated;

grant REFERENCES (phone) on table public.profiles to postgres;

grant UPDATE (phone) on table public.profiles to postgres;

grant SELECT (phone) on table public.profiles to postgres;

grant INSERT (phone) on table public.profiles to postgres;

grant REFERENCES (phone) on table public.profiles to service_role;

grant SELECT (phone) on table public.profiles to service_role;

grant UPDATE (phone) on table public.profiles to service_role;

grant INSERT (phone) on table public.profiles to service_role;

grant INSERT (role) on table public.profiles to authenticated;

grant SELECT (role) on table public.profiles to authenticated;

grant REFERENCES (role) on table public.profiles to authenticated;

grant INSERT (role) on table public.profiles to postgres;

grant UPDATE (role) on table public.profiles to postgres;

grant SELECT (role) on table public.profiles to postgres;

grant REFERENCES (role) on table public.profiles to postgres;

grant REFERENCES (role) on table public.profiles to service_role;

grant INSERT (role) on table public.profiles to service_role;

grant UPDATE (role) on table public.profiles to service_role;

grant SELECT (role) on table public.profiles to service_role;

grant SELECT (status) on table public.profiles to authenticated;

grant REFERENCES (status) on table public.profiles to authenticated;

grant INSERT (status) on table public.profiles to authenticated;

grant INSERT (status) on table public.profiles to postgres;

grant UPDATE (status) on table public.profiles to postgres;

grant REFERENCES (status) on table public.profiles to postgres;

grant SELECT (status) on table public.profiles to postgres;

grant INSERT (status) on table public.profiles to service_role;

grant SELECT (status) on table public.profiles to service_role;

grant UPDATE (status) on table public.profiles to service_role;

grant REFERENCES (status) on table public.profiles to service_role;

grant SELECT (updated_at) on table public.profiles to authenticated;

grant INSERT (updated_at) on table public.profiles to authenticated;

grant REFERENCES (updated_at) on table public.profiles to authenticated;

grant INSERT (updated_at) on table public.profiles to postgres;

grant UPDATE (updated_at) on table public.profiles to postgres;

grant SELECT (updated_at) on table public.profiles to postgres;

grant REFERENCES (updated_at) on table public.profiles to postgres;

grant SELECT (updated_at) on table public.profiles to service_role;

grant INSERT (updated_at) on table public.profiles to service_role;

grant REFERENCES (updated_at) on table public.profiles to service_role;

grant UPDATE (updated_at) on table public.profiles to service_role;

grant INSERT (whatsapp_opt_in) on table public.profiles to authenticated;

grant REFERENCES (whatsapp_opt_in) on table public.profiles to authenticated;

grant SELECT (whatsapp_opt_in) on table public.profiles to authenticated;

grant INSERT (whatsapp_opt_in) on table public.profiles to postgres;

grant UPDATE (whatsapp_opt_in) on table public.profiles to postgres;

grant REFERENCES (whatsapp_opt_in) on table public.profiles to postgres;

grant SELECT (whatsapp_opt_in) on table public.profiles to postgres;

grant INSERT (whatsapp_opt_in) on table public.profiles to service_role;

grant UPDATE (whatsapp_opt_in) on table public.profiles to service_role;

grant SELECT (whatsapp_opt_in) on table public.profiles to service_role;

grant REFERENCES (whatsapp_opt_in) on table public.profiles to service_role;

grant REFERENCES (whatsapp_opt_in_at) on table public.profiles to authenticated;

grant INSERT (whatsapp_opt_in_at) on table public.profiles to authenticated;

grant SELECT (whatsapp_opt_in_at) on table public.profiles to authenticated;

grant INSERT (whatsapp_opt_in_at) on table public.profiles to postgres;

grant SELECT (whatsapp_opt_in_at) on table public.profiles to postgres;

grant REFERENCES (whatsapp_opt_in_at) on table public.profiles to postgres;

grant UPDATE (whatsapp_opt_in_at) on table public.profiles to postgres;

grant SELECT (whatsapp_opt_in_at) on table public.profiles to service_role;

grant REFERENCES (whatsapp_opt_in_at) on table public.profiles to service_role;

grant INSERT (whatsapp_opt_in_at) on table public.profiles to service_role;

grant UPDATE (whatsapp_opt_in_at) on table public.profiles to service_role;

grant REFERENCES (address) on table public.students to authenticated;

grant INSERT (address) on table public.students to authenticated;

grant UPDATE (address) on table public.students to authenticated;

grant SELECT (address) on table public.students to authenticated;

grant UPDATE (address) on table public.students to postgres;

grant INSERT (address) on table public.students to postgres;

grant SELECT (address) on table public.students to postgres;

grant REFERENCES (address) on table public.students to postgres;

grant SELECT (address) on table public.students to service_role;

grant UPDATE (address) on table public.students to service_role;

grant REFERENCES (address) on table public.students to service_role;

grant INSERT (address) on table public.students to service_role;

grant REFERENCES (archived_at) on table public.students to authenticated;

grant INSERT (archived_at) on table public.students to authenticated;

grant SELECT (archived_at) on table public.students to authenticated;

grant UPDATE (archived_at) on table public.students to authenticated;

grant SELECT (archived_at) on table public.students to postgres;

grant INSERT (archived_at) on table public.students to postgres;

grant REFERENCES (archived_at) on table public.students to postgres;

grant UPDATE (archived_at) on table public.students to postgres;

grant REFERENCES (archived_at) on table public.students to service_role;

grant SELECT (archived_at) on table public.students to service_role;

grant UPDATE (archived_at) on table public.students to service_role;

grant INSERT (archived_at) on table public.students to service_role;

grant UPDATE (archived_by) on table public.students to authenticated;

grant SELECT (archived_by) on table public.students to authenticated;

grant REFERENCES (archived_by) on table public.students to authenticated;

grant INSERT (archived_by) on table public.students to authenticated;

grant UPDATE (archived_by) on table public.students to postgres;

grant INSERT (archived_by) on table public.students to postgres;

grant SELECT (archived_by) on table public.students to postgres;

grant REFERENCES (archived_by) on table public.students to postgres;

grant INSERT (archived_by) on table public.students to service_role;

grant REFERENCES (archived_by) on table public.students to service_role;

grant SELECT (archived_by) on table public.students to service_role;

grant UPDATE (archived_by) on table public.students to service_role;

grant SELECT (birth_date) on table public.students to authenticated;

grant INSERT (birth_date) on table public.students to authenticated;

grant UPDATE (birth_date) on table public.students to authenticated;

grant REFERENCES (birth_date) on table public.students to authenticated;

grant SELECT (birth_date) on table public.students to postgres;

grant REFERENCES (birth_date) on table public.students to postgres;

grant INSERT (birth_date) on table public.students to postgres;

grant UPDATE (birth_date) on table public.students to postgres;

grant REFERENCES (birth_date) on table public.students to service_role;

grant INSERT (birth_date) on table public.students to service_role;

grant UPDATE (birth_date) on table public.students to service_role;

grant SELECT (birth_date) on table public.students to service_role;

grant REFERENCES (created_at) on table public.students to authenticated;

grant INSERT (created_at) on table public.students to authenticated;

grant SELECT (created_at) on table public.students to authenticated;

grant UPDATE (created_at) on table public.students to authenticated;

grant REFERENCES (created_at) on table public.students to postgres;

grant UPDATE (created_at) on table public.students to postgres;

grant SELECT (created_at) on table public.students to postgres;

grant INSERT (created_at) on table public.students to postgres;

grant UPDATE (created_at) on table public.students to service_role;

grant SELECT (created_at) on table public.students to service_role;

grant REFERENCES (created_at) on table public.students to service_role;

grant INSERT (created_at) on table public.students to service_role;

grant INSERT (full_name) on table public.students to authenticated;

grant UPDATE (full_name) on table public.students to authenticated;

grant SELECT (full_name) on table public.students to authenticated;

grant REFERENCES (full_name) on table public.students to authenticated;

grant SELECT (full_name) on table public.students to postgres;

grant REFERENCES (full_name) on table public.students to postgres;

grant INSERT (full_name) on table public.students to postgres;

grant UPDATE (full_name) on table public.students to postgres;

grant INSERT (full_name) on table public.students to service_role;

grant REFERENCES (full_name) on table public.students to service_role;

grant SELECT (full_name) on table public.students to service_role;

grant UPDATE (full_name) on table public.students to service_role;

grant INSERT (id) on table public.students to authenticated;

grant UPDATE (id) on table public.students to authenticated;

grant REFERENCES (id) on table public.students to authenticated;

grant SELECT (id) on table public.students to authenticated;

grant INSERT (id) on table public.students to postgres;

grant UPDATE (id) on table public.students to postgres;

grant SELECT (id) on table public.students to postgres;

grant REFERENCES (id) on table public.students to postgres;

grant SELECT (id) on table public.students to service_role;

grant REFERENCES (id) on table public.students to service_role;

grant INSERT (id) on table public.students to service_role;

grant UPDATE (id) on table public.students to service_role;

grant REFERENCES (notes) on table public.students to authenticated;

grant SELECT (notes) on table public.students to authenticated;

grant UPDATE (notes) on table public.students to authenticated;

grant INSERT (notes) on table public.students to authenticated;

grant SELECT (notes) on table public.students to postgres;

grant REFERENCES (notes) on table public.students to postgres;

grant INSERT (notes) on table public.students to postgres;

grant UPDATE (notes) on table public.students to postgres;

grant UPDATE (notes) on table public.students to service_role;

grant SELECT (notes) on table public.students to service_role;

grant REFERENCES (notes) on table public.students to service_role;

grant INSERT (notes) on table public.students to service_role;

grant REFERENCES (phone) on table public.students to authenticated;

grant INSERT (phone) on table public.students to authenticated;

grant SELECT (phone) on table public.students to authenticated;

grant UPDATE (phone) on table public.students to authenticated;

grant SELECT (phone) on table public.students to postgres;

grant REFERENCES (phone) on table public.students to postgres;

grant UPDATE (phone) on table public.students to postgres;

grant INSERT (phone) on table public.students to postgres;

grant UPDATE (phone) on table public.students to service_role;

grant REFERENCES (phone) on table public.students to service_role;

grant INSERT (phone) on table public.students to service_role;

grant SELECT (phone) on table public.students to service_role;

grant REFERENCES (status) on table public.students to authenticated;

grant UPDATE (status) on table public.students to authenticated;

grant SELECT (status) on table public.students to authenticated;

grant INSERT (status) on table public.students to authenticated;

grant SELECT (status) on table public.students to postgres;

grant UPDATE (status) on table public.students to postgres;

grant INSERT (status) on table public.students to postgres;

grant REFERENCES (status) on table public.students to postgres;

grant REFERENCES (status) on table public.students to service_role;

grant INSERT (status) on table public.students to service_role;

grant UPDATE (status) on table public.students to service_role;

grant SELECT (status) on table public.students to service_role;

grant SELECT (updated_at) on table public.students to authenticated;

grant UPDATE (updated_at) on table public.students to authenticated;

grant REFERENCES (updated_at) on table public.students to authenticated;

grant INSERT (updated_at) on table public.students to authenticated;

grant UPDATE (updated_at) on table public.students to postgres;

grant INSERT (updated_at) on table public.students to postgres;

grant SELECT (updated_at) on table public.students to postgres;

grant REFERENCES (updated_at) on table public.students to postgres;

grant INSERT (updated_at) on table public.students to service_role;

grant UPDATE (updated_at) on table public.students to service_role;

grant SELECT (updated_at) on table public.students to service_role;

grant REFERENCES (updated_at) on table public.students to service_role;

grant USAGE on sequence public.login_code_attempts_id_seq to anon;

grant USAGE on sequence public.login_code_attempts_id_seq to authenticated;

grant USAGE on sequence public.login_code_attempts_id_seq to postgres;

grant USAGE on sequence public.login_code_attempts_id_seq to service_role;

grant execute on function private.can_access_student(_student_id uuid) to authenticated;

grant execute on function private.can_manage_circle(_circle_id uuid) to authenticated;

grant execute on function private.guardian_has_circle(_circle_id uuid) to authenticated;

grant execute on function private.has_any_role(_roles app_role[]) to authenticated;

grant execute on function private.teacher_has_student_in_circle(_student_id uuid, _circle_id uuid) to authenticated;

grant execute on function public.generate_monthly_guardian_reports(p_month date) to authenticated;

grant execute on function public.generate_monthly_guardian_reports(p_month date) to service_role;

grant execute on function public.handle_new_user() to service_role;

grant execute on function public.set_archive_audit_fields() to anon;

grant execute on function public.set_archive_audit_fields() to authenticated;

grant execute on function public.set_archive_audit_fields() to public;

grant execute on function public.set_archive_audit_fields() to service_role;

grant execute on function public.set_updated_at() to anon;

grant execute on function public.set_updated_at() to authenticated;

grant execute on function public.set_updated_at() to public;

grant execute on function public.set_updated_at() to service_role;

grant execute on function public.sync_notification_delivery_read() to service_role;