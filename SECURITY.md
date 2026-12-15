# Segurança do VidaFonte

- Nunca publique `service_role`, `GROQ_API_KEY`, palavras-passe ou tokens privados.
- `supabase-config.js` deve conter apenas Project URL e chave publicável/anon. A segurança depende de políticas RLS correctas.
- Antes de usar dados reais de crianças, teste o isolamento entre encarregados, permissões de profissionais, consentimentos, backups e recuperação de conta.
- Se uma chave privada já foi incluída em qualquer versão do repositório, revogue-a e gere outra. Apagar o ficheiro numa versão posterior não remove a chave do histórico Git.
- Reporte vulnerabilidades sem publicar dados pessoais ou registos de crianças.
