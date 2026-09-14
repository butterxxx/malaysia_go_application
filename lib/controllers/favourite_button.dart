-- Favourite Places
-- One row per (user, place). RLS assumed enabled on public schema like other tables.

CREATE TABLE public.favorite_places (
id uuid NOT NULL DEFAULT gen_random_uuid(),
user_id uuid NOT NULL,
place_id uuid NOT NULL,
created_at timestamp with time zone NOT NULL DEFAULT now(),
CONSTRAINT favorite_places_pkey PRIMARY KEY (id),
CONSTRAINT favorite_places_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id),
CONSTRAINT favorite_places_place_id_fkey FOREIGN KEY (place_id) REFERENCES public.places(id),
CONSTRAINT favorite_places_unique_user_place UNIQUE (user_id, place_id)
);

CREATE INDEX idx_favorite_places_user_id ON public.favorite_places (user_id);

-- RLS (mirrors the pattern used for trip_checkins / posts etc.)
ALTER TABLE public.favorite_places ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users manage their own favorites"
ON public.favorite_places
FOR ALL
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);