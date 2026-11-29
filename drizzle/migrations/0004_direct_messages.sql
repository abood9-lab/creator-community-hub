CREATE TABLE public.dm_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_a uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  user_b uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  last_message_at timestamptz NOT NULL DEFAULT now(),
  CHECK (user_a < user_b),
  UNIQUE (user_a, user_b)
);
GRANT SELECT ON public.dm_conversations TO authenticated;
GRANT ALL ON public.dm_conversations TO service_role;
ALTER TABLE public.dm_conversations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Participants read conversations" ON public.dm_conversations FOR SELECT TO authenticated
  USING ((select auth.uid()) IN (user_a, user_b));

CREATE TABLE public.dm_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.dm_conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 4000),
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz
);
CREATE INDEX dm_messages_conv_created_idx ON public.dm_messages (conversation_id, created_at);
CREATE INDEX dm_messages_recipient_unread_idx ON public.dm_messages (recipient_id) WHERE read_at IS NULL;
GRANT SELECT, INSERT ON public.dm_messages TO authenticated;
GRANT UPDATE (read_at) ON public.dm_messages TO authenticated;
GRANT ALL ON public.dm_messages TO service_role;
ALTER TABLE public.dm_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Participants read messages" ON public.dm_messages FOR SELECT TO authenticated
  USING ((select auth.uid()) IN (sender_id, recipient_id));
CREATE POLICY "Participants send messages" ON public.dm_messages FOR INSERT TO authenticated
  WITH CHECK (
    sender_id = (select auth.uid()) AND sender_id <> recipient_id
    AND EXISTS (SELECT 1 FROM public.dm_conversations c WHERE c.id = conversation_id
      AND least(sender_id, recipient_id) = c.user_a AND greatest(sender_id, recipient_id) = c.user_b)
  );
CREATE POLICY "Recipient marks read" ON public.dm_messages FOR UPDATE TO authenticated
  USING (recipient_id = (select auth.uid())) WITH CHECK (recipient_id = (select auth.uid()));

CREATE FUNCTION public.dm_touch_conversation() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.dm_conversations SET last_message_at = NEW.created_at WHERE id = NEW.conversation_id;
  RETURN NEW;
END $$;
CREATE TRIGGER dm_messages_touch AFTER INSERT ON public.dm_messages FOR EACH ROW EXECUTE FUNCTION public.dm_touch_conversation();

CREATE FUNCTION public.start_dm_conversation(p_other uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE me uuid := auth.uid(); conv uuid;
BEGIN
  IF me IS NULL THEN RAISE EXCEPTION 'Not signed in'; END IF;
  IF p_other IS NULL OR p_other = me THEN RAISE EXCEPTION 'Invalid recipient'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = p_other) THEN RAISE EXCEPTION 'User not found'; END IF;
  INSERT INTO public.dm_conversations (user_a, user_b) VALUES (least(me, p_other), greatest(me, p_other))
    ON CONFLICT (user_a, user_b) DO NOTHING;
  SELECT id INTO conv FROM public.dm_conversations WHERE user_a = least(me, p_other) AND user_b = greatest(me, p_other);
  RETURN conv;
END $$;
REVOKE ALL ON FUNCTION public.start_dm_conversation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_dm_conversation(uuid) TO authenticated;

CREATE FUNCTION public.list_dm_conversations()
RETURNS TABLE (
  id uuid, last_message_at timestamptz, other_id uuid, other_username text, other_display_name text,
  other_photo_url text, other_job_title text, last_body text, last_sender_id uuid, unread_count bigint
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT c.id, c.last_message_at, p.id, p.username, p.display_name, p.photo_url, p.job_title,
    lm.body, lm.sender_id,
    (SELECT count(*) FROM public.dm_messages m WHERE m.conversation_id = c.id AND m.recipient_id = auth.uid() AND m.read_at IS NULL)
  FROM public.dm_conversations c
  JOIN public.profiles p ON p.id = CASE WHEN c.user_a = auth.uid() THEN c.user_b ELSE c.user_a END
  LEFT JOIN LATERAL (SELECT m.body, m.sender_id FROM public.dm_messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC LIMIT 1) lm ON true
  WHERE auth.uid() IN (c.user_a, c.user_b)
  ORDER BY c.last_message_at DESC
  LIMIT 200;
$$;
REVOKE ALL ON FUNCTION public.list_dm_conversations() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_dm_conversations() TO authenticated;

ALTER PUBLICATION supabase_realtime ADD TABLE public.dm_messages;