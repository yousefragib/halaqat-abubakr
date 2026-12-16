\set ON_ERROR_STOP on

-- Minimal PostgreSQL 17 fixture shaped from the live Supabase schema.
-- This is isolated test data only; it is never applied to the hosted project.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA private;

CREATE TYPE public.app_role AS ENUM ('admin','supervisor','teacher','guardian');
CREATE TYPE public.record_status AS ENUM ('active','inactive');
CREATE TYPE public.attendance_status AS ENUM ('present','absent','late','excused');
CREATE TYPE public.memorization_type AS ENUM ('new','revision');

CREATE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY,
  full_name text NOT NULL,
  role public.app_role NOT NULL DEFAULT 'guardian',
  status public.record_status NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.circles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  teacher_id uuid REFERENCES public.profiles(id),
  status public.record_status NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name text NOT NULL,
  phone text,
  address text,
  notes text,
  birth_date date,
  status public.record_status NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.circle_enrollments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  circle_id uuid NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  started_on date NOT NULL DEFAULT current_date,
  ended_on date,
  status public.record_status NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX circle_enrollments_one_active_student
  ON public.circle_enrollments(student_id) WHERE status = 'active';
CREATE TABLE public.guardian_students (
  guardian_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  relationship text,
  is_primary boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (guardian_id, student_id)
);
CREATE TABLE public.attendance (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  circle_id uuid NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  attendance_date date NOT NULL DEFAULT current_date,
  status public.attendance_status NOT NULL,
  note text,
  recorded_by uuid REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  client_record_id uuid UNIQUE
);
CREATE TABLE public.memorization_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  circle_id uuid NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
  record_date date NOT NULL DEFAULT current_date,
  record_type public.memorization_type NOT NULL,
  surah_name text NOT NULL,
  from_ayah integer,
  to_ayah integer,
  pages_count numeric,
  grade numeric,
  notes text,
  recorded_by uuid REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  client_record_id uuid UNIQUE
);
CREATE TABLE public.evaluations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  circle_id uuid NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
  evaluation_date date NOT NULL DEFAULT current_date,
  memorization_score numeric,
  revision_score numeric,
  conduct_score numeric,
  general_note text,
  recorded_by uuid REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  client_record_id uuid UNIQUE
);
CREATE TABLE public.monthly_guardian_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  guardian_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  student_id uuid NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
  report_month date NOT NULL,
  summary jsonb NOT NULL DEFAULT '{}'::jsonb,
  generated_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (guardian_id, student_id, report_month)
);
CREATE TABLE public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  category text NOT NULL DEFAULT 'general',
  related_student_id uuid REFERENCES public.students(id) ON DELETE SET NULL,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.notification_deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id uuid NOT NULL REFERENCES public.notifications(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  channel text NOT NULL DEFAULT 'in_app',
  status text NOT NULL DEFAULT 'queued',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE FUNCTION private.has_any_role(_roles public.app_role[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.status = 'active'::public.record_status
      AND p.role = ANY(_roles)
  )
$$;
CREATE FUNCTION private.can_access_student(_student_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])
    OR EXISTS (SELECT 1 FROM public.guardian_students gs
               WHERE gs.student_id=_student_id AND gs.guardian_id=(SELECT auth.uid()))
    OR EXISTS (
      SELECT 1 FROM public.circle_enrollments ce
      JOIN public.circles c ON c.id=ce.circle_id
      WHERE ce.student_id=_student_id AND ce.status='active'::public.record_status
        AND c.status='active'::public.record_status AND c.teacher_id=(SELECT auth.uid())
        AND private.has_any_role(ARRAY['teacher']::public.app_role[])
    )
$$;
CREATE FUNCTION private.teacher_has_student_in_circle(_student_id uuid, _circle_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.circle_enrollments ce
    JOIN public.circles c ON c.id = ce.circle_id
    WHERE ce.student_id = _student_id
      AND ce.circle_id = _circle_id
      AND ce.status = 'active'::public.record_status
      AND c.status = 'active'::public.record_status
      AND (
        private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])
        OR (c.teacher_id = (SELECT auth.uid()) AND private.has_any_role(ARRAY['teacher']::public.app_role[]))
      )
  )
$$;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circle_enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guardian_students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.memorization_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evaluations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.monthly_guardian_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_deliveries ENABLE ROW LEVEL SECURITY;

GRANT USAGE ON SCHEMA public, auth, private TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA private TO authenticated;

-- Legacy policies reproduced by name so the review migration is tested against
-- the same policy-replacement points found in the live database.
CREATE POLICY profiles_select_scoped ON public.profiles FOR SELECT TO authenticated USING (id = (SELECT auth.uid()));
CREATE POLICY profiles_update_self ON public.profiles FOR UPDATE TO authenticated USING (id = (SELECT auth.uid())) WITH CHECK (id = (SELECT auth.uid()));

CREATE POLICY circles_delete_admin ON public.circles FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY circles_insert_admin ON public.circles FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY circles_insert_teacher_scoped ON public.circles FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY circles_select_scoped ON public.circles FOR SELECT TO authenticated USING (true);
CREATE POLICY circles_update_managers ON public.circles FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY students_delete_admin ON public.students FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY students_insert_admin ON public.students FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY students_insert_teacher_scoped ON public.students FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY students_select_scoped ON public.students FOR SELECT TO authenticated USING (private.can_access_student(id));
CREATE POLICY students_update_admin ON public.students FOR UPDATE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])) WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY students_update_teacher_scoped ON public.students FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY enrollments_delete_admin ON public.circle_enrollments FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY enrollments_delete_teacher_scoped ON public.circle_enrollments FOR DELETE TO authenticated USING (true);
CREATE POLICY enrollments_insert_admin ON public.circle_enrollments FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY enrollments_insert_teacher_scoped ON public.circle_enrollments FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY enrollments_select_scoped ON public.circle_enrollments FOR SELECT TO authenticated USING (true);
CREATE POLICY enrollments_update_admin ON public.circle_enrollments FOR UPDATE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])) WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY enrollments_update_teacher_scoped ON public.circle_enrollments FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY guardian_links_delete_admin ON public.guardian_students FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY guardian_links_insert_admin ON public.guardian_students FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY guardian_links_select_scoped ON public.guardian_students FOR SELECT TO authenticated USING (true);
CREATE POLICY guardian_links_update_admin ON public.guardian_students FOR UPDATE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])) WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));

CREATE POLICY attendance_delete_admin ON public.attendance FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY attendance_delete_teacher_scoped ON public.attendance FOR DELETE TO authenticated USING (true);
CREATE POLICY attendance_insert_scoped ON public.attendance FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.teacher_has_student_in_circle(student_id,circle_id));
CREATE POLICY attendance_select_scoped ON public.attendance FOR SELECT TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.can_access_student(student_id));
CREATE POLICY attendance_update_scoped ON public.attendance FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY memorization_delete_admin ON public.memorization_records FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY memorization_delete_teacher_scoped ON public.memorization_records FOR DELETE TO authenticated USING (true);
CREATE POLICY memorization_insert_scoped ON public.memorization_records FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.teacher_has_student_in_circle(student_id,circle_id));
CREATE POLICY memorization_select_scoped ON public.memorization_records FOR SELECT TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.can_access_student(student_id));
CREATE POLICY memorization_update_scoped ON public.memorization_records FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY evaluations_delete_admin ON public.evaluations FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY evaluations_delete_teacher_scoped ON public.evaluations FOR DELETE TO authenticated USING (true);
CREATE POLICY evaluations_insert_scoped ON public.evaluations FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.teacher_has_student_in_circle(student_id,circle_id));
CREATE POLICY evaluations_select_scoped ON public.evaluations FOR SELECT TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]) OR private.can_access_student(student_id));
CREATE POLICY evaluations_update_scoped ON public.evaluations FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY monthly_reports_guardian_read ON public.monthly_guardian_reports FOR SELECT TO authenticated USING (guardian_id = (SELECT auth.uid()));
CREATE POLICY monthly_reports_manager_read ON public.monthly_guardian_reports FOR SELECT TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY monthly_reports_teacher_read ON public.monthly_guardian_reports FOR SELECT TO authenticated USING (false);
CREATE POLICY monthly_reports_delete_admin ON public.monthly_guardian_reports FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));

CREATE POLICY notifications_admin_insert ON public.notifications FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY notifications_admin_delete ON public.notifications FOR DELETE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY notifications_select_recipient ON public.notifications FOR SELECT TO authenticated USING (recipient_id = (SELECT auth.uid()));
CREATE POLICY notifications_recipient_mark_read ON public.notifications FOR UPDATE TO authenticated USING (recipient_id = (SELECT auth.uid())) WITH CHECK (recipient_id = (SELECT auth.uid()));

CREATE POLICY notification_deliveries_admin_insert ON public.notification_deliveries FOR INSERT TO authenticated WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY notification_deliveries_admin_read ON public.notification_deliveries FOR SELECT TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY notification_deliveries_admin_update ON public.notification_deliveries FOR UPDATE TO authenticated USING (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[])) WITH CHECK (private.has_any_role(ARRAY['admin','supervisor']::public.app_role[]));
CREATE POLICY notification_deliveries_recipient_read ON public.notification_deliveries FOR SELECT TO authenticated USING (recipient_id = (SELECT auth.uid()));