-- Store the circle that should be linked to a teacher when their login code
-- creates their Auth user for the first time.
ALTER TABLE public.login_codes
  ADD COLUMN IF NOT EXISTS assigned_circle_id uuid
  REFERENCES public.circles(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_login_codes_assigned_circle_id
  ON public.login_codes(assigned_circle_id);
