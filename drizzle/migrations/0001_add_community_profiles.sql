ALTER TABLE public.projects
  ADD COLUMN visibility text NOT NULL DEFAULT 'private',
  ADD COLUMN description text NOT NULL DEFAULT '',
  ADD COLUMN published_at timestamptz;

ALTER TABLE public.projects
  ADD CONSTRAINT projects_visibility_check CHECK (visibility IN ('private', 'public'));

CREATE INDEX projects_public_owner_idx ON public.projects (owner_id, published_at DESC) WHERE visibility = 'public';

UPDATE public.profiles SET username = 'user-' || substr(replace(id::text, '-', ''), 1, 10) WHERE username = '';
CREATE UNIQUE INDEX profiles_username_unique_idx ON public.profiles (lower(username)) WHERE username <> '';

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, display_name, username, photo_url)
  VALUES (
    NEW.id,
    COALESCE(NEW.email, ''),
    COALESCE(NEW.raw_user_meta_data->>'display_name', NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', split_part(COALESCE(NEW.email, ''), '@', 1)),
    'user-' || substr(replace(NEW.id::text, '-', ''), 1, 10),
    COALESCE(NEW.raw_user_meta_data->>'avatar_url', '')
  )
  ON CONFLICT (id) DO NOTHING;
  INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'user') ON CONFLICT DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.search_public_profiles(p_query text DEFAULT '', p_limit integer DEFAULT 30)
RETURNS TABLE (
  id uuid, username text, display_name text, bio text, photo_url text, cover_url text,
  job_title text, location text, website text, github_username text, skills_tags text[],
  created_at timestamptz, public_projects bigint
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.username, p.display_name, p.bio, p.photo_url, p.cover_url,
    p.job_title, p.location, p.website, p.github_username, p.skills_tags, p.created_at,
    (SELECT count(*) FROM public.projects pr WHERE pr.owner_id = p.id AND pr.visibility = 'public') AS public_projects
  FROM public.profiles p
  WHERE trim(COALESCE(p_query, '')) = ''
    OR p.display_name ILIKE '%' || trim(p_query) || '%'
    OR p.username ILIKE '%' || trim(p_query) || '%'
    OR p.job_title ILIKE '%' || trim(p_query) || '%'
    OR EXISTS (SELECT 1 FROM unnest(p.skills_tags) tag WHERE tag ILIKE '%' || trim(p_query) || '%')
  ORDER BY public_projects DESC, p.display_name ASC, p.created_at DESC
  LIMIT least(50, greatest(1, COALESCE(p_limit, 30)));
$$;

CREATE OR REPLACE FUNCTION public.get_public_profile(p_username text)
RETURNS TABLE (
  id uuid, username text, display_name text, bio text, photo_url text, cover_url text,
  job_title text, location text, website text, github_username text, skills_tags text[],
  created_at timestamptz, public_projects bigint
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.username, p.display_name, p.bio, p.photo_url, p.cover_url,
    p.job_title, p.location, p.website, p.github_username, p.skills_tags, p.created_at,
    (SELECT count(*) FROM public.projects pr WHERE pr.owner_id = p.id AND pr.visibility = 'public') AS public_projects
  FROM public.profiles p
  WHERE lower(p.username) = lower(trim(p_username))
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.list_public_projects(p_owner_id uuid)
RETURNS TABLE (
  id text, name text, description text, total_files integer, total_bytes bigint,
  updated_at timestamptz, published_at timestamptz
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT pr.id, pr.name, pr.description, pr.total_files, pr.total_bytes, pr.updated_at, pr.published_at
  FROM public.projects pr
  WHERE pr.owner_id = p_owner_id AND pr.visibility = 'public'
  ORDER BY pr.published_at DESC NULLS LAST, pr.updated_at DESC
  LIMIT 100;
$$;

CREATE OR REPLACE FUNCTION public.get_public_project(p_project_id text)
RETURNS TABLE (
  id text, owner_id uuid, name text, description text, total_files integer, total_bytes bigint,
  updated_at timestamptz, published_at timestamptz,
  owner_username text, owner_display_name text, owner_photo_url text
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT pr.id, pr.owner_id, pr.name, pr.description, pr.total_files, pr.total_bytes,
    pr.updated_at, pr.published_at, p.username, p.display_name, p.photo_url
  FROM public.projects pr
  JOIN public.profiles p ON p.id = pr.owner_id
  WHERE pr.id = p_project_id AND pr.visibility = 'public'
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.list_public_project_files(p_project_id text)
RETURNS TABLE (relative_path text, content text, mime_type text, size_bytes bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT pf.relative_path, pf.content, pf.mime_type, pf.size_bytes
  FROM public.project_files pf
  WHERE pf.project_id = p_project_id
    AND EXISTS (SELECT 1 FROM public.projects pr WHERE pr.id = pf.project_id AND pr.visibility = 'public')
  ORDER BY pf.relative_path
  LIMIT 500;
$$;

REVOKE ALL ON FUNCTION public.search_public_profiles(text, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_public_profile(text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.list_public_projects(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_public_project(text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.list_public_project_files(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_public_profiles(text, integer) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_public_profile(text) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.list_public_projects(uuid) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_public_project(text) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.list_public_project_files(text) TO anon, authenticated, service_role;