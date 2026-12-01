-- BASE COMPLETA do Pedro's HQ para um projeto Supabase NOVO e VAZIO.
-- Cria tarefas, notas, compras, links e todo o modulo de financas, ja com dono em cada linha
-- (user_id), RLS "so o dono" em todas as tabelas, anon sem nenhum privilegio e o limite
-- progressivo de tentativas de login. Roda uma vez, numa transacao: se algo falhar, nada fica.
--
-- Depois de rodar: crie o seu usuario em Authentication > Users e desligue
-- "Allow new users to sign up" (Authentication > Sign In / Providers).

begin;

-- ── utilidades ──────────────────────────────────────────────────────────────

create or replace function public.update_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- ── tarefas ─────────────────────────────────────────────────────────────────

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  color text not null default '#f97316',
  description text,
  archived boolean not null default false,
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null references public.projects(id) on delete cascade,
  title text not null,
  description text not null default '',
  status text not null default 'todo' check (status in ('backlog', 'todo', 'doing', 'waiting', 'done')),
  priority integer not null default 2 check (priority in (1, 2, 3)),
  due_date date,
  position integer not null default 0,
  recurrence text,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.subtasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  task_id uuid not null references public.tasks(id) on delete cascade,
  title text not null,
  done boolean not null default false,
  position integer not null default 0,
  created_at timestamptz not null default now()
);

create table public.task_tags (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  task_id uuid not null references public.tasks(id) on delete cascade,
  tag text not null,
  created_at timestamptz not null default now(),
  unique (task_id, tag)
);

create table public.task_comments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  task_id uuid not null references public.tasks(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

create table public.project_links (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null references public.projects(id) on delete cascade,
  title text not null,
  url text not null,
  created_at timestamptz not null default now()
);

create table public.project_notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null unique references public.projects(id) on delete cascade,
  content text not null default '',
  updated_at timestamptz not null default now()
);

create table public.bookmarks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null default '',
  url text not null,
  tag text not null default '',
  created_at timestamptz not null default now()
);

create table public.notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null default '',
  body text not null default '',
  project_id uuid references public.projects(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  url text,
  urls jsonb not null default '[]'::jsonb,
  price_cents integer not null default 0,
  qty integer not null default 1,
  category text not null default 'pessoal',
  description text,
  bought boolean not null default false,
  bought_at timestamptz,
  created_at timestamptz not null default now()
);

-- ── financas ────────────────────────────────────────────────────────────────

create table public.financas_contas (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nome text not null,
  tipo text not null check (tipo in ('conta_corrente', 'poupanca', 'dinheiro', 'investimento', 'cartao_credito')),
  saldo_inicial numeric(14,2) default 0,
  cor text,
  icone text,
  ativa boolean default true,
  ordem int default 0,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table public.financas_cartoes (
  id uuid primary key default gen_random_uuid(),
  conta_id uuid not null unique references public.financas_contas(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  limite numeric(14,2),
  dia_fechamento int not null check (dia_fechamento between 1 and 31),
  dia_vencimento int not null check (dia_vencimento between 1 and 31),
  bandeira text,
  ultimos_digitos text,
  created_at timestamptz default now()
);

create table public.financas_categorias (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nome text not null,
  tipo text not null check (tipo in ('receita', 'despesa')),
  categoria_pai_id uuid references public.financas_categorias(id) on delete set null,
  cor text,
  icone text,
  ativa boolean default true,
  created_at timestamptz default now()
);

create table public.financas_faturas (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  cartao_id uuid not null references public.financas_cartoes(id) on delete cascade,
  mes_referencia date not null,
  data_fechamento date not null,
  data_vencimento date not null,
  valor_total numeric(14,2) default 0,
  paga boolean default false,
  data_pagamento date,
  created_at timestamptz default now(),
  unique (cartao_id, mes_referencia)
);

create table public.financas_recorrencias (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  conta_id uuid not null references public.financas_contas(id),
  categoria_id uuid references public.financas_categorias(id),
  descricao text not null,
  valor numeric(14,2) not null,
  tipo text not null check (tipo in ('receita', 'despesa')),
  frequencia text not null check (frequencia in ('diaria', 'semanal', 'quinzenal', 'mensal', 'bimestral', 'trimestral', 'semestral', 'anual')),
  dia_do_mes int check (dia_do_mes between 1 and 31),
  data_inicio date not null,
  data_fim date,
  proxima_geracao date not null,
  ativa boolean default true,
  gerar_como_pago boolean default false,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table public.financas_lancamentos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  conta_id uuid not null references public.financas_contas(id),
  categoria_id uuid references public.financas_categorias(id) on delete set null,
  descricao text not null,
  valor numeric(14,2) not null check (valor > 0),
  tipo text not null check (tipo in ('receita', 'despesa', 'transferencia')),
  data date not null,
  data_pagamento date,
  pago boolean default false,
  observacao text,
  conta_destino_id uuid references public.financas_contas(id),
  fatura_id uuid references public.financas_faturas(id) on delete set null,
  parcela_atual int,
  parcela_total int,
  compra_pai_id uuid references public.financas_lancamentos(id) on delete cascade,
  recorrencia_id uuid references public.financas_recorrencias(id) on delete set null,
  tarefa_id uuid references public.tasks(id) on delete set null,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table public.financas_tags (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nome text not null,
  cor text,
  created_at timestamptz default now(),
  unique (user_id, nome)
);

create table public.financas_lancamento_tags (
  lancamento_id uuid not null references public.financas_lancamentos(id) on delete cascade,
  tag_id uuid not null references public.financas_tags(id) on delete cascade,
  primary key (lancamento_id, tag_id)
);

create table public.financas_orcamentos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  categoria_id uuid references public.financas_categorias(id) on delete cascade,
  mes_referencia date not null,
  valor_planejado numeric(14,2) not null,
  created_at timestamptz default now(),
  unique (user_id, categoria_id, mes_referencia)
);

-- ── gatilhos de updated_at ──────────────────────────────────────────────────

create trigger projects_updated_at before update on public.projects for each row execute function public.update_updated_at();
create trigger tasks_updated_at before update on public.tasks for each row execute function public.update_updated_at();
create trigger project_notes_updated_at before update on public.project_notes for each row execute function public.update_updated_at();
create trigger notes_updated_at before update on public.notes for each row execute function public.update_updated_at();
create trigger financas_contas_updated_at before update on public.financas_contas for each row execute function public.update_updated_at();
create trigger financas_lancamentos_updated_at before update on public.financas_lancamentos for each row execute function public.update_updated_at();
create trigger financas_recorrencias_updated_at before update on public.financas_recorrencias for each row execute function public.update_updated_at();

-- ── indices (user_id para o RLS; chaves estrangeiras e filtros mais usados) ─

create index projects_user_id_idx on public.projects (user_id);
create index tasks_user_id_idx on public.tasks (user_id);
create index tasks_project_id_idx on public.tasks (project_id);
create index tasks_status_idx on public.tasks (status);
create index tasks_due_date_idx on public.tasks (due_date);
create index subtasks_user_id_idx on public.subtasks (user_id);
create index subtasks_task_id_idx on public.subtasks (task_id);
create index task_tags_user_id_idx on public.task_tags (user_id);
create index task_tags_task_id_idx on public.task_tags (task_id);
create index task_comments_user_id_idx on public.task_comments (user_id);
create index task_comments_task_id_idx on public.task_comments (task_id);
create index project_links_user_id_idx on public.project_links (user_id);
create index project_links_project_id_idx on public.project_links (project_id);
create index project_notes_user_id_idx on public.project_notes (user_id);
create index bookmarks_user_id_idx on public.bookmarks (user_id);
create index bookmarks_tag_idx on public.bookmarks (tag);
create index notes_user_id_idx on public.notes (user_id);
create index notes_project_id_idx on public.notes (project_id);
create index purchases_user_id_idx on public.purchases (user_id);

create index financas_contas_user_id_idx on public.financas_contas (user_id);
create index financas_cartoes_user_id_idx on public.financas_cartoes (user_id);
create index financas_categorias_user_id_idx on public.financas_categorias (user_id);
create index financas_categorias_pai_idx on public.financas_categorias (categoria_pai_id);
create index financas_faturas_user_id_idx on public.financas_faturas (user_id);
create index financas_recorrencias_user_id_idx on public.financas_recorrencias (user_id);
create index financas_recorrencias_conta_idx on public.financas_recorrencias (conta_id);
create index financas_lancamentos_user_data_idx on public.financas_lancamentos (user_id, data desc);
create index financas_lancamentos_conta_idx on public.financas_lancamentos (conta_id);
create index financas_lancamentos_conta_destino_idx on public.financas_lancamentos (conta_destino_id);
create index financas_lancamentos_categoria_idx on public.financas_lancamentos (categoria_id);
create index financas_lancamentos_fatura_idx on public.financas_lancamentos (fatura_id);
create index financas_lancamentos_pai_idx on public.financas_lancamentos (compra_pai_id);
create index financas_lancamentos_recorrencia_idx on public.financas_lancamentos (recorrencia_id);
create index financas_lancamentos_tarefa_idx on public.financas_lancamentos (tarefa_id);
create index financas_tags_user_id_idx on public.financas_tags (user_id);
create index financas_lancamento_tags_tag_idx on public.financas_lancamento_tags (tag_id);
create index financas_orcamentos_user_id_idx on public.financas_orcamentos (user_id);
create index financas_orcamentos_categoria_idx on public.financas_orcamentos (categoria_id);

-- ── acesso: so o dono, em TODAS as tabelas ──────────────────────────────────

do $$
declare
  t text;
begin
  foreach t in array array[
    'projects','tasks','subtasks','task_tags','task_comments','project_links','project_notes',
    'bookmarks','notes','purchases',
    'financas_contas','financas_cartoes','financas_categorias','financas_faturas',
    'financas_recorrencias','financas_lancamentos','financas_tags','financas_orcamentos'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy owner_all on public.%I for all to authenticated
         using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t
    );
  end loop;
end $$;

alter table public.financas_lancamento_tags enable row level security;
create policy owner_all on public.financas_lancamento_tags for all to authenticated
  using (exists (select 1 from public.financas_lancamentos l
                 where l.id = lancamento_id and l.user_id = (select auth.uid())))
  with check (exists (select 1 from public.financas_lancamentos l
                      where l.id = lancamento_id and l.user_id = (select auth.uid())));

-- quem nao esta logado (anon) nao tem privilegio nenhum nas tabelas
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;

-- ── limite progressivo de tentativas de login ───────────────────────────────
-- 5 erros travam por 30s; dobra a cada erro seguinte, ate 1h. Tabela fechada: so as funcoes mexem nela.

create table public.login_attempts (
  key text primary key,
  failures int not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);
alter table public.login_attempts enable row level security;

create or replace function public.auth_throttle_check(p_key text)
returns int language plpgsql security definer set search_path = '' as $$
declare s int;
begin
  select greatest(ceil(extract(epoch from (locked_until - now())))::int, 0)
    into s from public.login_attempts where key = p_key;
  return coalesce(s, 0);
end $$;

create or replace function public.auth_throttle_record(p_key text, p_ok boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare f int;
begin
  if p_key is null or length(p_key) > 128 then return; end if;
  delete from public.login_attempts where updated_at < now() - interval '1 day';
  if p_ok then
    delete from public.login_attempts where key = p_key;
    return;
  end if;
  insert into public.login_attempts as la (key, failures, updated_at) values (p_key, 1, now())
  on conflict (key) do update set
    failures = case when la.updated_at < now() - interval '1 hour' then 1 else la.failures + 1 end,
    updated_at = now()
  returning la.failures into f;
  if f >= 5 then
    update public.login_attempts
       set locked_until = now() + make_interval(secs => least(30 * power(2, f - 5), 3600))
     where key = p_key;
  end if;
end $$;

revoke all on function public.auth_throttle_check(text) from public;
revoke all on function public.auth_throttle_record(text, boolean) from public;
-- so quem ainda nao fez login (anon) precisa chamar: o login passa por aqui
grant execute on function public.auth_throttle_check(text) to anon;
grant execute on function public.auth_throttle_record(text, boolean) to anon;

commit;
