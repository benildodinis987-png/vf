# VidaFonte — integração Supabase (primeira etapa)

## O que foi adaptado
- Registo separado: primeiro conta do encarregado (email/senha), depois uma ou mais crianças.
- Login por email e senha via Supabase Auth.
- Perfis, crianças e associação encarregado-criança no PostgreSQL.
- Medições de peso, altura, perímetro do braço e perímetro craniano guardadas no Supabase; a interface e gráficos existentes de `testann.js` foram preservados.
- Formulários de denúncia passam a inserir na tabela `reports` (utilizador autenticado).
- Chamada Groq do assistente foi removida do browser e encaminhada para Supabase Edge Function `benildo-chat`.
- Chave Groq antiga removida do JavaScript. Como já esteve publicada, revogar no painel Groq e criar outra.

## Configuração obrigatória
1. Criar projeto em https://supabase.com/dashboard.
2. No SQL Editor, executar `supabase/migrations/202612150001_vidafonte.sql`.
3. Em Project Settings > API, copiar Project URL e anon/publishable key para `supabase-config.js`.
4. Authentication > URL Configuration: configurar Site URL e Redirect URLs para o domínio Vercel e localhost de desenvolvimento.
5. Authentication > Providers: configurar confirmação de email conforme a política do projeto.
6. Definir a chave Groq no servidor:

   `supabase secrets set GROQ_API_KEY=CHAVE_NOVA`

7. Publicar a função:

   `supabase functions deploy benildo-chat`

8. Registar a primeira conta de encarregado, confirmar email (se ativado) e iniciar sessão.
9. Promover a conta inicial a admin manualmente no SQL Editor, substituindo UUID:

   `UPDATE public.profiles SET role='admin' WHERE id='UUID-DA-CONTA';`

## Segurança
- Nunca colocar `service_role` nem `GROQ_API_KEY` no frontend ou Vercel client-side variables.
- A chave Groq antiga que estava no ficheiro JavaScript deve ser revogada imediatamente.
- As tabelas têm RLS. Não desativar RLS para resolver erros de integração.
- A promoção de administradores deve ser feita apenas pelo painel SQL seguro.
- Não carregar dados reais de crianças até validar políticas, consentimentos, backups e acesso de cada perfil.

## Limitações ainda não migradas nesta etapa
- Vários módulos antigos ainda usam LocalStorage: perfil, definições, vacinas, histórico local do chat, compras/consultas e parte das notificações.
- O histórico do chat ainda não é sincronizado com `ai_conversations` / `ai_messages`.
- A gestão de módulos, vídeos e questionários ainda precisa de ecrãs administrativos e integração CRUD.
- O cálculo de pontuação dos questionários precisa de Edge Function; não expor `quiz_answer_keys` ao browser.
- O fluxo de recuperação de senha precisa ser adaptado para `resetPasswordForEmail` e `updateUser`.
- O código PHP legado (`denunciar.php`, `hospitalll.php`) não é executado num alojamento estático Vercel; os formulários HTML já foram ligados à tabela `reports`, mas os ficheiros PHP foram mantidos como legado.
- O modo offline / Capacitor e sincronização posterior ainda não estão implementados.

## Testes antes do lançamento
- Criar duas contas distintas e confirmar que cada uma só vê as suas crianças.
- Registar duas crianças na mesma conta e confirmar isolamento correto.
- Criar medições e validar os quatro indicadores.
- Tentar consultar dados de outra conta: deve ser negado por RLS.
- Confirmar que a chave Groq não aparece no código, bundle, Network ou repositório.
- Testar confirmação e recuperação de email, sessão expirada, logout e permissões de admin.


## Segunda etapa — navegação, preferências, painéis e câmara
- Navegação global com Voltar (histórico do mesmo site; fallback para painel) e Início.
- Preferências globais de idioma, tamanho de texto, alto contraste e fonte facilitada. As preferências locais funcionam em todas as páginas; a sincronização na conta requer a migração 002.
- Idiomas da interface: Português, Emakhuwa, Kimwane e Shimakonde. A tradução cobre o vocabulário de interface disponível; conteúdos editoriais e textos longos ainda podem permanecer em português até serem traduzidos e revistos por falantes nativos.
- Painel dos pais com selector de criança, registo de várias crianças e links de gestão.
- Painel de administrador com leitura de contas, crianças e denúncias, sujeito à função `admin` e às políticas RLS. A primeira conta deve ser promovida manualmente no SQL Editor.
- Medição assistida pela câmara por escala de referência 2D: o utilizador marca quatro pontos na imagem e fornece o comprimento conhecido da referência. A estimativa e o método são guardados na base de dados. Não é medição clínica nem substitui fita métrica/estadiômetro.

### Migração adicional obrigatória
Executar também `supabase/migrations/202612150002_preferences_camera_admin.sql` depois da migração inicial.

### Limites técnicos desta entrega
- A tradução local é uma primeira camada de interface e precisa de validação linguística por falantes nativos; não se deve apresentar como tradução integral certificada.
- A medição por câmara é estimativa 2D baseada em referência colocada no mesmo plano. Não há detecção automática fiável do contorno corporal nem cálculo de profundidade.
- A imagem capturada é enviada para o bucket privado `measurement-photos`, dentro da pasta do encarregado, e o caminho é guardado com a medição. As políticas do Storage limitam a leitura à pasta do próprio utilizador. A câmara funciona apenas em HTTPS ou localhost. Antes de usar com crianças reais, valide consentimento informado, retenção e eliminação das fotografias.
- O painel de administrador é de consulta nesta etapa; edição/aprovação de conteúdos e gestão completa de permissões ainda não foram implementadas.
- O funcionamento Supabase depende de URL/chave válidas em `supabase-config.js`, migrações executadas e RLS testado no projecto real.
