begin;

create extension if not exists pgtap with schema extensions;

-- Deterministic synthetic Auth users and profiles. This file runs only in a
-- disposable local Supabase database; the transaction is rolled back at the end.
insert into auth.users (id, email, raw_user_meta_data) values
('00000000-0000-4000-8000-000000000001','manager-ci@example.invalid','{"full_name":"CI Manager"}'),
('00000000-0000-4000-8000-000000000002','teacher-a-ci@example.invalid','{"full_name":"CI Teacher A"}'),
('00000000-0000-4000-8000-000000000003','teacher-b-ci@example.invalid','{"full_name":"CI Teacher B"}'),
('00000000-0000-4000-8000-000000000004','guardian-ci@example.invalid','{"full_name":"CI Guardian"}')
on conflict (id) do nothing;

insert into public.profiles(id,full_name,role,status) values
('00000000-0000-4000-8000-000000000001','CI Manager','admin','active'),
('00000000-0000-4000-8000-000000000002','CI Teacher A','teacher','active'),
('00000000-0000-4000-8000-000000000003','CI Teacher B','teacher','active'),
('00000000-0000-4000-8000-000000000004','CI Guardian','guardian','active')
on conflict (id) do update set full_name=excluded.full_name, role=excluded.role, status=excluded.status;

insert into public.circles(id,name,teacher_id,status) values
('10000000-0000-4000-8000-000000000001','CI Circle A','00000000-0000-4000-8000-000000000002','active'),
('10000000-0000-4000-8000-000000000002','CI Circle B','00000000-0000-4000-8000-000000000003','active');

insert into public.students(id,full_name,status) values
('20000000-0000-4000-8000-000000000001','CI Student A','active'),
('20000000-0000-4000-8000-000000000002','CI Student B','active');

insert into public.circle_enrollments(id,circle_id,student_id,started_on,status) values
('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001',current_date,'active'),
('30000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002',current_date,'active');

insert into public.guardian_students(guardian_id,student_id,relationship,is_primary) values
('00000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000001','parent',true);

insert into public.monthly_guardian_reports(guardian_id,student_id,report_month,summary) values
('00000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000001',date_trunc('month',current_date)::date,'{"ci_fixture":true}');

insert into public.notifications(id,recipient_id,title,body,category,related_student_id) values
('50000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000004','CI notice','Synthetic notification','general','20000000-0000-4000-8000-000000000001');

insert into public.attendance(id,circle_id,student_id,attendance_date,status,recorded_by,client_record_id)
values ('60000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001',current_date,'present','00000000-0000-4000-8000-000000000001','61000000-0000-4000-8000-000000000001');

insert into public.memorization_records(id,student_id,circle_id,record_date,record_type,surah_name,from_ayah,to_ayah,grade,recorded_by,client_record_id)
values ('70000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001',current_date,'new','الفاتحة',1,3,95,'00000000-0000-4000-8000-000000000001','71000000-0000-4000-8000-000000000001');

insert into public.evaluations(id,student_id,circle_id,evaluation_date,memorization_score,revision_score,conduct_score,recorded_by,client_record_id)
values ('80000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001',current_date,95,90,100,'00000000-0000-4000-8000-000000000001','81000000-0000-4000-8000-000000000001');

select plan(37);

-- Manager: complete visibility across the two fixture circles and students.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
select is((select count(*) from public.circles),2::bigint,'manager sees both circles');
select is((select count(*) from public.students),2::bigint,'manager sees both students');
select is((select count(*) from public.circle_enrollments),2::bigint,'manager sees both enrollments');
reset role;

-- Teacher A: only their own circle, students and learning records.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
select is((select count(*) from public.circles),1::bigint,'teacher A sees one circle');
select is((select count(*) from public.students),1::bigint,'teacher A sees one student');
select is((select count(*) from public.circle_enrollments),1::bigint,'teacher A sees one enrollment');
select is((select count(*) from public.attendance),1::bigint,'teacher A sees own attendance');
select is((select count(*) from public.memorization_records),1::bigint,'teacher A sees own memorization');
select is((select count(*) from public.evaluations),1::bigint,'teacher A sees own evaluations');
select is((select count(*) from public.monthly_guardian_reports),1::bigint,'teacher A sees report for own student');
select is((select count(*) from public.guardian_students),0::bigint,'teacher A cannot inspect guardian links');
select is((select count(*) from public.circles where id='10000000-0000-4000-8000-000000000002'),0::bigint,'teacher A cannot see teacher B circle');
select is((select count(*) from public.students where id='20000000-0000-4000-8000-000000000002'),0::bigint,'teacher A cannot see teacher B student');

-- Editing another staff member's activity preserves immutable row identity.
update public.attendance
set status='absent', note='CI edit',
    student_id='20000000-0000-4000-8000-000000000002',
    circle_id='10000000-0000-4000-8000-000000000002',
    recorded_by='00000000-0000-4000-8000-000000000002',
    client_record_id='61000000-0000-4000-8000-000000000099'
where id='60000000-0000-4000-8000-000000000001';
reset role;
select is((select status::text from public.attendance where id='60000000-0000-4000-8000-000000000001'),'absent','teacher can edit activity content');
select is((select student_id from public.attendance where id='60000000-0000-4000-8000-000000000001'),'20000000-0000-4000-8000-000000000001'::uuid,'activity student identity is immutable');
select is((select circle_id from public.attendance where id='60000000-0000-4000-8000-000000000001'),'10000000-0000-4000-8000-000000000001'::uuid,'activity circle identity is immutable');
select is((select recorded_by from public.attendance where id='60000000-0000-4000-8000-000000000001'),'00000000-0000-4000-8000-000000000001'::uuid,'original recorder is preserved');
select is((select client_record_id from public.attendance where id='60000000-0000-4000-8000-000000000001'),'61000000-0000-4000-8000-000000000001'::uuid,'offline idempotency key is preserved');

-- Teacher A may delete activity in their own circle regardless of who recorded it.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
delete from public.attendance where id='60000000-0000-4000-8000-000000000001';
reset role;
select is((select count(*) from public.attendance where id='60000000-0000-4000-8000-000000000001'),0::bigint,'teacher can delete activity in own circle');

-- Teacher B must not see or act on Teacher A's data.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000003';
select is((select count(*) from public.circles),1::bigint,'teacher B sees one circle');
select is((select count(*) from public.students),1::bigint,'teacher B sees one student');
select is((select count(*) from public.students where id='20000000-0000-4000-8000-000000000001'),0::bigint,'teacher B cannot see teacher A student');
reset role;

-- Guardian sees only the currently linked student, associated report and own notices.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000004';
select is((select count(*) from public.circles),1::bigint,'guardian sees circle through active child link');
select is((select count(*) from public.students),1::bigint,'guardian sees one linked student');
select is((select count(*) from public.students where id='20000000-0000-4000-8000-000000000002'),0::bigint,'guardian cannot see unrelated student');
select is((select count(*) from public.guardian_students),1::bigint,'guardian sees only own link');
select is((select count(*) from public.monthly_guardian_reports),1::bigint,'guardian sees own monthly report');
select is((select count(*) from public.notifications),1::bigint,'guardian sees own notification');
reset role;

-- An inactive guardian loses access even when the transaction retains a JWT subject.
update public.profiles set status='inactive' where id='00000000-0000-4000-8000-000000000004';
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000004';
select is((select count(*) from public.students),0::bigint,'inactive guardian cannot read students');
select is((select count(*) from public.monthly_guardian_reports),0::bigint,'inactive guardian cannot read reports');
select is((select count(*) from public.notifications),0::bigint,'inactive guardian cannot read notifications');
reset role;

-- Narrow RPCs: teacher A may create and enroll a student in their own circle,
-- cannot create in teacher B's circle, and can end only their own enrollment.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
select lives_ok(
  $$select public.create_student_for_teacher('CI RPC Student',null,null,null,null,'10000000-0000-4000-8000-000000000001'::uuid,current_date)$$,
  'teacher creates a student atomically in their assigned circle'
);
reset role;
select is((
  select count(*) from public.circle_enrollments ce
  join public.students s on s.id=ce.student_id
  where s.full_name='CI RPC Student' and ce.circle_id='10000000-0000-4000-8000-000000000001'
),1::bigint,'new student has an active circle enrollment');

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
select throws_ok(
  $$select public.create_student_for_teacher('CI Forbidden Student',null,null,null,null,'10000000-0000-4000-8000-000000000002'::uuid,current_date)$$,
  '42501',
  'teacher cannot create a student in another teacher circle'
);
select lives_ok(
  $$select public.end_teacher_enrollment('30000000-0000-4000-8000-000000000001'::uuid,current_date)$$,
  'teacher can end their own enrollment through the RPC'
);
reset role;
select is((select status::text from public.circle_enrollments where id='30000000-0000-4000-8000-000000000001'),'inactive','teacher enrollment is ended');
select is((select ended_on from public.circle_enrollments where id='30000000-0000-4000-8000-000000000001'),current_date,'enrollment keeps end date');

select * from finish();
rollback;
