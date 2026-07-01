-- Enable Supabase Realtime for room_catalog (facilities management sync)
-- Run in Supabase Dashboard → SQL Editor

alter publication supabase_realtime add table public.room_catalog;
