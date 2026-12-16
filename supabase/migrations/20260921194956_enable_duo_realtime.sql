do $$
begin
  begin
    alter publication supabase_realtime add table public.check_ins;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.prayers;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.heart_verses;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.plan_completions;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.plan_answers;
  exception when duplicate_object then null;
  end;
end $$;
