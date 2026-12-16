\set ON_ERROR_STOP on
BEGIN;

-- Deterministic synthetic roles and rows. No hosted data is copied here.
INSERT INTO public.profiles (id, full_name, role, status) VALUES
('00000000-0000-0000-0000-000000000001','Test Manager','admin','active'),
('00000000-0000-0000-0000-000000000002','Teacher A','teacher','active'),
('00000000-0000-0000-0000-000000000003','Teacher B','teacher','active'),
('00000000-0000-0000-0000-000000000004','Guardian','guardian','active');
INSERT INTO public.circles (id,name,teacher_id,status) VALUES
('10000000-0000-0000-0000-000000000001','Circle A','00000000-0000-0000-0000-000000000002','active'),
('10000000-0000-0000-0000-000000000002','Circle B','00000000-0000-0000-0000-000000000003','active');
INSERT INTO public.students (id,full_name,status) VALUES
('20000000-0000-0000-0000-000000000001','Student A','active'),
('20000000-0000-0000-0000-000000000002','Student B','active');
INSERT INTO public.circle_enrollments (id,student_id,circle_id,started_on,status) VALUES
('30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001',current_date,'active'),
('30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002',current_date,'active');
INSERT INTO public.guardian_students (guardian_id,student_id,relationship)
VALUES ('00000000-0000-0000-0000-000000000004','20000000-0000-0000-0000-000000000001','guardian');
INSERT INTO public.attendance (id,circle_id,student_id,attendance_date,status,recorded_by,note) VALUES
('40000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001',current_date,'present','00000000-0000-0000-0000-000000000001','manager-entry');
INSERT INTO public.monthly_guardian_reports (id,guardian_id,student_id,report_month,summary) VALUES
('50000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000004','20000000-0000-0000-0000-000000000001',date_trunc('month',current_date)::date,'{}');
INSERT INTO public.notifications (id,recipient_id,title,body,related_student_id)
VALUES ('60000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000004','Test','Synthetic','20000000-0000-0000-0000-000000000001');

-- Teacher A sees only their circle and its active students.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.circles;
  IF n <> 1 THEN RAISE EXCEPTION 'Teacher A circle isolation failed: % rows', n; END IF;
  SELECT count(*) INTO n FROM public.students;
  IF n <> 1 THEN RAISE EXCEPTION 'Teacher A student isolation failed: % rows', n; END IF;
  UPDATE public.circles SET description='forbidden' WHERE id='10000000-0000-0000-0000-000000000001';
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n <> 0 THEN RAISE EXCEPTION 'Teacher A unexpectedly changed circle metadata'; END IF;
  BEGIN
    INSERT INTO public.students(full_name) VALUES ('direct-insert-forbidden');
    RAISE EXCEPTION 'Teacher A unexpectedly inserted student directly';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.circle_enrollments(student_id,circle_id,started_on,status)
    VALUES ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002',current_date,'inactive');
    RAISE EXCEPTION 'Teacher A unexpectedly inserted an enrollment directly';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  UPDATE public.circle_enrollments SET status='inactive',ended_on=current_date
  WHERE id='30000000-0000-0000-0000-000000000001';
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n <> 0 THEN RAISE EXCEPTION 'Teacher A unexpectedly changed enrollment directly'; END IF;
END $$;

-- Teacher A can use only the atomic RPC for student creation.
DO $$
DECLARE new_student uuid;
        new_enrollment uuid;
BEGIN
  new_student := public.create_student_for_teacher(
    'RPC-created student',NULL,NULL,'postgres fixture',NULL,
    '10000000-0000-0000-0000-000000000001',current_date
  );
  SELECT ce.id INTO new_enrollment FROM public.circle_enrollments ce
  WHERE ce.student_id=new_student AND ce.circle_id='10000000-0000-0000-0000-000000000001' AND ce.status='active';
  IF new_enrollment IS NULL THEN RAISE EXCEPTION 'Atomic student enrollment was not created'; END IF;
  PERFORM public.end_teacher_enrollment(new_enrollment,current_date);
  IF NOT EXISTS (SELECT 1 FROM public.circle_enrollments ce WHERE ce.id=new_enrollment AND ce.status='inactive' AND ce.ended_on=current_date)
  THEN RAISE EXCEPTION 'end_teacher_enrollment did not preserve the enrollment history'; END IF;
  BEGIN
    PERFORM public.end_teacher_enrollment('30000000-0000-0000-0000-000000000002',current_date);
    RAISE EXCEPTION 'Teacher A unexpectedly ended Teacher B enrollment';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.create_student_for_teacher(
      'Wrong circle student',NULL,NULL,NULL,NULL,
      '10000000-0000-0000-0000-000000000002',current_date
    );
    RAISE EXCEPTION 'Teacher A unexpectedly created a student in Teacher B circle';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;

-- Activity identity stays immutable; a teacher may edit/delete an own-circle row recorded by a manager.
UPDATE public.attendance SET note='teacher-edit', student_id='20000000-0000-0000-0000-000000000002',
  circle_id='10000000-0000-0000-0000-000000000002', recorded_by='00000000-0000-0000-0000-000000000003'
WHERE id='40000000-0000-0000-0000-000000000001';
DO $$
DECLARE r public.attendance%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.attendance WHERE id='40000000-0000-0000-0000-000000000001';
  IF r.student_id <> '20000000-0000-0000-0000-000000000001'
     OR r.circle_id <> '10000000-0000-0000-0000-000000000001'
     OR r.recorded_by <> '00000000-0000-0000-0000-000000000001'
     OR r.note <> 'teacher-edit'
  THEN RAISE EXCEPTION 'Activity immutable identity trigger failed'; END IF;
END $$;
DELETE FROM public.attendance WHERE id='40000000-0000-0000-0000-000000000001';
RESET ROLE;

-- Teacher B cannot see reports, students, or activities from Teacher A's circle.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.students WHERE id='20000000-0000-0000-0000-000000000001';
  IF n <> 0 THEN RAISE EXCEPTION 'Teacher B read another teacher student'; END IF;
  SELECT count(*) INTO n FROM public.monthly_guardian_reports;
  IF n <> 0 THEN RAISE EXCEPTION 'Teacher B read another teacher report'; END IF;
  SELECT count(*) INTO n FROM public.attendance;
  IF n <> 0 THEN RAISE EXCEPTION 'Teacher B read another teacher activity'; END IF;
  SELECT count(*) INTO n FROM public.circles;
  IF n <> 1 THEN RAISE EXCEPTION 'Teacher B circle isolation failed'; END IF;
  PERFORM public.end_teacher_enrollment('30000000-0000-0000-0000-000000000002',current_date);
  IF NOT EXISTS (SELECT 1 FROM public.circle_enrollments WHERE id='30000000-0000-0000-0000-000000000002' AND status='inactive')
  THEN RAISE EXCEPTION 'Teacher B cannot end enrollment in own circle'; END IF;
END $$;
RESET ROLE;

-- The linked guardian sees only the linked student/report/circle and own notification.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.students;
  IF n <> 1 THEN RAISE EXCEPTION 'Guardian student isolation failed'; END IF;
  SELECT count(*) INTO n FROM public.monthly_guardian_reports;
  IF n <> 1 THEN RAISE EXCEPTION 'Guardian report read failed'; END IF;
  SELECT count(*) INTO n FROM public.notifications;
  IF n <> 1 THEN RAISE EXCEPTION 'Guardian notification read failed'; END IF;
  SELECT count(*) INTO n FROM public.circles;
  IF n <> 1 THEN RAISE EXCEPTION 'Guardian linked circle read failed'; END IF;
END $$;
RESET ROLE;

-- Unlinking the guardian revokes access to the report and circle immediately.
DELETE FROM public.guardian_students
WHERE guardian_id='00000000-0000-0000-0000-000000000004'
  AND student_id='20000000-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.monthly_guardian_reports;
  IF n <> 0 THEN RAISE EXCEPTION 'Guardian still sees report after unlink'; END IF;
  SELECT count(*) INTO n FROM public.circles;
  IF n <> 0 THEN RAISE EXCEPTION 'Guardian still sees circle after unlink'; END IF;
END $$;
RESET ROLE;

-- An inactive account loses report/notification access even with the old subject claim.
UPDATE public.profiles SET status='inactive' WHERE id='00000000-0000-0000-0000-000000000004';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.notifications;
  IF n <> 0 THEN RAISE EXCEPTION 'Inactive guardian still sees notifications'; END IF;
  SELECT count(*) INTO n FROM public.monthly_guardian_reports;
  IF n <> 0 THEN RAISE EXCEPTION 'Inactive guardian still sees reports'; END IF;
END $$;
RESET ROLE;

-- Function execute grants must not be available to anon or PUBLIC.
DO $$
BEGIN
  IF has_function_privilege('anon','public.create_student_for_teacher(text,text,text,text,date,uuid,date)','EXECUTE')
  THEN RAISE EXCEPTION 'anon unexpectedly can execute create_student_for_teacher'; END IF;
  IF has_function_privilege('anon','public.end_teacher_enrollment(uuid,date)','EXECUTE')
  THEN RAISE EXCEPTION 'anon unexpectedly can execute end_teacher_enrollment'; END IF;
END $$;

ROLLBACK;