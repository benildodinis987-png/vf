# VidaFonte

Plataforma web VidaFonte para educação e acompanhamento nutricional infantil.

## Estrutura

- Páginas HTML, folhas CSS, JavaScript e recursos visuais do projecto.
- Integração inicial com Supabase Auth e PostgreSQL.
- Migração SQL em `supabase/migrations/202612150001_vidafonte.sql`.
- Função Supabase Edge `benildo-chat` em `supabase/functions/benildo-chat/`.

## Publicar no GitHub

1. Crie um repositório no GitHub, por exemplo `vidafonte`.
2. Extraia o ZIP e carregue **o conteúdo da pasta `vida--fonte-main`** para a raiz do repositório (não carregue o ZIP dentro do repositório).
3. Confirme que `README.md`, `index.html`, `supabase-config.js` e a pasta `supabase/` aparecem na raiz.

## Configurar o Supabase

1. Crie um projecto no Supabase.
2. Abra `supabase-config.js` e substitua os dois valores de exemplo pelo Project URL e pela chave publicável (publishable/anon) do seu projecto.
3. No Supabase, abra **SQL Editor** e execute o ficheiro `supabase/migrations/202612150001_vidafonte.sql`.
4. Configure os domínios de produção e de desenvolvimento em **Authentication → URL Configuration**.
5. Configure `GROQ_API_KEY` como segredo da função, nunca no JavaScript do navegador, e publique a Edge Function `benildo-chat` conforme as instruções em `README-SUPABASE-VIDAFONTE.md`.

**Atenção:** publicar os ficheiros no GitHub não cria automaticamente as tabelas nem liga a aplicação à base de dados. A migração SQL e a configuração do Supabase são passos separados. Não coloque neste repositório a `service_role key`, palavras-passe, tokens privados ou a chave Groq.

## Hospedagem

O projecto contém páginas estáticas HTML/CSS/JS e pode ser ligado a um serviço de hospedagem estática como Vercel. Os ficheiros PHP antigos (`denunciar.php` e `hospitalll.php`) não são executados por GitHub Pages nem por hospedagem estática; precisam de backend PHP próprio ou de migração para uma função/API. Não conte com o simples upload para lhes dar superpoderes.

## Estado da integração

A integração Supabase é inicial e não substitui a validação completa antes de uso real. Consulte `README-SUPABASE-VIDAFONTE.md` para funcionalidades ligadas, limitações conhecidas e testes obrigatórios. Não introduza dados reais de crianças antes de validar RLS, consentimento, permissões, backups e isolamento entre contas.
