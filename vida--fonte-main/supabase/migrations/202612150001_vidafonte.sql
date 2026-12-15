-- VIDAFONTE | Supabase / PostgreSQL
-- Executar uma única vez num projeto Supabase novo.
-- Dados de crianças e saúde são privados. RLS ativo em todas as tabelas.

create extension if not exists pgcrypto;

-- PERFIS DE ENCARREGADOS E EQUIPA
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  preferred_language text not null default 'pt',
  role text not null default 'parent' check (role in ('parent','professional','admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, full_name, phone)
  values (new.id,
          coalesce(new.raw_user_meta_data ->> 'full_name',''),
          nullif(new.raw_user_meta_data ->> 'phone',''));
  return new;
end; $$;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.protect_profile_role()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.role is distinct from old.role
     and current_user not in ('postgres','supabase_admin') then
    raise exception 'Alteração de função não autorizada';
  end if;
  return new;
end; $$;
create trigger protect_user_role before update on public.profiles
for each row execute function public.protect_profile_role();

-- CRIANÇAS: conta do encarregado é criada primeiro; criança é adicionada depois.
create table public.children (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  date_of_birth date not null,
  sex text not null default 'not_specified' check (sex in ('male','female','not_specified')),
  neighborhood text,
  phone_contact text,
  photo_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (date_of_birth <= current_date)
);

create table public.child_guardians (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  relationship text not null default 'guardian',
  is_primary boolean not null default false,
  created_at timestamptz not null default now(),
  unique(child_id,user_id)
);

create or replace function public.attach_child_guardian()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Sessão necessária para registar criança'; end if;
  insert into public.child_guardians(child_id,user_id,is_primary)
  values(new.id,auth.uid(),true);
  return new;
end; $$;
create trigger attach_guardian after insert on public.children
for each row execute function public.attach_child_guardian();

create or replace function public.validate_child_age()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.date_of_birth > current_date or new.date_of_birth <= (current_date - interval '10 years')::date then
    raise exception 'A VidaFonte destina-se a crianças com menos de 10 anos';
  end if;
  return new;
end; $$;
create trigger validate_child_age_before_write
before insert or update of date_of_birth on public.children
for each row execute function public.validate_child_age();

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='admin');
$$;
create or replace function public.is_child_guardian(p_child_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.child_guardians cg where cg.child_id=p_child_id and cg.user_id=auth.uid());
$$;

-- CRESCIMENTO
create table public.growth_measurements (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  measured_at date not null default current_date,
  weight_kg numeric(6,2) check (weight_kg is null or weight_kg > 0),
  height_cm numeric(6,2) check (height_cm is null or height_cm > 0),
  arm_circumference_cm numeric(6,2) check (arm_circumference_cm is null or arm_circumference_cm > 0),
  head_circumference_cm numeric(6,2) check (head_circumference_cm is null or head_circumference_cm > 0),
  notes text,
  recorded_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- NUTRIÇÃO E SAÚDE
create table public.nutrition_records (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  record_date date not null default current_date,
  meal_type text,
  food_description text not null,
  quantity text,
  observations text,
  recorded_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);
create table public.health_records (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  record_date date not null default current_date,
  record_type text not null,
  description text not null,
  institution text,
  professional_name text,
  attachment_path text,
  recorded_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- CONTEÚDO EDUCATIVO
create table public.learning_modules (
  id uuid primary key default gen_random_uuid(), title text not null,
  description text, category text, language text not null default 'pt',
  cover_path text, published boolean not null default false,
  created_at timestamptz not null default now()
);
create table public.lessons (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.learning_modules(id) on delete cascade,
  title text not null, content text, video_path text,
  duration_minutes integer not null default 0 check(duration_minutes >= 0),
  position integer not null default 0, published boolean not null default false
);
create table public.videos (
  id uuid primary key default gen_random_uuid(), title text not null,
  description text, video_path text not null, thumbnail_path text,
  language text not null default 'pt', category text,
  published boolean not null default false, created_at timestamptz not null default now()
);
create table public.lesson_progress (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid references public.children(id) on delete set null,
  completed boolean not null default false, completed_at timestamptz,
  unique(lesson_id,user_id,child_id)
);

-- QUESTIONÁRIOS. GABARITO separado e nunca exposto ao cliente.
create table public.quizzes (
  id uuid primary key default gen_random_uuid(),
  module_id uuid references public.learning_modules(id) on delete set null,
  title text not null, description text, published boolean not null default false
);
create table public.quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  question text not null, position integer not null default 0
);
create table public.quiz_options (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.quiz_questions(id) on delete cascade,
  option_text text not null, position integer not null default 0
);
create table public.quiz_answer_keys (
  question_id uuid primary key references public.quiz_questions(id) on delete cascade,
  correct_option_id uuid not null references public.quiz_options(id)
);
create table public.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id),
  user_id uuid not null references public.profiles(id),
  child_id uuid references public.children(id) on delete set null,
  score numeric(5,2), completed_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.quiz_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.quiz_attempts(id) on delete cascade,
  question_id uuid not null references public.quiz_questions(id),
  selected_option_id uuid references public.quiz_options(id),
  unique(attempt_id,question_id)
);

-- ASSISTENTE BENILDO
create table public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid references public.children(id) on delete set null,
  title text not null default 'Nova conversa',
  created_at timestamptz not null default now()
);
create table public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.ai_conversations(id) on delete cascade,
  sender text not null check(sender in ('user','assistant')),
  message text not null, created_at timestamptz not null default now()
);

-- CONSENTIMENTO, PROFISSIONAIS E NOTIFICAÇÕES
create table public.consents (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  guardian_id uuid not null references public.profiles(id),
  consent_type text not null, accepted boolean not null default false,
  version text not null, accepted_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.professional_links (
  id uuid primary key default gen_random_uuid(),
  professional_id uuid not null references public.profiles(id),
  child_id uuid not null references public.children(id) on delete cascade,
  access_level text not null default 'read' check(access_level in ('read','write')),
  approved_by uuid references public.profiles(id), approved_at timestamptz,
  unique(professional_id,child_id)
);
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null, message text not null,
  notification_type text not null default 'general',
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- DENÚNCIAS: conteúdo sensível, não permitir leitura pelo público.
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  submitted_by uuid references public.profiles(id) on delete set null,
  report_type text not null check(report_type in ('child_nutrition','health_facility')),
  child_name text, child_age_years integer check(child_age_years is null or child_age_years between 0 and 18),
  locality text, facility_name text, description text not null,
  reporter_name text, reporter_contact text,
  status text not null default 'received' check(status in ('received','under_review','referred','closed')),
  created_at timestamptz not null default now()
);

-- UPDATED_AT
create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at=now(); return new; end; $$;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
create trigger children_updated_at before update on public.children for each row execute function public.set_updated_at();

-- RLS ON: nenhuma tabela de dados pessoais fica exposta por omissão.
alter table public.profiles enable row level security;
alter table public.children enable row level security;
alter table public.child_guardians enable row level security;
alter table public.growth_measurements enable row level security;
alter table public.nutrition_records enable row level security;
alter table public.health_records enable row level security;
alter table public.learning_modules enable row level security;
alter table public.lessons enable row level security;
alter table public.videos enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.quizzes enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.quiz_options enable row level security;
alter table public.quiz_answer_keys enable row level security;
alter table public.quiz_attempts enable row level security;
alter table public.quiz_answers enable row level security;
alter table public.ai_conversations enable row level security;
alter table public.ai_messages enable row level security;
alter table public.consents enable row level security;
alter table public.professional_links enable row level security;
alter table public.notifications enable row level security;
alter table public.reports enable row level security;

-- PROFILES
create policy profile_read_self on public.profiles for select to authenticated using(id=auth.uid() or public.is_admin());
create policy profile_update_self on public.profiles for update to authenticated using(id=auth.uid() or public.is_admin()) with check(id=auth.uid() or public.is_admin());

-- CHILDREN & GUARDIANS
create policy child_read_authorized on public.children for select to authenticated using(public.is_child_guardian(id) or public.is_admin());
create policy child_insert_authenticated on public.children for insert to authenticated with check(auth.uid() is not null);
create policy child_update_authorized on public.children for update to authenticated using(public.is_child_guardian(id) or public.is_admin()) with check(public.is_child_guardian(id) or public.is_admin());
create policy child_delete_admin on public.children for delete to authenticated using(public.is_admin());
create policy guardian_read_self on public.child_guardians for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy guardian_admin_manage on public.child_guardians for all to authenticated using(public.is_admin()) with check(public.is_admin());

-- PRIVATE CHILD RECORDS
create policy growth_guardian_all on public.growth_measurements for all to authenticated using(public.is_child_guardian(child_id) or public.is_admin()) with check(public.is_child_guardian(child_id) or public.is_admin());
create policy nutrition_guardian_all on public.nutrition_records for all to authenticated using(public.is_child_guardian(child_id) or public.is_admin()) with check(public.is_child_guardian(child_id) or public.is_admin());
create policy health_guardian_all on public.health_records for all to authenticated using(public.is_child_guardian(child_id) or public.is_admin()) with check(public.is_child_guardian(child_id) or public.is_admin());
create policy consent_guardian_all on public.consents for all to authenticated using(guardian_id=auth.uid() or public.is_admin()) with check((guardian_id=auth.uid() and public.is_child_guardian(child_id)) or public.is_admin());

-- PUBLISHED CONTENT / ADMINISTRATION
create policy modules_read_published on public.learning_modules for select to authenticated using(published or public.is_admin());
create policy modules_admin_all on public.learning_modules for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy lessons_read_published on public.lessons for select to authenticated using((published and exists(select 1 from public.learning_modules m where m.id=module_id and m.published)) or public.is_admin());
create policy lessons_admin_all on public.lessons for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy videos_read_published on public.videos for select to authenticated using(published or public.is_admin());
create policy videos_admin_all on public.videos for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy progress_own on public.lesson_progress for all to authenticated using(user_id=auth.uid() or public.is_admin()) with check((user_id=auth.uid() and (child_id is null or public.is_child_guardian(child_id))) or public.is_admin());
create policy quizzes_read_published on public.quizzes for select to authenticated using(published or public.is_admin());
create policy quizzes_admin_all on public.quizzes for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy questions_read_published on public.quiz_questions for select to authenticated using(exists(select 1 from public.quizzes q where q.id=quiz_id and q.published) or public.is_admin());
create policy questions_admin_all on public.quiz_questions for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy options_read_published on public.quiz_options for select to authenticated using(exists(select 1 from public.quiz_questions q join public.quizzes z on z.id=q.quiz_id where q.id=question_id and z.published) or public.is_admin());
create policy options_admin_all on public.quiz_options for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy answer_keys_admin_only on public.quiz_answer_keys for all to authenticated using(public.is_admin()) with check(public.is_admin());

-- SCORES: utilizador pode criar tentativa e respostas, mas não atribuir a própria pontuação.
create policy attempts_read_own on public.quiz_attempts for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy attempts_insert_own on public.quiz_attempts for insert to authenticated with check(user_id=auth.uid() and (child_id is null or public.is_child_guardian(child_id)));
create policy answers_read_own on public.quiz_answers for select to authenticated using(exists(select 1 from public.quiz_attempts a where a.id=attempt_id and (a.user_id=auth.uid() or public.is_admin())));
create policy answers_insert_own on public.quiz_answers for insert to authenticated with check(exists(select 1 from public.quiz_attempts a where a.id=attempt_id and a.user_id=auth.uid()));

-- AI: cliente lê as próprias conversas e só pode inserir mensagens do utilizador.
create policy ai_conversations_own on public.ai_conversations for all to authenticated using(user_id=auth.uid() or public.is_admin()) with check((user_id=auth.uid() and (child_id is null or public.is_child_guardian(child_id))) or public.is_admin());
create policy ai_messages_read_own on public.ai_messages for select to authenticated using(exists(select 1 from public.ai_conversations c where c.id=conversation_id and (c.user_id=auth.uid() or public.is_admin())));
create policy ai_messages_insert_user on public.ai_messages for insert to authenticated with check(sender='user' and exists(select 1 from public.ai_conversations c where c.id=conversation_id and c.user_id=auth.uid()));

-- NOTIFICATIONS
create policy notifications_own on public.notifications for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy notifications_update_own on public.notifications for update to authenticated using(user_id=auth.uid() or public.is_admin()) with check(user_id=auth.uid() or public.is_admin());

-- PROFESSIONAL LINKS: leitura só depois de aprovação; gestão apenas admin.
create policy professional_links_read_approved on public.professional_links for select to authenticated using((professional_id=auth.uid() and approved_at is not null) or public.is_child_guardian(child_id) or public.is_admin());
create policy professional_links_admin_all on public.professional_links for all to authenticated using(public.is_admin()) with check(public.is_admin());

-- REPORTS: apenas utilizador autenticado submete; apenas admin consulta/actualiza.
create policy reports_submit_authenticated on public.reports for insert to authenticated with check(submitted_by=auth.uid());
create policy reports_admin_read on public.reports for select to authenticated using(public.is_admin());
create policy reports_admin_update on public.reports for update to authenticated using(public.is_admin()) with check(public.is_admin());

-- Permissões SQL base. RLS decide as linhas visíveis.
grant usage on schema public to authenticated;
grant select,insert,update,delete on all tables in schema public to authenticated;
revoke all on public.quiz_answer_keys from anon, authenticated;
revoke all on public.reports from anon;

-- Índices
create index child_guardians_user_idx on public.child_guardians(user_id);
create index child_guardians_child_idx on public.child_guardians(child_id);
create index growth_child_date_idx on public.growth_measurements(child_id,measured_at desc);
create index nutrition_child_date_idx on public.nutrition_records(child_id,record_date desc);
create index health_child_date_idx on public.health_records(child_id,record_date desc);
create index ai_conversations_user_idx on public.ai_conversations(user_id,created_at desc);
create index ai_messages_conversation_idx on public.ai_messages(conversation_id,created_at);
create index notifications_user_idx on public.notifications(user_id,is_read);
create index reports_status_date_idx on public.reports(status,created_at desc);
