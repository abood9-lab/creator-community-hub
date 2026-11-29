CREATE TABLE public.community_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('post', 'reel')),
  body TEXT NOT NULL DEFAULT '' CHECK (char_length(body) <= 2200),
  media_path TEXT,
  media_type TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (char_length(btrim(body)) > 0 OR media_path IS NOT NULL),
  CHECK (
    (kind = 'reel' AND media_path IS NOT NULL AND media_type LIKE 'video/%')
    OR
    (kind = 'post' AND (
      (media_path IS NULL AND media_type IS NULL)
      OR (media_path IS NOT NULL AND media_type LIKE 'image/%')
    ))
  )
);
GRANT SELECT ON public.community_posts TO anon;
GRANT SELECT, INSERT, DELETE ON public.community_posts TO authenticated;
GRANT ALL ON public.community_posts TO service_role;
ALTER TABLE public.community_posts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Community posts are publicly readable"
ON public.community_posts FOR SELECT TO anon, authenticated
USING (true);
CREATE POLICY "Members can publish their own community posts"
ON public.community_posts FOR INSERT TO authenticated
WITH CHECK (author_id = (select auth.uid()));
CREATE POLICY "Authors can delete their own community posts"
ON public.community_posts FOR DELETE TO authenticated
USING (author_id = (select auth.uid()));

CREATE TABLE public.community_likes (
  post_id UUID NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (post_id, user_id)
);
GRANT SELECT, INSERT, DELETE ON public.community_likes TO authenticated;
GRANT ALL ON public.community_likes TO service_role;
ALTER TABLE public.community_likes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Members can read their own community likes"
ON public.community_likes FOR SELECT TO authenticated
USING (user_id = (select auth.uid()));
CREATE POLICY "Members can add their own community likes"
ON public.community_likes FOR INSERT TO authenticated
WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "Members can remove their own community likes"
ON public.community_likes FOR DELETE TO authenticated
USING (user_id = (select auth.uid()));

CREATE TABLE public.community_comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body TEXT NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.community_comments TO anon;
GRANT SELECT, INSERT, DELETE ON public.community_comments TO authenticated;
GRANT ALL ON public.community_comments TO service_role;
ALTER TABLE public.community_comments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Community comments are publicly readable"
ON public.community_comments FOR SELECT TO anon, authenticated
USING (true);
CREATE POLICY "Members can add their own community comments"
ON public.community_comments FOR INSERT TO authenticated
WITH CHECK (author_id = (select auth.uid()));
CREATE POLICY "Authors can delete their own community comments"
ON public.community_comments FOR DELETE TO authenticated
USING (author_id = (select auth.uid()));

CREATE INDEX community_posts_created_at_idx ON public.community_posts (created_at DESC);
CREATE INDEX community_posts_author_created_idx ON public.community_posts (author_id, created_at DESC);
CREATE INDEX community_likes_user_post_idx ON public.community_likes (user_id, post_id);
CREATE INDEX community_comments_post_created_idx ON public.community_comments (post_id, created_at);
CREATE INDEX community_comments_author_idx ON public.community_comments (author_id);

CREATE FUNCTION public.list_community_posts(
  p_limit INTEGER DEFAULT 50,
  p_kind TEXT DEFAULT NULL,
  p_post_id UUID DEFAULT NULL
)
RETURNS TABLE (
  id UUID,
  kind TEXT,
  body TEXT,
  media_path TEXT,
  media_type TEXT,
  created_at TIMESTAMPTZ,
  author_id UUID,
  author_username TEXT,
  author_display_name TEXT,
  author_photo_url TEXT,
  like_count BIGINT,
  comment_count BIGINT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    p.id, p.kind, p.body, p.media_path, p.media_type, p.created_at,
    pr.id, pr.username, pr.display_name, pr.photo_url,
    (SELECT count(*) FROM public.community_likes l WHERE l.post_id = p.id),
    (SELECT count(*) FROM public.community_comments c WHERE c.post_id = p.id)
  FROM public.community_posts p
  JOIN public.profiles pr ON pr.id = p.author_id
  WHERE (p_kind IS NULL OR p.kind = p_kind)
    AND (p_post_id IS NULL OR p.id = p_post_id)
  ORDER BY p.created_at DESC
  LIMIT least(greatest(p_limit, 1), 100);
$$;
REVOKE EXECUTE ON FUNCTION public.list_community_posts(INTEGER, TEXT, UUID) FROM public;
GRANT EXECUTE ON FUNCTION public.list_community_posts(INTEGER, TEXT, UUID) TO anon, authenticated, service_role;

CREATE FUNCTION public.list_community_comments(p_post_id UUID)
RETURNS TABLE (
  id UUID,
  post_id UUID,
  body TEXT,
  created_at TIMESTAMPTZ,
  author_id UUID,
  author_username TEXT,
  author_display_name TEXT,
  author_photo_url TEXT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT c.id, c.post_id, c.body, c.created_at, pr.id, pr.username, pr.display_name, pr.photo_url
  FROM public.community_comments c
  JOIN public.profiles pr ON pr.id = c.author_id
  WHERE c.post_id = p_post_id
  ORDER BY c.created_at ASC;
$$;
REVOKE EXECUTE ON FUNCTION public.list_community_comments(UUID) FROM public;
GRANT EXECUTE ON FUNCTION public.list_community_comments(UUID) TO anon, authenticated, service_role;

CREATE POLICY "Community media is publicly readable"
ON storage.objects FOR SELECT TO anon, authenticated
USING (bucket_id = 'community-media');
CREATE POLICY "Members can upload community media to their folder"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'community-media'
  AND (storage.foldername(name))[1] = (select auth.uid())::text
);
CREATE POLICY "Members can delete community media from their folder"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'community-media'
  AND (storage.foldername(name))[1] = (select auth.uid())::text
);