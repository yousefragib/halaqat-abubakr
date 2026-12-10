-- Teachers may manage only their own circles and the students enrolled in them.
drop policy if exists students_insert_teacher_scoped on public.students;
create policy students_insert_teacher_scoped
on public.students for insert to authenticated
with check (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circles c
    where c.teacher_id = (select auth.uid())
      and c.status = 'active'::public.record_status
  )
);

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
);

drop policy if exists circles_insert_teacher_scoped on public.circles;
create policy circles_insert_teacher_scoped
on public.circles for insert to authenticated
with check (
  teacher_id = (select auth.uid())
  and (select private.has_any_role(array['teacher']::public.app_role[]))
);

drop policy if exists enrollments_insert_teacher_scoped on public.circle_enrollments;
create policy enrollments_insert_teacher_scoped
on public.circle_enrollments for insert to authenticated
with check (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circles c
    where c.id = circle_enrollments.circle_id
      and c.teacher_id = (select auth.uid())
      and c.status = 'active'::public.record_status
  )
);

drop policy if exists enrollments_update_teacher_scoped on public.circle_enrollments;
create policy enrollments_update_teacher_scoped
on public.circle_enrollments for update to authenticated
using (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circles c
    where c.id = circle_enrollments.circle_id
      and c.teacher_id = (select auth.uid())
  )
)
with check (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circles c
    where c.id = circle_enrollments.circle_id
      and c.teacher_id = (select auth.uid())
  )
);

drop policy if exists enrollments_delete_teacher_scoped on public.circle_enrollments;
create policy enrollments_delete_teacher_scoped
on public.circle_enrollments for delete to authenticated
using (
  (select private.has_any_role(array['teacher']::public.app_role[]))
  and exists (
    select 1 from public.circles c
    where c.id = circle_enrollments.circle_id
      and c.teacher_id = (select auth.uid())
  )
);
