-- Phase 2 role hardening and teacher-scoped student operations.
-- REVIEW ONLY: do NOT apply to production until tested in an isolated Supabase branch.
-- This file intentionally does not alter existing data or production migrations.

-- 1) Restrict guardian access helpers to active guardian profiles.
create or replace function private.guardian_has_circle(_circle_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    private.has_any_role(array['guardian']::public.app_role[])
    and exists (
      select 1
      from public.circle_enrollments ce
      join public.guardian_students gs on gs.student_id = ce.student_id
      join public.circles c on c.id = ce.circle_id
      where ce.circle_id = _circle_id
        and ce.status = 'active'::public.record_status
        and c.status = 'active'::public.record_status
        and gs.guardian_id = (select auth.uid())
    );
$function$;

create or replace function private.can_access_student(_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    private.has_any_role(array['admin','supervisor']::public.app_role[])
    or (
      private.has_any_role(array['guardian']::public.app_role[])
      and exists (
        select 1 from public.guardian_students gs
        where gs.student_id = _student_id
          and gs.guardian_id = (select auth.uid())
      )
    )
    or (
      private.has_any_role(array['teacher']::public.app_role[])
      and exists (
        select 1
        from public.circle_enrollments ce
        join public.circles c on c.id = ce.circle_id
        where ce.student_id = _student_id
          and ce.status = 'active'::public.record_status
          and c.status = 'active'::public.record_status
          and c.teacher_id = (select auth.uid())
      )
    );
$function$;

-- 2) Guardian links are visible to their active guardian and managers only.
drop policy if exists guardian_links_select_scoped on public.guardian_students;
create policy guardian_links_select_scoped
on public.guardian_students
for select to authenticated
using (
  private.has_any_role(array['admin','supervisor']::public.app_role[])
  or (
    guardian_id = (select auth.uid())
    and private.has_any_role(array['guardian']::public.app_role[])
  )
);

-- 3) Guardian reports: own active guardian; teacher only for students in their own active circles.
drop policy if exists monthly_reports_guardian_read on public.monthly_guardian_reports;
create policy monthly_reports_guardian_read
on public.monthly_guardian_reports
for select to authenticated
using (
  guardian_id = (select auth.uid())
  and private.has_any_role(array['guardian']::public.app_role[])
  and exists (
    select 1 from public.guardian_students gs
    where gs.guardian_id = (select auth.uid())
      and gs.student_id = monthly_guardian_reports.student_id
  )
);

drop policy if exists monthly_reports_teacher_read on public.monthly_guardian_reports;
create policy monthly_reports_teacher_read
on public.monthly_guardian_reports
for select to authenticated
using (
  private.has_any_role(array['teacher']::public.app_role[])
  and exists (
    select 1
    from public.circle_enrollments ce
    join public.circles c on c.id = ce.circle_id
    where ce.student_id = monthly_guardian_reports.student_id
      and ce.status = 'active'::public.record_status
      and c.status = 'active'::public.record_status
      and c.teacher_id = (select auth.uid())
  )
);

-- Managers also require an active profile before reading monthly guardian reports.
drop policy if exists monthly_reports_manager_read on public.monthly_guardian_reports;
create policy monthly_reports_manager_read
on public.monthly_guardian_reports
for select to authenticated
using (private.has_any_role(array['admin','supervisor']::public.app_role[]));

-- 4) Notifications and delivery statuses are available only to an active recipient
-- (or to managers in the delivery monitor).
drop policy if exists notifications_select_recipient on public.notifications;
create policy notifications_select_recipient
on public.notifications
for select to authenticated
using (
  recipient_id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
);

drop policy if exists notifications_recipient_mark_read on public.notifications;
create policy notifications_recipient_mark_read
on public.notifications
for update to authenticated
using (
  recipient_id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
)
with check (
  recipient_id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
);

drop policy if exists notification_deliveries_recipient_read on public.notification_deliveries;
create policy notification_deliveries_recipient_read
on public.notification_deliveries
for select to authenticated
using (
  recipient_id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
);

-- 5) A teacher can view their own circle's historical enrollment rows, even after
-- ending an enrollment. They still cannot view another teacher's circle.
drop policy if exists enrollments_select_scoped on public.circle_enrollments;
create policy enrollments_select_scoped
on public.circle_enrollments
for select to authenticated
using (
  private.has_any_role(array['admin','supervisor']::public.app_role[])
  or (
    private.has_any_role(array['teacher']::public.app_role[])
    and exists (
      select 1 from public.circles c
      where c.id = circle_enrollments.circle_id
        and c.teacher_id = (select auth.uid())
    )
  )
  or private.can_access_student(circle_enrollments.student_id)
);

-- 6) Circle structure and teacher assignment remain manager-only. Teachers have read-only access to their own circle.
drop policy if exists circles_insert_teacher_scoped on public.circles;
drop policy if exists circles_update_managers on public.circles;
create policy circles_update_managers
on public.circles
for update to authenticated
using (private.has_any_role(array['admin','supervisor']::public.app_role[]))
with check (private.has_any_role(array['admin','supervisor']::public.app_role[]));

-- Circle visibility is restricted to active managers, the assigned active teacher,
-- and guardians linked to an active enrollment. Replace the legacy broad teacher OR.
drop policy if exists circles_select_scoped on public.circles;
create policy circles_select_scoped
on public.circles
for select to authenticated
using (
  private.has_any_role(array['admin','supervisor']::public.app_role[])
  or (teacher_id = (select auth.uid()) and status = 'active'::public.record_status and private.has_any_role(array['teacher']::public.app_role[]))
  or private.guardian_has_circle(circles.id)
);

-- Inactive accounts cannot update their profile through an already-issued session.
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self
on public.profiles
for update to authenticated
using (
  id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
)
with check (
  id = (select auth.uid())
  and private.has_any_role(array['admin','supervisor','teacher','guardian']::public.app_role[])
);

-- 7) Teachers must end an enrollment through a narrow RPC, not table-wide UPDATE.
-- This prevents changing student_id, circle_id, or the original start date directly.
drop policy if exists enrollments_update_teacher_scoped on public.circle_enrollments;
-- Teachers cannot manually insert/delete enrollment rows; adding a new student uses
-- the atomic create_student_for_teacher RPC, while ending an assignment uses its
-- narrow end_teacher_enrollment RPC and retains the historical row.
drop policy if exists enrollments_insert_teacher_scoped on public.circle_enrollments;
drop policy if exists enrollments_delete_teacher_scoped on public.circle_enrollments;

create or replace function public.end_teacher_enrollment(
  p_enrollment_id uuid,
  p_ended_on date default ((now() at time zone 'Asia/Aden')::date)
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_started_on date;
  v_updated_id uuid;
begin
  if not private.has_any_role(array['teacher']::public.app_role[]) then
    raise exception 'ليست لديك صلاحية إنهاء الإسناد.' using errcode = '42501';
  end if;

  if p_ended_on is null or p_ended_on > (now() at time zone 'Asia/Aden')::date then
    raise exception 'تاريخ إنهاء الإسناد غير صالح.' using errcode = '22023';
  end if;

  select ce.started_on into v_started_on
  from public.circle_enrollments ce
  join public.circles c on c.id = ce.circle_id
  where ce.id = p_enrollment_id
    and ce.status = 'active'::public.record_status
    and c.status = 'active'::public.record_status
    and c.teacher_id = (select auth.uid())
  for update of ce;

  if not found then
    raise exception 'الإسناد غير موجود أو لا يتبع حلقتك النشطة.' using errcode = '42501';
  end if;

  if p_ended_on < v_started_on then
    raise exception 'تاريخ الإنهاء لا يمكن أن يسبق تاريخ بداية الإسناد.' using errcode = '22023';
  end if;

  update public.circle_enrollments
  set status = 'inactive'::public.record_status, ended_on = p_ended_on
  where id = p_enrollment_id and status = 'active'::public.record_status
  returning id into v_updated_id;

  if v_updated_id is null then
    raise exception 'لم يتم تأكيد إنهاء الإسناد.' using errcode = '40001';
  end if;

  return v_updated_id;
end;
$function$;

revoke all on function public.end_teacher_enrollment(uuid, date) from public;
revoke all on function public.end_teacher_enrollment(uuid, date) from anon;
grant execute on function public.end_teacher_enrollment(uuid, date) to authenticated;

-- 8) Teachers can permanently delete activity records for students in their own
-- active circle, even when the original entry was recorded by a manager.
-- Activity edits are separately scoped and retain immutable record identity below.
drop policy if exists attendance_delete_teacher_scoped on public.attendance;
create policy attendance_delete_teacher_scoped
on public.attendance
for delete to authenticated
using (
  private.has_any_role(array['teacher']::public.app_role[])
  and private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id)
);

drop policy if exists memorization_delete_teacher_scoped on public.memorization_records;
create policy memorization_delete_teacher_scoped
on public.memorization_records
for delete to authenticated
using (
  private.has_any_role(array['teacher']::public.app_role[])
  and private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id)
);

drop policy if exists evaluations_delete_teacher_scoped on public.evaluations;
create policy evaluations_delete_teacher_scoped
on public.evaluations
for delete to authenticated
using (
  private.has_any_role(array['teacher']::public.app_role[])
  and private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id)
);

-- Teachers may edit every activity row in their own active circle. Preserve the
-- original student, circle, and recorder fields so an edit cannot transfer records
-- between students/circles or rewrite the audit attribution.
create or replace function private.preserve_activity_record_identity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if private.has_any_role(array['teacher']::public.app_role[]) then
    new.id := old.id;
    new.student_id := old.student_id;
    new.circle_id := old.circle_id;
    new.recorded_by := old.recorded_by;
    new.created_at := old.created_at;
    new.client_record_id := old.client_record_id;
  end if;
  return new;
end;
$function$;

revoke all on function private.preserve_activity_record_identity() from public;
revoke all on function private.preserve_activity_record_identity() from anon;
revoke all on function private.preserve_activity_record_identity() from authenticated;

drop trigger if exists attendance_preserve_activity_record_identity on public.attendance;
create trigger attendance_preserve_activity_record_identity
before update on public.attendance
for each row execute function private.preserve_activity_record_identity();

drop trigger if exists memorization_preserve_activity_record_identity on public.memorization_records;
create trigger memorization_preserve_activity_record_identity
before update on public.memorization_records
for each row execute function private.preserve_activity_record_identity();

drop trigger if exists evaluations_preserve_activity_record_identity on public.evaluations;
create trigger evaluations_preserve_activity_record_identity
before update on public.evaluations
for each row execute function private.preserve_activity_record_identity();


-- Teachers may update activity content in their own active circle. The trigger above
-- protects student_id, circle_id and recorded_by from being changed by teachers.
drop policy if exists attendance_update_scoped on public.attendance;
create policy attendance_update_scoped
on public.attendance
for update to authenticated
using (
  private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
)
with check (
  private.teacher_has_student_in_circle(attendance.student_id, attendance.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
);

drop policy if exists memorization_update_scoped on public.memorization_records;
create policy memorization_update_scoped
on public.memorization_records
for update to authenticated
using (
  private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
)
with check (
  private.teacher_has_student_in_circle(memorization_records.student_id, memorization_records.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
);

drop policy if exists evaluations_update_scoped on public.evaluations;
create policy evaluations_update_scoped
on public.evaluations
for update to authenticated
using (
  private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
)
with check (
  private.teacher_has_student_in_circle(evaluations.student_id, evaluations.circle_id)
  or private.has_any_role(array['admin','supervisor']::public.app_role[])
);

-- 9) Do not allow direct teacher inserts into students: creation must atomically
-- create and enroll the student in that teacher's one assigned circle.
drop policy if exists students_insert_teacher_scoped on public.students;

create or replace function public.create_student_for_teacher(
  p_full_name text,
  p_phone text,
  p_address text,
  p_notes text,
  p_birth_date date,
  p_circle_id uuid,
  p_started_on date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_student_id uuid;
begin
  if not private.has_any_role(array['teacher']::public.app_role[]) then
    raise exception 'ليست لديك صلاحية إضافة طالب.' using errcode = '42501';
  end if;

  if p_full_name is null or length(btrim(p_full_name)) = 0 then
    raise exception 'اسم الطالب مطلوب.' using errcode = '22023';
  end if;

  if p_started_on is null or p_started_on > (now() at time zone 'Asia/Aden')::date then
    raise exception 'تاريخ الإسناد غير صالح.' using errcode = '22023';
  end if;

  if (select count(*) from public.circles c
      where c.teacher_id = (select auth.uid())
        and c.status = 'active'::public.record_status) <> 1
     or p_circle_id is null
     or not exists (
       select 1 from public.circles c
       where c.id = p_circle_id
         and c.teacher_id = (select auth.uid())
         and c.status = 'active'::public.record_status
     ) then
    raise exception 'يجب أن تكون لحسابك حلقة نشطة واحدة فقط، وأن تكون هي الحلقة المحددة.' using errcode = '42501';
  end if;

  insert into public.students (full_name, phone, address, notes, birth_date, status)
  values (
    btrim(p_full_name),
    nullif(btrim(coalesce(p_phone, '')), ''),
    nullif(btrim(coalesce(p_address, '')), ''),
    nullif(btrim(coalesce(p_notes, '')), ''),
    p_birth_date,
    'active'
  )
  returning id into v_student_id;

  insert into public.circle_enrollments (student_id, circle_id, started_on, status)
  values (v_student_id, p_circle_id, coalesce(p_started_on, current_date), 'active');

  return v_student_id;
end;
$function$;

revoke all on function public.create_student_for_teacher(text, text, text, text, date, uuid, date) from public;
revoke all on function public.create_student_for_teacher(text, text, text, text, date, uuid, date) from anon;
grant execute on function public.create_student_for_teacher(text, text, text, text, date, uuid, date) to authenticated;

-- 9) Keep students_delete_admin as-is: manager direct deletion remains governed by RLS.
-- Teacher permanent deletion continues through delete-student Edge Function only,
-- which must verify an active enrollment and that its circle.teacher_id = auth.uid().