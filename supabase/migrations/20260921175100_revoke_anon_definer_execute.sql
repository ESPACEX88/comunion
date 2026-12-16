revoke execute on function public.create_duo(text) from anon, public;
revoke execute on function public.join_duo(text) from anon, public;
revoke execute on function public.is_duo_member(uuid) from anon, public, authenticated;
revoke execute on function public.handle_new_user() from anon, public, authenticated;

grant execute on function public.create_duo(text) to authenticated;
grant execute on function public.join_duo(text) to authenticated;
