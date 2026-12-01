# Migrations antigas (so historico)

Estas migrations montaram o banco do projeto Supabase anterior, que foi perdido. Elas foram
substituidas por uma unica base completa para projetos novos e vazios:

`supabase/migrations/20261201000000_baseline_projeto_novo.sql`

Nao rode estes arquivos num projeto novo: eles criam e desfazem tabelas em sequencia e deixam
politicas "allow all" pelo caminho.
