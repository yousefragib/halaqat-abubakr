-- Safe archival and notification delivery foundation.
alter table public.circles
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles(id) on delete set null;

alter table public.students
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles(id) on delete set null;

alter table public.profiles
  add column if not exists whatsapp_opt_in boolean not null default false,
  add column if not exists whatsapp_opt_in_at timestamptz;

alter table public.notifications
  add column if not exists priority text not null default 'normal',
  add column if not exists channel text not null default 'in_app';

alter table public.notifications
  drop constraint if exists notifications_priority_check,
  add constraint notifications_priority_check check (priority in ('low','normal','high','urgent')),
  drop constraint if exists notifications_channel_check,
  add constraint notifications_channel_check check (channel in ('in_app','whatsapp','both'));

create table if not exists public.notification_deliveries (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  channel text not null check (channel in ('in_app','whatsapp')),
  recipient_phone text,
  status text not null default 'queued' check (status in ('queued','sent','delivered','read','failed','skipped')),
  provider text,
  provider_message_id text,
  attempts integer not null default 0 check (attempts >= 0),
  last_error text,
  queued_at timestamptz not null default now(),
  sent_at timestamptz,
  delivered_at timestamptz,
  read_at timestamptz,
  failed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (notification_id, recipient_id, channel)
);

create index if not exists notification_deliveries_recipient_status_idx
  on public.notification_deliveries(recipient_id, status, created_at desc);
create index if not exists notification_deliveries_notification_idx
  on public.notification_deliveries(notification_id, created_at desc);

alter table public.notification_deliveries enable row level security;

drop policy if exists notification_deliveries_admin_read on public.notification_deliveries;
create policy notification_deliveries_admin_read
on public.notification_deliveries for select to authenticated
using ((select private.has_any_role(array['admin','supervisor']::public.app_role[])));

drop policy if exists notification_deliveries_recipient_read on public.notification_deliveries;
create policy notification_deliveries_recipient_read
on public.notification_deliveries for select to authenticated
using (recipient_id = (select auth.uid()));

drop policy if exists notification_deliveries_admin_insert on public.notification_deliveries;
create policy notification_deliveries_admin_insert
on public.notification_deliveries for insert to authenticated
with check ((select private.has_any_role(array['admin','supervisor']::public.app_role[])));

drop policy if exists notification_deliveries_admin_update on public.notification_deliveries;
create policy notification_deliveries_admin_update
on public.notification_deliveries for update to authenticated
using ((select private.has_any_role(array['admin','supervisor']::public.app_role[])))
with check ((select private.has_any_role(array['admin','supervisor']::public.app_role[])));

grant select, insert, update on public.notification_deliveries to authenticated;

drop policy if exists students_update_teacher_scoped on public.students;
create policy students_update_teacher_scoped
on public.students for update to authenticated
using (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circle_enrollments ce
    join public.circles c on c.id = ce.circle_id
    where ce.student_id = students.id
      and ce.status = 'active'::public.record_status
      and c.status = 'active'::public.record_status
      and c.teacher_id = (select auth.uid())
  )
)
with check (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circle_enrollments ce
    join public.circles c on c.id = ce.circle_id
    where ce.student_id = students.id
      and ce.status = 'active'::public.record_status
      and c.status = 'active'::public.record_status
      and c.teacher_id = (select auth.uid())
  )
  and (
    students.status <> 'inactive'::public.record_status
    or not exists (
      select 1 from public.circle_enrollments other_ce
      join public.circles other_c on other_c.id = other_ce.circle_id
      where other_ce.student_id = students.id
        and other_ce.status = 'active'::public.record_status
        and other_c.status = 'active'::public.record_status
        and other_c.teacher_id is distinct from (select auth.uid())
    )
  )
);

drop policy if exists circles_update_managers on public.circles;
create policy circles_update_managers
on public.circles for update to authenticated
using (
  (select private.has_any_role(array['admin','supervisor']::public.app_role[]))
  or (teacher_id = (select auth.uid()) and (select private.has_any_role(array['teacher']::public.app_role[])))
)
with check (
  (select private.has_any_role(array['admin','supervisor']::public.app_role[]))
  or (teacher_id = (select auth.uid()) and (select private.has_any_role(array['teacher']::public.app_role[])))
);

create or replace function public.set_archive_audit_fields()
returns trigger language plpgsql set search_path = public
as $$
begin
  if new.status = 'inactive'::public.record_status and old.status <> 'inactive'::public.record_status then
    new.archived_at := coalesce(new.archived_at, now());
    new.archived_by := coalesce(new.archived_by, auth.uid());
  elsif new.status = 'active'::public.record_status and old.status = 'inactive'::public.record_status then
    new.archived_at := null;
    new.archived_by := null;
  end if;
  return new;
end;
$$;

drop trigger if exists circles_archive_audit on public.circles;
create trigger circles_archive_audit before update of status on public.circles
for each row execute function public.set_archive_audit_fields();

drop trigger if exists students_archive_audit on public.students;
create trigger students_archive_audit before update of status on public.students
for each row execute function public.set_archive_audit_fields();
